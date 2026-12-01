// Find and replace over a text, with no window, as Tug's find engine has it over its editors: a query and its options
// (case, whole word, regular expression) as one value, its matches over a text with a cap on how many are counted,
// the current match and its place among them, the landing a search makes as it is typed, Find Next and Find Previous
// wrapping round the text, Replace, which always replaces, and Replace All as one edit. A regular expression's
// replacement takes `$1` to `$9`, `$&` and `$$`; every replacement takes `\n`, `\r`, `\t` and `\\` as the characters
// they name. A pattern that is not valid is reported, never thrown. A match of no length is never a match.
import Foundation

public struct UnderlingFind: Equatable, Sendable {
    public typealias Edit = UnderlingLineEditing.Edit

    /// How a query matches, kept app-wide by the bar that edits it.
    public struct Options: Equatable, Hashable, Sendable, Codable {
        public var caseSensitive: Bool
        public var wholeWord: Bool
        public var regex: Bool

        public init(caseSensitive: Bool = false, wholeWord: Bool = false, regex: Bool = false) {
            self.caseSensitive = caseSensitive
            self.wholeWord = wholeWord
            self.regex = regex
        }
    }

    /// The matches a query found: in order, at most the limit asked for, and whether there were more.
    public struct Matches: Equatable, Sendable {
        public var ranges: [NSRange]
        public var capped: Bool
    }

    /// What the bar's count says: how many, which of them is selected (from 0), and whether the count was cut short.
    public struct Info: Equatable, Sendable {
        public var count: Int
        public var current: Int?
        public var capped: Bool

        public init(count: Int, current: Int?, capped: Bool) {
            self.count = count
            self.current = current
            self.capped = capped
        }

        public static let none = Info(count: 0, current: nil, capped: false)
    }

    /// How many matches the count enumerates before it says "N+", so a query over a long text cannot stall typing.
    public static let countLimit = 5000

    public var pattern: String
    public var options: Options
    private let expression: NSRegularExpression?

    /// Why the pattern cannot be searched for: a regular expression that does not compile. Nil for a valid pattern
    /// and for an empty one, which is no search rather than a wrong one.
    public let problem: String?

    public init(_ pattern: String, options: Options = Options()) {
        self.pattern = pattern
        self.options = options
        if options.regex, !pattern.isEmpty {
            var regexOptions: NSRegularExpression.Options = [.anchorsMatchLines]
            if !options.caseSensitive { regexOptions.insert(.caseInsensitive) }
            do {
                expression = try NSRegularExpression(pattern: pattern, options: regexOptions)
                problem = nil
            } catch {
                expression = nil
                problem = "The pattern is not a valid regular expression."
            }
        } else {
            expression = nil
            problem = nil
        }
    }

    public static func == (a: UnderlingFind, b: UnderlingFind) -> Bool {
        a.pattern == b.pattern && a.options == b.options
    }

    /// Whether there is anything to search for: a pattern that is not empty and is valid.
    public var isActive: Bool { !pattern.isEmpty && problem == nil }

    // MARK: Matching

    /// Each match from `start` on, in order, with its groups (the whole match first), until `body` says stop.
    func enumerate(in text: String, from start: Int = 0, _ body: ([NSRange]) -> Bool) {
        guard isActive else { return }
        let string = text as NSString
        guard start <= string.length else { return }
        if let expression {
            expression.enumerateMatches(in: text, options: [.withTransparentBounds, .withoutAnchoringBounds],
                                        range: NSRange(location: start, length: string.length - start)) { result, _, stop in
                guard let result, result.range.length > 0, result.range.location != NSNotFound else { return }
                guard wholeWordAccepts(result.range, in: string) else { return }
                let groups = (0 ..< result.numberOfRanges).map { result.range(at: $0) }
                if !body(groups) { stop.pointee = true }
            }
            return
        }
        var compare: NSString.CompareOptions = [.literal]
        if !options.caseSensitive { compare.insert(.caseInsensitive) }
        var at = start
        while at < string.length {
            let found = string.range(of: pattern, options: compare, range: NSRange(location: at, length: string.length - at))
            guard found.location != NSNotFound, found.length > 0 else { return }
            if wholeWordAccepts(found, in: string) {
                if !body([found]) { return }
                at = NSMaxRange(found)
            } else {
                at = found.location + 1
            }
        }
    }

    /// Whether a match stands as a whole word: at each end, the character outside it or the one inside it is not a
    /// word character, as CodeMirror's whole-word test reads it.
    private func wholeWordAccepts(_ range: NSRange, in string: NSString) -> Bool {
        guard options.wholeWord else { return true }
        func word(_ at: Int) -> Bool {
            guard at >= 0, at < string.length else { return false }
            let character = string.character(at: at)
            guard let scalar = Unicode.Scalar(character) else { return true }
            return CharacterSet.alphanumerics.contains(scalar) || character == 0x5F
        }
        let start = range.location
        let end = NSMaxRange(range)
        let startOK = !word(start - 1) || !word(start)
        let endOK = !word(end - 1) || !word(end)
        return startOK && endOK
    }

    /// The matches in a text, at most `limit` of them, and whether there were more.
    public func matches(in text: String, limit: Int = UnderlingFind.countLimit) -> Matches {
        var ranges: [NSRange] = []
        var capped = false
        enumerate(in: text) { groups in
            if ranges.count >= limit { capped = true; return false }
            ranges.append(groups[0])
            return true
        }
        return Matches(ranges: ranges, capped: capped)
    }

    /// The bar's count for a text and its selection: how many matches, capped, and which one the selection is, the
    /// ordinal counted past the cap where the selection lies beyond it.
    public func info(in text: String, selection: NSRange) -> Info {
        guard isActive else { return .none }
        var count = 0
        var current: Int?
        var capped = false
        enumerate(in: text) { groups in
            let match = groups[0]
            if count >= UnderlingFind.countLimit {
                capped = true
                if current != nil || selection.length == 0 || match.location > selection.location { return false }
            }
            if match == selection { current = count }
            count += 1
            return true
        }
        return Info(count: min(count, UnderlingFind.countLimit), current: current, capped: capped)
    }

    // MARK: Moving

    /// The match a search lands on as it is typed: the first that starts at or after the anchor (where the reader
    /// is, or the selection's start for Use Selection for Find), or the text's first where none does.
    public func landing(in text: String, anchor: Int) -> NSRange? {
        firstMatch(in: text, from: max(0, anchor)) ?? firstMatch(in: text, from: 0)
    }

    /// Find Next: the first match that starts at or after the selection's end and is not the selection, wrapping to
    /// the text's first.
    public func next(in text: String, after selection: NSRange) -> NSRange? {
        var found: NSRange?
        enumerate(in: text, from: min(NSMaxRange(selection), (text as NSString).length)) { groups in
            if groups[0] == selection { return true }
            found = groups[0]
            return false
        }
        return found ?? firstMatch(in: text, from: 0)
    }

    /// Find Previous: the last match that ends at or before the selection's start and is not the selection,
    /// wrapping to the text's last.
    public func previous(in text: String, before selection: NSRange) -> NSRange? {
        var before: NSRange?
        var last: NSRange?
        enumerate(in: text) { groups in
            let match = groups[0]
            if NSMaxRange(match) <= selection.location, match != selection { before = match }
            last = match
            return true
        }
        return before ?? last
    }

    private func firstMatch(in text: String, from start: Int) -> NSRange? {
        var found: NSRange?
        enumerate(in: text, from: start) { groups in
            found = groups[0]
            return false
        }
        return found
    }

    private func groups(of match: NSRange, in text: String) -> [NSRange]? {
        var found: [NSRange]?
        enumerate(in: text, from: match.location) { groups in
            if groups[0] == match { found = groups }
            return false
        }
        return found
    }

    // MARK: Replacing

    /// What replaces one match: the replacement with `\n`, `\r`, `\t` and `\\` unquoted, and for a regular
    /// expression its `$1` to `$9`, `$&` and `$$` filled from the match's groups.
    public func replacement(_ template: String, for groups: [NSRange], in text: String) -> String {
        let unquoted = Self.unquote(template)
        guard options.regex else { return unquoted }
        let string = text as NSString
        var result = ""
        let characters = Array(unquoted)
        var i = 0
        while i < characters.count {
            let character = characters[i]
            if character == "$", i + 1 < characters.count {
                let next = characters[i + 1]
                if next == "$" { result.append("$"); i += 2; continue }
                if next == "&" { result += string.substring(with: groups[0]); i += 2; continue }
                if let digit = next.wholeNumberValue, next.isASCII, digit > 0, digit < groups.count {
                    let group = groups[digit]
                    if group.location != NSNotFound { result += string.substring(with: group) }
                    i += 2
                    continue
                }
            }
            result.append(character)
            i += 1
        }
        return result
    }

    /// `\n`, `\r`, `\t` and `\\` in a replacement as the characters they name.
    static func unquote(_ text: String) -> String {
        var result = ""
        var escaping = false
        for character in text {
            if escaping {
                switch character {
                case "n": result.append("\n")
                case "r": result.append("\r")
                case "t": result.append("\t")
                case "\\": result.append("\\")
                default: result.append("\\"); result.append(character)
                }
                escaping = false
            } else if character == "\\" {
                escaping = true
            } else {
                result.append(character)
            }
        }
        if escaping { result.append("\\") }
        return result
    }

    /// Replace: the selected match replaced, or where the selection is not a match, the next one; the match after
    /// it, in the text as changed, selected, or a caret after the replacement where there is none. Nil where there is
    /// no match.
    public func replacing(in text: String, selection: NSRange, with template: String) -> Edit? {
        let target: NSRange
        if let groups = groups(of: selection, in: text), groups[0] == selection {
            target = selection
        } else if let next = next(in: text, after: selection) {
            target = next
        } else {
            return nil
        }
        guard let groups = groups(of: target, in: text) else { return nil }
        let insert = replacement(template, for: groups, in: text)
        let changed = (text as NSString).replacingCharacters(in: target, with: insert)
        let end = target.location + (insert as NSString).length
        var following: NSRange?
        enumerate(in: changed, from: end) { found in following = found[0]; return false }
        if following == nil { following = firstMatch(in: changed, from: 0) }
        if let candidate = following, NSIntersectionRange(candidate, NSRange(location: target.location, length: end - target.location)).length > 0 {
            following = nil
        }
        return Edit(range: target, replacement: insert, selection: following ?? NSRange(location: end, length: 0))
    }

    /// Replace All: every match replaced, as one edit from the first to the last, the selection carried through it.
    /// Nil where there is no match.
    public func replacingAll(in text: String, selection: NSRange, with template: String) -> Edit? {
        var changes: [UnderlingLineEditing.Change] = []
        enumerate(in: text) { groups in
            changes.append(.init(location: groups[0].location, length: groups[0].length,
                                 insert: replacement(template, for: groups, in: text)))
            return true
        }
        guard !changes.isEmpty else { return nil }
        return UnderlingLineEditing.edit(text, changes, selection: selection)
    }
}
