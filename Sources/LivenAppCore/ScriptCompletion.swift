// `#` in the prompt: the scene's script and its shots. `#script` names the script whole, `#script:12` and
// `#script:12-18` its lines, `#script:some words of it#` a stretch it says, and `#<shot>` a shot by its name. Each is
// a chip in the entry, a quoted stretch with its spaces. What a sent prompt carries of each is
// `ScriptMentions.definitions`, which refuses the prompt where a mention names nothing, so nothing is sent on a guess.

import CoreGraphics
import Foundation
import LivenKit
import Underling

/// The `#` provider over a scene's script and its breakdown's shots.
public final class ScriptCompletion: UnderlingCompletionProvider {
    public let scene: URL?
    /// The script as committed, or nil where the scene names none.
    public let script: String?
    public let breakdown: Breakdown?
    /// How many lines the script has, as the ruler counts them.
    let lineCount: Int

    public init(scene: URL?, script: String?, breakdown: Breakdown?) {
        self.scene = scene
        self.script = script
        self.breakdown = breakdown
        lineCount = script.map { Narration.lineStarts(of: $0).count } ?? 0
    }

    public var trigger: Character { "#" }
    public var sections: [String] { ["Script", "Shots"] }

    public func items() -> [UnderlingCompletionItem] {
        var items: [UnderlingCompletionItem] = []
        if script != nil {
            items.append(UnderlingCompletionItem(name: "script", detail: "the whole script, \(lineCount == 1 ? "1 line" : "\(lineCount) lines")", section: "Script"))
        }
        for shot in breakdown?.shots ?? [] {
            let detail = "shot \(shot.number) · \(shot.kind.rawValue)" + (shot.note.map { " · \($0)" } ?? "")
            items.append(UnderlingCompletionItem(name: shot.name, detail: detail, section: "Shots"))
        }
        return items
    }

    public func knows(_ name: String) -> Bool {
        if name == "script" { return script != nil }
        if let lines = ScriptMentions.lines(name) { return script != nil && lines.lowerBound >= 1 && lines.upperBound <= lineCount }
        return breakdown?.shots.contains { $0.name == name } == true
    }

    /// A shot's name is letters, digits, `_` and `-`; `:` stands in a mention of lines.
    public func isNameCharacter(_ c: unichar) -> Bool {
        guard let scalar = Unicode.Scalar(c) else { return false }
        return CharacterSet.alphanumerics.contains(scalar) || c == 0x2D || c == 0x5F || c == 0x3A
    }

    public func previewFrames(for item: UnderlingCompletionItem, side: CGFloat, scale: CGFloat) -> [CGImage] { [] }

    /// The usual chips, and every quoted stretch, `#script:` through its closing `#`, spaces and all.
    public func chipRanges(in text: String) -> [NSRange]? {
        var chips = UnderlingCompletion.chips(in: text, trigger: trigger, knows: knows, names: isNameCharacter)
        if script != nil { chips += ScriptMentions.quotes(in: text).map(\.range) }
        return chips.sorted { $0.location < $1.location }
    }
}

public enum ScriptMentions {
    /// Every mention of the prompt that names nothing, said together.
    public struct Problem: Error, Equatable, CustomStringConvertible {
        public var mention: String
        public var text: String

        public init(mention: String, text: String) {
            self.mention = mention
            self.text = text
        }

        public var description: String { "`\(mention)` \(text)" }
    }

    /// The problems of one prompt, each on its line.
    public struct Problems: Error, Equatable, CustomStringConvertible {
        public var problems: [Problem]
        public var description: String {
            (problems.count == 1 ? "The prompt names something the script does not have, so nothing was sent:"
                : "The prompt names \(problems.count) things the script does not have, so nothing was sent:")
                + "\n" + problems.map { "- \($0)" }.joined(separator: "\n")
        }
    }

    /// The line numbers `script:N` or `script:N-M` names, or nil for a name of another shape.
    static func lines(_ name: String) -> ClosedRange<Int>? {
        guard name.hasPrefix("script:") else { return nil }
        let parts = name.dropFirst("script:".count).split(separator: "-", omittingEmptySubsequences: false)
        guard (1...2).contains(parts.count), let first = Int(parts[0]), let last = Int(parts.last!), first <= last else { return nil }
        return first...last
    }

    /// Every quoted stretch: `#script:` where a token may start, not followed by a digit, through the next `#`.
    static func quotes(in text: String) -> [(range: NSRange, quote: String)] {
        let string = text as NSString
        var found: [(NSRange, String)] = []
        var at = 0
        let open = "#script:"
        while at < string.length {
            let next = string.range(of: open, range: NSRange(location: at, length: string.length - at))
            guard next.location != NSNotFound else { break }
            let after = NSMaxRange(next)
            let opens = next.location == 0 || string.substring(with: NSRange(location: next.location - 1, length: 1))
                .rangeOfCharacter(from: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "("))) != nil
            let digit = after < string.length && CharacterSet.decimalDigits.contains(Unicode.Scalar(string.character(at: after)) ?? " ")
            if opens, !digit {
                let close = string.range(of: "#", range: NSRange(location: after, length: string.length - after))
                if close.location != NSNotFound, close.location > after {
                    let range = NSRange(location: next.location, length: NSMaxRange(close) - next.location)
                    found.append((range, string.substring(with: NSRange(location: after, length: close.location - after))))
                    at = NSMaxRange(close)
                    continue
                }
            }
            at = after
        }
        return found
    }

    /// One mention as written, in the order of the prompt.
    enum Mention: Equatable {
        case script
        case lines(ClosedRange<Int>, written: String)
        case quote(String)
        case shot(String)
        /// A member written `#cast:<name>`, which `PromptContext.named` carries.
        case cast(String)

        var written: String {
            switch self {
            case .script: return "#script"
            case .lines(_, let written): return "#" + written
            case .quote(let quote): return "#script:\(quote)#"
            case .shot(let name): return "#" + name
            case .cast(let name): return "#cast:" + name
            }
        }
    }

    /// The mentions of a prompt: quoted stretches, then the tokens outside them, in the order they stand.
    static func mentions(in prompt: String) -> [Mention] {
        let string = prompt as NSString
        let quotes = quotes(in: prompt)
        var found: [(Int, Mention)] = quotes.map { ($0.range.location, .quote($0.quote)) }
        let isName: (unichar) -> Bool = { c in
            guard let scalar = Unicode.Scalar(c) else { return false }
            return CharacterSet.alphanumerics.contains(scalar) || c == 0x2D || c == 0x5F || c == 0x3A || c == 0x2E
        }
        var at = 0
        while at < string.length {
            if let quote = quotes.first(where: { NSLocationInRange(at, $0.range) }) { at = NSMaxRange(quote.range); continue }
            guard string.character(at: at) == 0x23, UnderlingCompletion.opens(string, before: at) else { at += 1; continue }
            var end = at + 1
            while end < string.length, isName(string.character(at: end)) { end += 1 }
            // A trailing colon or full stop is the sentence's, not the mention's.
            var nameEnd = end
            while nameEnd > at + 1, [0x3A, 0x2E].contains(string.character(at: nameEnd - 1)) { nameEnd -= 1 }
            if nameEnd > at + 1 {
                let name = string.substring(with: NSRange(location: at + 1, length: nameEnd - at - 1))
                if name == "script" {
                    found.append((at, .script))
                } else if name.hasPrefix("script:") {
                    found.append((at, .lines(lines(name) ?? 0...0, written: name)))
                } else if name.hasPrefix(MentionCompletion.castPrefix) {
                    found.append((at, .cast(String(name.dropFirst(MentionCompletion.castPrefix.count)))))
                } else {
                    found.append((at, .shot(name)))
                }
            }
            at = max(end, at + 1)
        }
        return found.sorted { $0.0 < $1.0 }.map(\.1)
    }

    /// One paragraph a mention of the script or a shot, in the order first written, each once; throws every problem
    /// at once. A `#<name>` is the shot of that name, else the member of the cast of that name, which
    /// `PromptContext.named` carries and this says nothing of, else a hex color left as written, else a problem.
    /// Nothing where the scene has neither a script nor shots, whose `#` then names the cast alone.
    public static func definitions(in prompt: String, script: String?, scriptName: String?,
                                   breakdown: Breakdown?, words: Narration?, map: TakeMap,
                                   cast: CastList = CastList()) throws -> [String] {
        guard script != nil || breakdown != nil else { return [] }
        var said: [String] = []
        var seen = Set<String>()
        var problems: [Problem] = []
        let place = script.map { ScriptPlace(places: Narration.scriptPlaces(script: $0), words: words, breakdown: breakdown) }
        for mention in mentions(in: prompt) {
            guard seen.insert(key(mention)).inserted else { continue }
            switch mention {
            case .script:
                guard let script else { problems.append(Problem(mention: mention.written, text: "names the script, but the scene's narration names none")); continue }
                said.append("The script, `\(scriptName ?? "script")`, whole, comments and all:\n```\n\(script)\n```")
            case .lines(let range, let written):
                guard let script else { problems.append(Problem(mention: "#" + written, text: "names lines of the script, but the scene's narration names none")); continue }
                let count = Narration.lineStarts(of: script).count
                guard range.lowerBound >= 1, range.upperBound <= count else {
                    problems.append(Problem(mention: "#" + written, text: range.lowerBound >= 1
                        ? "names lines past the script's last, line \(count)" : "is not lines of the script: write `#script:12` or `#script:12-18`"))
                    continue
                }
                said.append((range.count == 1 ? "Line \(range.lowerBound) of the script:" : "Lines \(range.lowerBound)–\(range.upperBound) of the script:")
                    + "\n" + numbered(range, in: script))
            case .quote(let quote):
                guard let script, let place else { problems.append(Problem(mention: mention.written, text: "quotes the script, but the scene's narration names none")); continue }
                let spoken = NarrationWords(words: place.places.words.enumerated().map { NarrationWords.Word($1.text, Double($0), Double($0) + 1) })
                let matches = spoken.find(quote)
                guard let match = matches.first, matches.count == 1 else {
                    if matches.isEmpty {
                        problems.append(Problem(mention: mention.written, text: "is not said in the script, as whole words in order"))
                    } else {
                        let on = matches.map { "line \(line(of: place.places.words[$0.words.lowerBound].range.location, in: script))" }
                        problems.append(Problem(mention: mention.written, text: "is said \(matches.count) times in the script, on \(on.joined(separator: ", ")): quote more of it"))
                    }
                    continue
                }
                let first = line(of: place.places.words[match.words.lowerBound].range.location, in: script)
                let last = line(of: place.places.words[match.words.upperBound - 1].range.location, in: script)
                var head = "The stretch \"\(quote.trimmingCharacters(in: .whitespaces))\" of the script, on "
                    + (first == last ? "line \(first)" : "lines \(first)–\(last)")
                if let span = span(scriptWords: match.words, place: place, words: words, map: map) { head += ", spoken \(span)" }
                said.append(head + ":\n" + numbered(first...last, in: script))
            case .shot(let name):
                guard let shot = breakdown?.shots.first(where: { $0.name == name }) else {
                    // A member of the cast is `PromptContext.named`'s to carry.
                    if cast.entries.contains(where: { $0.name == name }) { continue }
                    // A color written as hex names no shot, and is the prompt's own text: it is left as written.
                    if isHexColor(name) { continue }
                    problems.append(Problem(mention: mention.written, text: breakdown == nil
                        ? "names no member of the cast" : "names no member of the cast and no shot of the breakdown"))
                    continue
                }
                var line = "Shot \(shot.number), `\(shot.name)` (\(shot.kind.rawValue))"
                    + (shot.note.map { ": \($0)" + ($0.last.map { ".!?".contains($0) } == true ? "" : ".") } ?? ".")
                line += " From \(NarrationWords.time(shot.start)) to \(NarrationWords.time(shot.end)) of the video."
                if let range = shot.words, let words, range.upperBound <= words.words.count, !range.isEmpty {
                    line += " Its words: \"\(words.words[range].map(\.text).joined(separator: " "))\""
                } else {
                    line += " No words are spoken in it."
                }
                said.append(line)
            case .cast(let name):
                if !cast.entries.contains(where: { $0.name == name }) {
                    problems.append(Problem(mention: mention.written, text: "names no member of the cast"))
                }
            }
        }
        if !problems.isEmpty { throw Problems(problems: problems) }
        return said
    }

    /// Whether a name is shaped as a hex color after its `#`: 3, 4, 6 or 8 hex digits, as `#ff8800` or `#fff`.
    static func isHexColor(_ name: String) -> Bool {
        [3, 4, 6, 8].contains(name.count) && name.allSatisfy(\.isHexDigit)
    }

    /// The Script's selection as a prompt carries it: its lines, its text and its span where it maps to the narration.
    public static func selected(_ selection: NSRange, in script: String, place: ScriptPlace?, words: Narration?, map: TakeMap) -> String? {
        let string = script as NSString
        guard selection.length > 0, NSMaxRange(selection) <= string.length else { return nil }
        let text = string.substring(with: selection).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        let first = line(of: selection.location, in: script), last = line(of: max(selection.location, NSMaxRange(selection) - 1), in: script)
        var out = "Selected in the script: " + (first == last ? "line \(first)" : "lines \(first)–\(last)") + ", \"\(text)\""
        if let place {
            let touched = place.places.words.indices.filter { NSIntersectionRange(place.places.words[$0].range, selection).length > 0 }
            if let lo = touched.first, let hi = touched.last, let span = span(scriptWords: lo..<(hi + 1), place: place, words: words, map: map) {
                out += ", spoken \(span)"
            }
        }
        return out + ". \"This\" or \"here\" in the request may mean it."
    }

    /// The mention `#script:N-M` of a selection's lines.
    public static func mention(of selection: NSRange, in script: String) -> String {
        let first = line(of: selection.location, in: script)
        let last = line(of: max(selection.location, NSMaxRange(selection) - 1), in: script)
        return first == last ? "#script:\(first)" : "#script:\(first)-\(last)"
    }

    /// One mention's identity, so that two spellings of one thing are carried once.
    static func key(_ mention: Mention) -> String {
        switch mention {
        case .script: return "script"
        case .lines(let range, let written): return range == 0...0 ? written : "lines:\(range.lowerBound)-\(range.upperBound)"
        case .quote(let quote): return "quote:" + NarrationWords.comparableWords(quote).joined(separator: " ")
        case .shot(let name): return "shot:" + name
        case .cast(let name): return "cast:" + name
        }
    }

    /// The line, counted from 1, that holds a character.
    static func line(of character: Int, in script: String) -> Int {
        let starts = Narration.lineStarts(of: script)
        return (starts.lastIndex { $0 <= character } ?? 0) + 1
    }

    /// Lines of the script, each after its number.
    static func numbered(_ range: ClosedRange<Int>, in script: String) -> String {
        range.compactMap { n in ScriptAnnotating.range(ofLine: n, in: script).map { "\(n): " + (script as NSString).substring(with: $0) } }
            .joined(separator: "\n")
    }

    /// When script words are spoken, in the video's time, where they map to the narration's words.
    static func span(scriptWords: Range<Int>, place: ScriptPlace, words: Narration?, map: TakeMap) -> String? {
        guard let words, !scriptWords.isEmpty,
              let a = place.narrationWord(ofScriptWord: scriptWords.lowerBound),
              let b = place.narrationWord(ofScriptWord: scriptWords.upperBound - 1),
              words.words.indices.contains(a), words.words.indices.contains(b), a <= b else { return nil }
        return "from \(NarrationWords.time(map.video(take: words.words[a].start))) to \(NarrationWords.time(map.video(takeEnd: words.words[b].end))) of the video"
    }
}
