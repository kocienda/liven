// `#` in the prompt: the scene's script and its shots. `#script` names the script whole, `#script:12` and
// `#script:12-18` its lines, `#⟨script:12-18:…⟩` lines Liven wrote as their words, `#script:<slug>` the section under
// a heading, `#script:some words of it#` a stretch it says, `#<shot>` a shot by its name, `#<scene>` a scene and its
// shots (a scene's name is never a shot's), `#<a>..<b>` a run of shots and `#<shot>:words`, `:note` or `:markers` one part of a shot. Each is a chip in the entry, a quoted stretch with its
// spaces and kept lines under their title, in the caution tone once their words are gone. What a sent prompt carries
// of each is `ScriptMentions.definitions`, which refuses the prompt where a mention names nothing, so nothing is sent
// on a guess.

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
    /// Each line's comparable words, worked out once, so finding kept lines on every restyle does not split the
    /// script again.
    let lineWords: [[String]]
    /// The sections `#script:<slug>` names.
    let headed: [(slug: String, heading: Narration.ScriptHeading)]

    public init(scene: URL?, script: String?, breakdown: Breakdown?) {
        self.scene = scene
        self.script = script
        self.breakdown = breakdown
        lineCount = script.map { Narration.lineStarts(of: $0).count } ?? 0
        lineWords = script.map { ScriptMentions.KeptLines.lineWords(of: $0) } ?? []
        headed = script.map { ScriptMentions.sections(of: $0) } ?? []
    }

    public var trigger: Character { "#" }
    public var sections: [String] { ["Script", "Scenes", "Shots"] }

    public func items() -> [UnderlingCompletionItem] {
        var items: [UnderlingCompletionItem] = []
        if script != nil {
            items.append(UnderlingCompletionItem(name: "script", detail: "the whole script, \(lineCount == 1 ? "1 line" : "\(lineCount) lines")", section: "Script"))
        }
        for section in headed {
            let lines = section.heading.section
            let detail = "section · " + (lines.count == 1 ? "line \(lines.lowerBound)" : "lines \(lines.lowerBound)–\(lines.upperBound)")
            items.append(UnderlingCompletionItem(name: "script:" + section.slug, detail: detail, section: "Script", title: section.heading.title))
        }
        if let breakdown {
            for scene in breakdown.scenes {
                items.append(UnderlingCompletionItem(name: scene.name, detail: ScriptCompletion.sceneDetail(scene, in: breakdown), section: "Scenes"))
            }
        }
        for shot in breakdown?.shots ?? [] {
            let detail = "shot \(shot.number) · \(shot.kind.rawValue)" + (shot.note.map { " · \($0)" } ?? "")
            items.append(UnderlingCompletionItem(name: shot.name, detail: detail, section: "Shots"))
        }
        return items
    }

    /// A scene's line in the list: the shots it runs over and its note.
    static func sceneDetail(_ scene: Breakdown.Scene, in breakdown: Breakdown) -> String {
        let first = breakdown.shots[scene.shots.lowerBound].number, last = breakdown.shots[scene.shots.upperBound - 1].number
        return "scene · " + (first == last ? "shot \(first)" : "shots \(first)–\(last)") + (scene.note.map { " · \($0)" } ?? "")
    }

    /// A shot by its name.
    func shot(named name: String) -> Breakdown.Shot? {
        breakdown?.shots.first { $0.name == name }
    }

    /// A scene by its name.
    func scene(named name: String) -> Breakdown.Scene? {
        breakdown?.scenes.first { $0.name == name }
    }

    public func knows(_ name: String) -> Bool {
        if name == "script" { return script != nil }
        if name.hasPrefix("\u{27E8}") { return script != nil && ScriptMentions.KeptLines.read(name) != nil }
        if let lines = ScriptMentions.lines(name) { return script != nil && lines.lowerBound >= 1 && lines.upperBound <= lineCount }
        if name.hasPrefix("script:") { return headed.contains { "script:" + $0.slug == name } }
        switch ScriptMentions.mention(named: name) {
        case .run(let a, let b): return shot(named: a) != nil && shot(named: b) != nil
        case .part(let shot, let part): return shot != "cast" && self.shot(named: shot) != nil && ScriptMentions.Part(rawValue: part) != nil
        case .shot(let name): return shot(named: name) != nil || scene(named: name) != nil
        default: return false
        }
    }

    /// A shot's name is letters, digits, `_` and `-`; `:` stands in a mention of lines, a section or a part, and `.`
    /// in a run.
    public func isNameCharacter(_ c: unichar) -> Bool {
        ScriptMentions.isMentionCharacter(c)
    }

    public func previewFrames(for item: UnderlingCompletionItem, side: CGFloat, scale: CGFloat) -> [CGImage] { [] }

    /// Kept lines, every quoted stretch, `#script:` through its closing `#`, spaces and all, and the known names
    /// outside both, a trailing `.` or `:` left to the sentence.
    public func chipRanges(in text: String) -> [NSRange]? {
        let string = text as NSString
        var chips: [NSRange] = []
        if script != nil {
            chips += ScriptMentions.keptTokens(in: text).map(\.range)
            chips += ScriptMentions.quotes(in: text).map(\.range)
        }
        let taken = chips
        var at = 0
        while at < string.length {
            if let range = taken.first(where: { NSLocationInRange(at, $0) }) { at = NSMaxRange(range); continue }
            guard string.character(at: at) == 0x23, UnderlingCompletion.opens(string, before: at) else { at += 1; continue }
            var end = at + 1
            while end < string.length, isNameCharacter(string.character(at: end)) { end += 1 }
            var nameEnd = end
            while nameEnd > at + 1, [0x2E, 0x3A].contains(string.character(at: nameEnd - 1)) { nameEnd -= 1 }
            if nameEnd > at + 1, knows(string.substring(with: NSRange(location: at + 1, length: nameEnd - at - 1))) {
                chips.append(NSRange(location: at, length: nameEnd - at))
            }
            at = max(end, at + 1)
        }
        return chips.sorted { $0.location < $1.location }
    }

    /// Kept lines show the lines they name now, `script:3-4`.
    public func title(of name: String) -> String? {
        guard let script, let kept = ScriptMentions.KeptLines.read(name) else { return nil }
        return String(kept.title(in: script, lineWords: lineWords).dropFirst())
    }

    /// Kept lines whose words are gone.
    public func caution(of name: String) -> Bool {
        guard let script, let kept = ScriptMentions.KeptLines.read(name) else { return false }
        return kept.locate(in: script, lineWords: lineWords) == nil
    }

    /// Kept lines' words, or that they are gone.
    public func tip(of name: String) -> String? {
        guard let kept = ScriptMentions.KeptLines.read(name) else { return nil }
        if caution(of: name) { return "These lines are no longer in the script." }
        return kept.text.count > 200 ? String(kept.text.prefix(200)) + "…" : kept.text
    }

    /// Lines typed by number offered as a kept mention; after `<shot>..` the other shots; after `<shot>:` its parts.
    public func ranked(for query: String) -> [UnderlingCompletionItem]? {
        if let range = ScriptMentions.lines(query), let script, range.lowerBound >= 1, range.upperBound <= lineCount {
            let first = ScriptAnnotating.range(ofLine: range.lowerBound, in: script).map { (script as NSString).substring(with: $0) } ?? ""
            let words = first.split(whereSeparator: { $0.isWhitespace }).prefix(6).joined(separator: " ")
            let title = range.count == 1 ? "line \(range.lowerBound)" : "lines \(range.lowerBound)–\(range.upperBound)"
            let item = UnderlingCompletionItem(name: query, detail: words, section: "Script", title: title)
            return [item] + UnderlingCompletion.rank(items(), query: query).filter { $0.name != query }
        }
        if let dots = query.range(of: ".."), let shots = breakdown?.shots, shot(named: String(query[..<dots.lowerBound])) != nil {
            let from = String(query[..<dots.lowerBound])
            let partial = String(query[dots.upperBound...])
            let others = shots.filter { $0.name != from }.map {
                UnderlingCompletionItem(name: "\(from)..\($0.name)", detail: "shot \($0.number) · \($0.kind.rawValue)", section: "Shots", title: "\(from)..\($0.name)")
            }
            let ranked = UnderlingCompletion.rank(others.map { UnderlingCompletionItem(name: String($0.name.dropFirst(from.count + 2)), detail: $0.detail, section: $0.section) }, query: partial)
            return ranked.compactMap { item in others.first { $0.name == "\(from)..\(item.name)" } }
        }
        if let colon = query.firstIndex(of: ":"), !query.hasPrefix("script:"), !query.hasPrefix(MentionCompletion.castPrefix) {
            let name = String(query[..<colon])
            guard let shot = shot(named: name) else { return nil }
            let partial = String(query[query.index(after: colon)...])
            let parts = ScriptMentions.Part.allCases.map { UnderlingCompletionItem(name: $0.rawValue, detail: "", section: "Shots") }
            return UnderlingCompletion.rank(parts, query: partial).map {
                UnderlingCompletionItem(name: "\(name):\($0.name)", detail: "the \($0.name) of shot \(shot.number)", section: "Shots")
            }
        }
        return nil
    }

    /// Lines named by number are accepted as the kept form, which names the same words after an edit.
    public func acceptance(of item: UnderlingCompletionItem, replacing range: NSRange, in text: String,
                           descending: Bool) -> UnderlingCompletionAcceptance? {
        guard let script, let lines = ScriptMentions.lines(item.name),
              let kept = ScriptMentions.KeptLines.make(lines: lines, in: script) else { return nil }
        let string = text as NSString
        let end = NSMaxRange(range)
        let spaced = end < string.length && string.character(at: end) == 0x20
        let replacement = kept.written + (spaced ? "" : " ")
        return .init(edit: .init(range: range, replacement: replacement,
                                 caret: range.location + (replacement as NSString).length + (spaced ? 1 : 0)))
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

    /// Every quoted stretch: `#script:` where a token may start, not followed by a digit, through the next `#` that
    /// does not open a mention of its own, so `#script:lede, as in #open` is a section and a shot, not a quote.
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
                var close = string.range(of: "#", range: NSRange(location: after, length: string.length - after))
                while close.location != NSNotFound, opensMention(string, at: close.location) {
                    let from = close.location + 1
                    close = string.range(of: "#", range: NSRange(location: from, length: string.length - from))
                }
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

    /// Whether a `#` opens a mention of its own: a token may start there, and a name character or the kept form's
    /// U+27E8 follows it.
    static func opensMention(_ string: NSString, at location: Int) -> Bool {
        guard UnderlingCompletion.opens(string, before: location), location + 1 < string.length else { return false }
        let c = string.character(at: location + 1)
        return c == 0x27E8 || isMentionCharacter(c)
    }

    /// A character a mention's name may hold: a letter or digit, `-`, `_`, `:` or `.`.
    static func isMentionCharacter(_ c: unichar) -> Bool {
        guard let scalar = Unicode.Scalar(c) else { return false }
        return CharacterSet.alphanumerics.contains(scalar) || c == 0x2D || c == 0x5F || c == 0x3A || c == 0x2E
    }

    /// One mention as written, in the order of the prompt.
    enum Mention: Equatable {
        case script
        case lines(ClosedRange<Int>, written: String)
        /// Lines Liven wrote as the words they covered, found again by those words.
        case kept(KeptLines)
        /// The section under a heading, by its slug.
        case section(String)
        case quote(String)
        case shot(String)
        /// Every shot from one to the other, as written, in either order.
        case run(String, String)
        /// A part of a shot, its name as written, which `Part` may not know.
        case part(String, String)
        /// A member written `#cast:<name>`, which `PromptContext.named` carries.
        case cast(String)

        var written: String {
            switch self {
            case .script: return "#script"
            case .lines(_, let written): return "#" + written
            case .kept(let kept): return kept.written
            case .section(let slug): return "#script:" + slug
            case .quote(let quote): return "#script:\(quote)#"
            case .shot(let name): return "#" + name
            case .run(let a, let b): return "#\(a)..\(b)"
            case .part(let shot, let part): return "#\(shot):\(part)"
            case .cast(let name): return "#cast:" + name
            }
        }
    }

    /// A part of a shot a mention may name alone.
    public enum Part: String, CaseIterable {
        case words, note, markers
    }

    /// Every kept mention of lines in a text, `#⟨script:…⟩` where a token may start, that reads as one.
    static func keptTokens(in text: String) -> [(range: NSRange, kept: KeptLines)] {
        let string = text as NSString
        var found: [(NSRange, KeptLines)] = []
        var at = 0
        while at < string.length {
            let next = string.range(of: KeptLines.open, range: NSRange(location: at, length: string.length - at))
            guard next.location != NSNotFound else { break }
            let close = string.range(of: UnderlingLinks.close, range: NSRange(location: NSMaxRange(next), length: string.length - NSMaxRange(next)))
            guard close.location != NSNotFound else { break }
            let range = NSRange(location: next.location, length: NSMaxRange(close) - next.location)
            if UnderlingCompletion.opens(string, before: next.location), let kept = KeptLines.read(string.substring(with: range)) {
                found.append((range, kept))
                at = NSMaxRange(range)
            } else {
                at = NSMaxRange(next)
            }
        }
        return found.map { (range: $0.0, kept: $0.1) }
    }

    /// The mentions of a prompt: kept lines, quoted stretches, then the tokens outside both, in the order they stand.
    static func mentions(in prompt: String) -> [Mention] {
        let string = prompt as NSString
        let kept = keptTokens(in: prompt)
        let quotes = quotes(in: prompt)
        var found: [(Int, Mention)] = kept.map { ($0.range.location, .kept($0.kept)) }
        found += quotes.map { ($0.range.location, .quote($0.quote)) }
        let taken = kept.map(\.range) + quotes.map(\.range)
        var at = 0
        while at < string.length {
            if let range = taken.first(where: { NSLocationInRange(at, $0) }) { at = NSMaxRange(range); continue }
            guard string.character(at: at) == 0x23, UnderlingCompletion.opens(string, before: at) else { at += 1; continue }
            var end = at + 1
            while end < string.length, isMentionCharacter(string.character(at: end)) { end += 1 }
            // A trailing colon or full stop is the sentence's, not the mention's.
            var nameEnd = end
            while nameEnd > at + 1, [0x3A, 0x2E].contains(string.character(at: nameEnd - 1)) { nameEnd -= 1 }
            if nameEnd > at + 1 {
                found.append((at, mention(named: string.substring(with: NSRange(location: at + 1, length: nameEnd - at - 1)))))
            }
            at = max(end, at + 1)
        }
        return found.sorted { $0.0 < $1.0 }.map(\.1)
    }

    /// What a name after `#` is: the script, its lines (a name that starts with a digit after `script:`), a section,
    /// the cast's, a run, a shot's part, else a shot.
    static func mention(named name: String) -> Mention {
        if name == "script" { return .script }
        if name.hasPrefix("script:") {
            let rest = name.dropFirst("script:".count)
            if let range = lines(name) { return .lines(range, written: name) }
            if rest.first.map({ $0.isNumber }) ?? true { return .lines(0...0, written: name) }
            return .section(String(rest))
        }
        if name.hasPrefix(MentionCompletion.castPrefix) { return .cast(String(name.dropFirst(MentionCompletion.castPrefix.count))) }
        if let dots = name.range(of: "..") { return .run(String(name[..<dots.lowerBound]), String(name[dots.upperBound...])) }
        if let colon = name.firstIndex(of: ":") { return .part(String(name[..<colon]), String(name[name.index(after: colon)...])) }
        return .shot(name)
    }

    /// Where a click on a mention goes: the Script, lines of it, shots, a member of the cast, or nowhere, with what
    /// the window says instead.
    public enum Target: Equatable {
        case script
        case lines(ClosedRange<Int>)
        case shots([String])
        case member(String)
        case gone(String)
    }

    /// Where a mention, as written, goes as the script and the shots stand now: lines where it names lines, a
    /// section or a quote; shots, in the video's order, where it names a shot, a run or a part; the member where it
    /// names the cast; gone, with why, where what it named is no longer there. Nil for a mention that names nothing
    /// a click can go to.
    public static func target(of written: String, script: String?, breakdown: Breakdown?, cast: CastList) -> Target? {
        guard let mention = mentions(in: written).first else { return nil }
        let noScript = Target.gone("The movie's narration names no script.")
        let shots = breakdown?.shots ?? []
        func member(_ name: String) -> Target? { cast.entries.contains { $0.name == name } ? .member(name) : nil }
        switch mention {
        case .script:
            return script == nil ? noScript : .script
        case .lines(let range, _):
            guard let script else { return noScript }
            guard range.lowerBound >= 1, range.upperBound <= Narration.lineStarts(of: script).count else {
                return .gone("Those lines are not in the script.")
            }
            return .lines(range)
        case .kept(let kept):
            guard let script else { return noScript }
            return kept.locate(in: script).map(Target.lines) ?? .gone("These lines are no longer in the script.")
        case .section(let slug):
            guard let script else { return noScript }
            return sections(of: script).first { $0.slug == slug }.map { .lines($0.heading.section) }
                ?? .gone("That section is no longer in the script.")
        case .quote(let quote):
            guard let script else { return noScript }
            let places = Narration.scriptPlaces(script: script)
            let spoken = NarrationWords(words: places.words.enumerated().map { NarrationWords.Word($1.text, Double($0), Double($0) + 1) })
            let matches = spoken.find(quote)
            guard let match = matches.first, matches.count == 1 else {
                return .gone(matches.isEmpty ? "Those words are not said in the script." : "Those words are said more than once in the script.")
            }
            let first = line(of: places.words[match.words.lowerBound].range.location, in: script)
            let last = line(of: places.words[match.words.upperBound - 1].range.location, in: script)
            return .lines(first...last)
        case .shot(let name):
            if shots.contains(where: { $0.name == name }) { return .shots([name]) }
            if let scene = breakdown?.scenes.first(where: { $0.name == name }) { return .shots(shots[scene.shots].map(\.name)) }
            return member(name) ?? (breakdown == nil ? nil : .gone("There is no shot `\(name)` in the breakdown."))
        case .run(let a, let b):
            if let found = member("\(a)..\(b)") { return found }
            guard let i = shots.firstIndex(where: { $0.name == a }), let j = shots.firstIndex(where: { $0.name == b }) else {
                return breakdown == nil ? nil : .gone("Those shots are no longer in the breakdown.")
            }
            return .shots(shots[min(i, j)...max(i, j)].map(\.name))
        case .part(let name, let part):
            if let found = member("\(name):\(part)") { return found }
            if shots.contains(where: { $0.name == name }) { return .shots([name]) }
            return breakdown == nil ? nil : .gone("There is no shot `\(name)` in the breakdown.")
        case .cast(let name):
            return member(name) ?? .gone("There is no `\(name)` in the cast.")
        }
    }

    /// One paragraph a mention of the script or a shot, in the order first written, each once; throws every problem
    /// at once. A `#<name>` is the shot of that name, else the member of the cast of that name, which
    /// `PromptContext.named` carries and this says nothing of, else a hex color left as written, else a problem.
    /// Nothing where the scene has neither a script nor shots, whose `#` then names the cast alone.
    public static func definitions(in prompt: String, script: String?, scriptName: String?,
                                   breakdown: Breakdown?, words: Narration?, map: TakeMap,
                                   cast: CastList = CastList(), storyboard: Storyboard? = nil) throws -> [String] {
        guard script != nil || breakdown != nil else { return [] }
        var said: [String] = []
        var seen = Set<String>()
        var problems: [Problem] = []
        let place = script.map { ScriptPlace(places: Narration.scriptPlaces(script: $0), words: words, breakdown: breakdown) }
        for mention in mentions(in: prompt) {
            guard seen.insert(key(mention)).inserted else { continue }
            switch mention {
            case .script:
                guard let script else { problems.append(Problem(mention: mention.written, text: "names the script, but the movie's narration names none")); continue }
                said.append("The script, `\(scriptName ?? "script")`, whole, comments and all:\n```\n\(script)\n```")
            case .lines(let range, let written):
                guard let script else { problems.append(Problem(mention: "#" + written, text: "names lines of the script, but the movie's narration names none")); continue }
                let count = Narration.lineStarts(of: script).count
                guard range.lowerBound >= 1, range.upperBound <= count else {
                    problems.append(Problem(mention: "#" + written, text: range.lowerBound >= 1
                        ? "names lines past the script's last, line \(count)" : "is not lines of the script: write `#script:12` or `#script:12-18`"))
                    continue
                }
                said.append((range.count == 1 ? "Line \(range.lowerBound) of the script:" : "Lines \(range.lowerBound)–\(range.upperBound) of the script:")
                    + "\n" + numbered(range, in: script))
            case .kept(let kept):
                guard let script, let place else { problems.append(Problem(mention: kept.title(in: nil), text: "names lines of the script, but the movie's narration names none")); continue }
                guard let range = kept.locate(in: script) else {
                    problems.append(Problem(mention: kept.title(in: nil), text: "names lines whose words are no longer in the script: \"\(kept.opening)\""))
                    continue
                }
                var head = range.count == 1 ? "Line \(range.lowerBound) of the script" : "Lines \(range.lowerBound)–\(range.upperBound) of the script"
                if let span = span(lines: range, in: script, place: place, words: words, map: map) { head += ", spoken \(span)" }
                said.append(head + ":\n" + numbered(range, in: script))
            case .section(let slug):
                guard let script, let place else { problems.append(Problem(mention: mention.written, text: "names a section of the script, but the movie's narration names none")); continue }
                guard let heading = sections(of: script).first(where: { $0.slug == slug })?.heading else {
                    problems.append(Problem(mention: mention.written, text: "names no heading of the script"))
                    continue
                }
                let range = heading.section
                var head = "The section \"\(heading.title)\" of the script, "
                    + (range.count == 1 ? "line \(range.lowerBound)" : "lines \(range.lowerBound)–\(range.upperBound)")
                if let span = span(lines: range, in: script, place: place, words: words, map: map) { head += ", spoken \(span)" }
                said.append(head + ":\n" + numbered(range, in: script))
            case .quote(let quote):
                guard let script, let place else { problems.append(Problem(mention: mention.written, text: "quotes the script, but the movie's narration names none")); continue }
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
                    if let breakdown, let scene = breakdown.scenes.first(where: { $0.name == name }) {
                        said.append(sceneLine(scene, in: breakdown, words: words))
                        continue
                    }
                    // A member of the cast is `PromptContext.named`'s to carry.
                    if cast.entries.contains(where: { $0.name == name }) { continue }
                    // A color written as hex names no shot, and is the prompt's own text: it is left as written.
                    if isHexColor(name) { continue }
                    problems.append(Problem(mention: mention.written, text: breakdown == nil
                        ? "names no member of the cast" : "names no member of the cast and no shot or scene of the breakdown"))
                    continue
                }
                said.append(shotLine(shot, words: words))
            case .run(let a, let b):
                if cast.entries.contains(where: { $0.name == "\(a)..\(b)" }) { continue }
                guard let shots = breakdown?.shots else {
                    problems.append(Problem(mention: mention.written, text: "names no member of the cast"))
                    continue
                }
                let ends = [a, b].map { end in shots.firstIndex { $0.name == end } }
                for (end, index) in zip([a, b], ends) where index == nil && !(end == b && a == b) {
                    problems.append(Problem(mention: mention.written, text: "names no shot `\(end)`"))
                }
                guard let i = ends[0], let j = ends[1] else { continue }
                let run = shots[min(i, j)...max(i, j)]
                guard run.count > 1, let first = run.first, let last = run.last else { said.append(shotLine(shots[i], words: words)); continue }
                said.append("Shots \(first.number)–\(last.number) of the video, `\(first.name)` to `\(last.name)`, from "
                    + "\(NarrationWords.time(first.start)) to \(NarrationWords.time(last.end)):\n"
                    + run.map { shotLine($0, words: words) }.joined(separator: "\n"))
            case .part(let name, let partName):
                if cast.entries.contains(where: { $0.name == "\(name):\(partName)" }) { continue }
                guard let shot = breakdown?.shots.first(where: { $0.name == name }) else {
                    problems.append(Problem(mention: mention.written, text: breakdown == nil
                        ? "names no member of the cast" : "names no member of the cast and no shot of the breakdown"))
                    continue
                }
                guard let part = Part(rawValue: partName) else {
                    problems.append(Problem(mention: mention.written, text: "names no part of shot `\(name)`: write `:words`, `:note` or `:markers`"))
                    continue
                }
                said.append(partLine(part, of: shot, words: words, map: map, storyboard: storyboard))
            case .cast(let name):
                if !cast.entries.contains(where: { $0.name == name }) {
                    problems.append(Problem(mention: mention.written, text: "names no member of the cast"))
                }
            }
        }
        if !problems.isEmpty { throw Problems(problems: problems) }
        return said
    }

    /// A shot as `#<shot>` carries it: its number, kind, note, stretch and words.
    static func shotLine(_ shot: Breakdown.Shot, words: Narration?) -> String {
        var line = "Shot \(shot.number), `\(shot.name)` (\(shot.kind.rawValue))"
            + (shot.note.map { ": \($0)" + ($0.last.map { ".!?".contains($0) } == true ? "" : ".") } ?? ".")
        line += " From \(NarrationWords.time(shot.start)) to \(NarrationWords.time(shot.end)) of the video."
        if let range = shot.words, let words, range.upperBound <= words.words.count, !range.isEmpty {
            line += " Its words: \"\(words.words[range].map(\.text).joined(separator: " "))\""
        } else {
            line += " No words are spoken in it."
        }
        return line
    }

    /// A scene as `#<scene>` carries it: its name, note and stretch, then each of its shots as `#<shot>` carries it.
    static func sceneLine(_ scene: Breakdown.Scene, in breakdown: Breakdown, words: Narration?) -> String {
        let run = breakdown.shots[scene.shots]
        let first = run.first!, last = run.last!
        let shots = first.number == last.number ? "shot \(first.number)" : "shots \(first.number)–\(last.number)"
        let note = scene.note.map { ": \($0)" + ($0.last.map { ".!?".contains($0) } == true ? "" : ".") } ?? "."
        return "The scene `\(scene.name)`\(note) It runs over \(shots) of the video, from \(NarrationWords.time(first.start)) "
            + "to \(NarrationWords.time(last.end)):\n" + run.map { shotLine($0, words: words) }.joined(separator: "\n")
    }

    /// One part of a shot as `#<shot>:<part>` carries it, an empty part said rather than refused.
    static func partLine(_ part: Part, of shot: Breakdown.Shot, words: Narration?, map: TakeMap, storyboard: Storyboard?) -> String {
        let named = "shot \(shot.number), `\(shot.name)`"
        switch part {
        case .words:
            guard let range = shot.words, let words, range.upperBound <= words.words.count, !range.isEmpty else {
                return "No words are spoken in \(named)."
            }
            let spoken = words.words[range]
            return "The words of \(named), spoken from \(NarrationWords.time(map.video(take: spoken.first!.start))) to "
                + "\(NarrationWords.time(map.video(takeEnd: spoken.last!.end))): \"\(spoken.map(\.text).joined(separator: " "))\""
        case .note:
            guard let note = shot.note, !note.isEmpty else { return "Shot \(shot.number), `\(shot.name)`, has no note." }
            return "The note of \(named): \(note)"
        case .markers:
            let markers = storyboard?.boards.first(where: { $0.name == shot.name })?.markers ?? []
            guard !markers.isEmpty else { return "Shot \(shot.number), `\(shot.name)`, has no markers." }
            return "The markers of \(named), in its own time: "
                + markers.map { "`\($0.name)` at \(PromptContext.seconds($0.time)) s" }.joined(separator: ", ") + "."
        }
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

    /// The mention of a selection's lines Liven writes: the kept form, which names the same words after an edit.
    public static func mention(of selection: NSRange, in script: String) -> String {
        let first = line(of: selection.location, in: script)
        let last = line(of: max(selection.location, NSMaxRange(selection) - 1), in: script)
        return KeptLines.make(lines: first...last, in: script)?.written ?? (first == last ? "#script:\(first)" : "#script:\(first)-\(last)")
    }

    /// A heading's slug, markdown's anchor rule: lowercased, every run of characters other than letters and digits
    /// one `-`, trimmed of `-` at either end.
    public static func slug(_ heading: String) -> String {
        var out = ""
        var gap = false
        for character in heading.lowercased() {
            if character.isLetter || character.isNumber {
                if gap, !out.isEmpty { out.append("-") }
                out.append(character)
                gap = false
            } else {
                gap = true
            }
        }
        return out
    }

    /// The sections `#script:<slug>` names, in the script's order: a second heading of one slug is `<slug>-2`, a
    /// third `<slug>-3`. A heading whose slug is empty or reads as lines names no section.
    public static func sections(of script: String) -> [(slug: String, heading: Narration.ScriptHeading)] {
        var used = Set<String>()
        var out: [(String, Narration.ScriptHeading)] = []
        for heading in Narration.headings(script: script) {
            let base = slug(heading.title)
            guard !base.isEmpty, lines("script:" + base) == nil, !(base.first?.isNumber ?? false) else { continue }
            var name = base
            var n = 1
            while used.contains(name) { n += 1; name = "\(base)-\(n)" }
            used.insert(name)
            out.append((name, heading))
        }
        return out.map { (slug: $0.0, heading: $0.1) }
    }

    /// How many shots' board pictures one prompt carries at most.
    public static let pictureLimit = 6

    /// The shots whose board pictures a prompt carries: each named whole, by `#<shot>`, in a run or in a scene, in
    /// the order named, each once, at most `pictureLimit`. A part of a shot carries none.
    public static func pictured(in prompt: String, breakdown: Breakdown?) -> [String] {
        guard let shots = breakdown?.shots else { return [] }
        var out: [String] = []
        func add(_ name: String) {
            if out.count < pictureLimit, !out.contains(name) { out.append(name) }
        }
        for mention in mentions(in: prompt) {
            switch mention {
            case .shot(let name):
                if shots.contains(where: { $0.name == name }) { add(name) }
                else if let scene = breakdown?.scenes.first(where: { $0.name == name }) { shots[scene.shots].forEach { add($0.name) } }
            case .run(let a, let b):
                guard let i = shots.firstIndex(where: { $0.name == a }), let j = shots.firstIndex(where: { $0.name == b }) else { continue }
                shots[min(i, j)...max(i, j)].forEach { add($0.name) }
            default:
                continue
            }
        }
        return out
    }

    /// A prompt as the model reads it: each kept mention of lines written as its title as the script stands now,
    /// everything else as written.
    public static func plain(_ prompt: String, script: String?) -> String {
        let string = NSMutableString(string: prompt)
        for token in keptTokens(in: prompt).reversed() {
            string.replaceCharacters(in: token.range, with: token.kept.title(in: script))
        }
        return string as String
    }

    /// A mention of the script's lines kept as the words they covered, with the lines it was made at as a hint:
    /// `#⟨script:<a>-<b>:<encoded>⟩`, the text percent-encoded as a link's path is, so no other reader takes anything
    /// inside it. It names the same lines after lines above them move, and nothing once their words are gone.
    public struct KeptLines: Equatable {
        /// What opens one: `#`, U+27E8 and `script:`.
        public static let open = "#\u{27E8}script:"

        public var hint: ClosedRange<Int>
        /// The lines' text as it was, joined by `\n`.
        public var text: String

        public init(hint: ClosedRange<Int>, text: String) {
            self.hint = hint
            self.text = text
        }

        public var written: String {
            KeptLines.open + KeptLines.numbers(hint) + ":"
                + (text.addingPercentEncoding(withAllowedCharacters: UnderlingLinks.allowed) ?? text) + UnderlingLinks.close
        }

        static func numbers(_ range: ClosedRange<Int>) -> String {
            range.count == 1 ? "\(range.lowerBound)" : "\(range.lowerBound)-\(range.upperBound)"
        }

        /// The kept form of lines of a script as it stands; nil where the lines are not all in it.
        public static func make(lines: ClosedRange<Int>, in script: String) -> KeptLines? {
            let ranges = lines.map { ScriptAnnotating.range(ofLine: $0, in: script) }
            guard ranges.allSatisfy({ $0 != nil }) else { return nil }
            return KeptLines(hint: lines, text: ranges.map { (script as NSString).substring(with: $0!) }.joined(separator: "\n"))
        }

        /// The kept form read from its written shape, with or without its `#`; nil for any other shape.
        public static func read(_ written: String) -> KeptLines? {
            let body = written.hasPrefix("#") ? String(written.dropFirst()) : written
            let open = String(KeptLines.open.dropFirst())
            guard body.hasPrefix(open), body.hasSuffix(UnderlingLinks.close) else { return nil }
            let inner = body.dropFirst(open.count).dropLast(UnderlingLinks.close.count)
            guard let colon = inner.firstIndex(of: ":"), let hint = ScriptMentions.lines("script:" + inner[..<colon]) else { return nil }
            let encoded = inner[inner.index(after: colon)...]
            guard encoded.unicodeScalars.allSatisfy({ UnderlingLinks.allowed.contains($0) || $0 == "%" }),
                  let text = String(encoded).removingPercentEncoding else { return nil }
            return KeptLines(hint: hint, text: text)
        }

        /// Each line's comparable words, which `locate` reads; a caller that locates often keeps them.
        public static func lineWords(of script: String) -> [[String]] {
            let string = script as NSString
            return Narration.lineStarts(of: script).indices.map { i in
                ScriptAnnotating.range(ofLine: i + 1, in: script).map { NarrationWords.comparableWords(string.substring(with: $0)) } ?? []
            }
        }

        /// The lines that say the kept words now: a run of whole lines whose first and last carry a word and whose
        /// words are exactly the kept ones, widened by the kept text's wordless lines at either end where the
        /// script's neighbors are wordless too; of several, the one nearest the hint, the earlier on a tie. Kept
        /// text with no words is matched by its exact lines, trailing whitespace aside. Nil where none is found.
        public func locate(in script: String, lineWords given: [[String]]? = nil) -> ClosedRange<Int>? {
            let words = given ?? KeptLines.lineWords(of: script)
            let kept = NarrationWords.comparableWords(text)
            let keptLines = text.components(separatedBy: "\n")
            var found: [ClosedRange<Int>] = []
            if kept.isEmpty {
                let string = script as NSString
                let trim: (String) -> String = { $0.replacingOccurrences(of: "\\s+$", with: "", options: .regularExpression) }
                let want = keptLines.map(trim)
                let have = words.indices.map { i in ScriptAnnotating.range(ofLine: i + 1, in: script).map { trim(string.substring(with: $0)) } ?? "" }
                guard want.count <= have.count else { return nil }
                for s in 0...(have.count - want.count) where Array(have[s..<(s + want.count)]) == want {
                    found.append((s + 1)...(s + want.count))
                }
            } else {
                let lead = keptLines.prefix { NarrationWords.comparableWords($0).isEmpty }.count
                let trail = keptLines.reversed().prefix { NarrationWords.comparableWords($0).isEmpty }.count
                for s in words.indices where !words[s].isEmpty {
                    var at = 0
                    var e = s
                    var end: Int?
                    while e < words.count {
                        let line = words[e]
                        guard at + line.count <= kept.count, Array(kept[at..<(at + line.count)]) == line else { break }
                        at += line.count
                        if at == kept.count, !line.isEmpty { end = e; break }
                        e += 1
                    }
                    guard let end else { continue }
                    var lo = s, hi = end
                    for _ in 0..<lead where lo > 0 && words[lo - 1].isEmpty { lo -= 1 }
                    for _ in 0..<trail where hi + 1 < words.count && words[hi + 1].isEmpty { hi += 1 }
                    found.append((lo + 1)...(hi + 1))
                }
            }
            return found.min { abs($0.lowerBound - hint.lowerBound) < abs($1.lowerBound - hint.lowerBound) }
        }

        /// Its title: `#script:<lines>` where it is found now, else where it was made.
        public func title(in script: String?, lineWords: [[String]]? = nil) -> String {
            "#script:" + KeptLines.numbers(script.flatMap { locate(in: $0, lineWords: lineWords) } ?? hint)
        }

        /// Its first five words, with an ellipsis where there were more, for a refusal to quote.
        var opening: String {
            let words = text.split(whereSeparator: { $0.isWhitespace })
            return words.prefix(5).joined(separator: " ") + (words.count > 5 ? " …" : "")
        }
    }

    /// One mention's identity, so that two spellings of one thing are carried once.
    static func key(_ mention: Mention) -> String {
        switch mention {
        case .script: return "script"
        case .lines(let range, let written): return range == 0...0 ? written : "lines:\(range.lowerBound)-\(range.upperBound)"
        case .kept(let kept):
            let words = NarrationWords.comparableWords(kept.text)
            return words.isEmpty ? kept.written : "kept:" + words.joined(separator: " ")
        case .section(let slug): return "section:" + slug
        case .quote(let quote): return "quote:" + NarrationWords.comparableWords(quote).joined(separator: " ")
        case .shot(let name): return "shot:" + name
        case .run(let a, let b): return a == b ? "shot:" + a : "run:" + [a, b].sorted().joined(separator: "..")
        case .part(let shot, let part): return "part:\(shot):\(part)"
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

    /// When lines of the script are spoken, in the video's time: the span of the script words inside them.
    static func span(lines range: ClosedRange<Int>, in script: String, place: ScriptPlace, words: Narration?, map: TakeMap) -> String? {
        guard let first = ScriptAnnotating.range(ofLine: range.lowerBound, in: script),
              let last = ScriptAnnotating.range(ofLine: range.upperBound, in: script) else { return nil }
        let chars = NSRange(location: first.location, length: NSMaxRange(last) - first.location)
        let inside = place.places.words.indices.filter { NSIntersectionRange(place.places.words[$0].range, chars).length > 0 }
        guard let lo = inside.first, let hi = inside.last else { return nil }
        return span(scriptWords: lo..<(hi + 1), place: place, words: words, map: map)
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
