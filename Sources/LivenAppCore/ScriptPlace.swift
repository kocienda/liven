// One place across the Script, the Score and playback. The caret in the script, the word of the narration and the
// playhead are the same position read three ways, and this is the map between them, built from the script the
// document committed, the words file as it stands and the drawing's breakdown.
//
// Where the words file says the script's words one for one, as an estimate does, script word i is narration word i.
// Where a take was heard, the words file holds words the script lacks and lacks words the script has, so the two are
// paired through the alignment's runs, whose heard places are the words file's own indices. A script word the take
// did not hear stands for the narration word of the next script word that was heard; a heard word the script does not
// have stands for no script word.
//
// A caret in text that is not spoken, a heading or a comment, stands for the next spoken word. A playhead inside the
// time a `length` shot adds has no word, and names that shot instead.

import Foundation
import LivenKit
import Underling

public struct ScriptPlace {
    /// The script's spoken words and their places in its text.
    public let places: Narration.ScriptPlaces
    /// The words file, or nil where the scene has none.
    public let narration: Narration?
    /// The drawing's breakdown, or nil for a scene with none.
    public let breakdown: Breakdown?
    /// For each script word, the narration word it is.
    private let toNarration: [Int?]
    /// For each narration word, the script word it is.
    private let toScript: [Int?]

    public init(places: Narration.ScriptPlaces, words: Narration?, breakdown: Breakdown?) {
        self.places = places
        narration = words
        self.breakdown = breakdown
        let script = places.words.map(\.text)
        guard let words, !words.words.isEmpty, !script.isEmpty else {
            toNarration = Array(repeating: nil, count: script.count)
            toScript = Array(repeating: nil, count: words?.words.count ?? 0)
            return
        }
        let heard = words.words.map(\.text)
        if script.count == heard.count,
           zip(script, heard).allSatisfy({ Narration.comparable($0) == Narration.comparable($1) }) {
            toNarration = script.indices.map { $0 }
            toScript = heard.indices.map { $0 }
            return
        }
        var forward = [Int?](repeating: nil, count: script.count)
        var backward = [Int?](repeating: nil, count: heard.count)
        for run in Narration.aligned(script: script, take: words).runs where !run.script.isEmpty && !run.heard.isEmpty {
            // Within a run the words are shared in order: one for one where the counts agree, else each side's
            // words spread over the other's.
            for (k, s) in run.script.enumerated() where forward.indices.contains(s) {
                forward[s] = run.heard[min(k * run.heard.count / run.script.count, run.heard.count - 1)]
            }
            for (k, h) in run.heard.enumerated() where backward.indices.contains(h) {
                backward[h] = run.script[min(k * run.script.count / run.heard.count, run.script.count - 1)]
            }
        }
        // A script word not heard stands for the next one that was.
        var next: Int?
        for s in forward.indices.reversed() {
            if let n = forward[s] { next = n } else { forward[s] = next }
        }
        toNarration = forward
        toScript = backward
    }

    /// The narration word script word `i` is, or nil where none is.
    public func narrationWord(ofScriptWord i: Int) -> Int? {
        toNarration.indices.contains(i) ? toNarration[i] : nil
    }

    /// The script word narration word `i` is, or nil for a word the script does not say.
    public func scriptWord(ofNarrationWord i: Int) -> Int? {
        toScript.indices.contains(i) ? toScript[i] : nil
    }

    /// The place of script word `i` in the script's text.
    public func range(ofScriptWord i: Int) -> NSRange? {
        places.words.indices.contains(i) ? places.words[i].range : nil
    }

    /// The spoken word a caret at `caret` stands for: the word it is in or just after, else the next spoken word;
    /// past the last, the last. Nil for a script with no spoken word.
    public func scriptWord(atCaret caret: Int) -> Int? {
        let words = places.words
        guard !words.isEmpty else { return nil }
        // The first word that does not end before the caret.
        var lo = 0, hi = words.count
        while lo < hi {
            let mid = (lo + hi) / 2
            if NSMaxRange(words[mid].range) < caret { lo = mid + 1 } else { hi = mid }
        }
        return min(lo, words.count - 1)
    }

    /// The narration word spoken at time `t` of the video: the last word that starts at or before the take's time
    /// `map` gives. Nil inside a gap, before the first word, and where there are no words.
    public func narrationWord(atVideo t: Double, map: TakeMap) -> Int? {
        guard let words = narration?.words, !words.isEmpty, let x = map.take(video: t) else { return nil }
        var lo = 0, hi = words.count
        while lo < hi {
            let mid = (lo + hi) / 2
            if words[mid].start <= x + 1e-9 { lo = mid + 1 } else { hi = mid }
        }
        return lo == 0 ? nil : lo - 1
    }

    /// The script word spoken at time `t` of the video, through the narration word then.
    public func scriptWord(atVideo t: Double, map: TakeMap) -> Int? {
        narrationWord(atVideo: t, map: map).flatMap(scriptWord(ofNarrationWord:))
    }

    /// The shot whose added time holds time `t` of the video, or nil where the take has time there.
    public func gapShot(atVideo t: Double, map: TakeMap) -> String? {
        guard let breakdown, !breakdown.shots.isEmpty, map.take(video: t) == nil else { return nil }
        let shot = breakdown.shots[breakdown.shot(at: t)]
        return shot.given != nil ? shot.name : nil
    }

    /// The place in the script a shot is shown at: its first word's, else nil.
    public func range(ofShot name: String) -> NSRange? {
        guard let shot = breakdown?.shots.first(where: { $0.name == name }), let first = shot.words?.first else { return nil }
        return scriptWord(ofNarrationWord: first).flatMap(range(ofScriptWord:))
    }

    /// The shots a selection of the script covers, in their order: each shot whose words meet the narration words of
    /// the spoken words the selection touches. Empty for a collapsed selection or one over no spoken word.
    public func shots(under selection: NSRange) -> [String] {
        guard selection.length > 0, let breakdown else { return [] }
        let touched = Set(places.words.indices.filter { NSIntersectionRange(places.words[$0].range, selection).length > 0 }
            .compactMap(narrationWord(ofScriptWord:)))
        guard !touched.isEmpty else { return [] }
        return breakdown.shots.filter { shot in shot.words.map { $0.contains { touched.contains($0) } } ?? false }.map(\.name)
    }

    /// The places in the script of the words rewritten after the take: each run of narration words marked
    /// `estimated`, from its first script word to its last. None for words estimated whole, from a rate.
    public func wanting() -> [NSRange] {
        guard let narration, !narration.estimated else { return [] }
        var out: [NSRange] = []
        var i = 0
        let words = narration.words
        while i < words.count {
            guard words[i].estimated else {
                i += 1
                continue
            }
            var j = i
            while j < words.count && words[j].estimated { j += 1 }
            let ranges = (i..<j).compactMap(scriptWord(ofNarrationWord:)).compactMap(range(ofScriptWord:))
            if let first = ranges.first, let last = ranges.last {
                out.append(NSRange(location: first.location, length: NSMaxRange(last) - first.location))
            }
            i = j
        }
        return out
    }
}
