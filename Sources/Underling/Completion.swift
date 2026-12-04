// Completion in the prompt entry: a trigger character, then a name, offered from a list as it is typed. A host gives the
// entry its providers, one a trigger, each saying what the trigger is, what can be named, which characters a name may
// hold, which names it knows and what each looks like moving; this file is the logic that needs no window: the token
// at the caret, the ranking of names against it, the edit that accepts one, the chips a known name is drawn as, and
// the highlighted row of the list. Underling knows nothing of what the names are; the host fills them.
import CoreGraphics
import Foundation

/// One name the list offers.
public struct UnderlingCompletionItem: Equatable {
    /// What is inserted after the trigger: `pop`.
    public let name: String
    /// The one line beside it.
    public let detail: String
    /// The heading it is listed under: `Enter`, `Curves`.
    public let section: String
    /// What its row shows for it where that is not the name itself: "Snell Roundhand Bold" for `SnellRoundhand-Bold`.
    public let title: String?
    /// The letters of `shown` a query matched, which the row marks.
    public let marks: [NSRange]
    /// The letters of `detail` a query matched.
    public let detailMarks: [NSRange]

    public init(name: String, detail: String, section: String, title: String? = nil,
                marks: [NSRange] = [], detailMarks: [NSRange] = []) {
        self.name = name
        self.detail = detail
        self.section = section
        self.title = title
        self.marks = marks
        self.detailMarks = detailMarks
    }

    /// What the row reads as: its title, else its name.
    public var shown: String { title ?? name }
}

/// What a host completes: its trigger, its names, and a picture of each.
public protocol UnderlingCompletionProvider: AnyObject {
    /// The character a name follows: `!`.
    var trigger: Character { get }
    /// The sections in the order the list shows them.
    var sections: [String] { get }
    /// Every item, in section order.
    func items() -> [UnderlingCompletionItem]
    /// Whether a name is one the provider knows, so that it is drawn as a chip.
    func knows(_ name: String) -> Bool
    /// Whether a character can stand in one of its names, after the trigger. A lowercase letter, a digit or a hyphen
    /// unless the provider says otherwise (`UnderlingCompletion.isNameCharacter`).
    func isNameCharacter(_ c: unichar) -> Bool
    /// Frames of a looping preview, `side` points square at `scale`; called off the main thread; empty for none.
    func previewFrames(for item: UnderlingCompletionItem, side: CGFloat, scale: CGFloat) -> [CGImage]
    /// Which of an item's `count` frames a row shows still, when it is not the highlighted one; the last unless the
    /// provider says otherwise.
    func restingFrame(for item: UnderlingCompletionItem, count: Int) -> Int
    /// What a known name's chip shows in place of the name, after the trigger; nil for the name itself, which is
    /// what a provider's chips show unless it says otherwise.
    func title(of name: String) -> String?
    /// Whether a known name's chip is drawn in the caution tone: it is known, but what it names is gone. False
    /// unless the provider says otherwise.
    func caution(of name: String) -> Bool
    /// A known name's chip's tooltip; nil for none, unless the provider says otherwise.
    func tip(of name: String) -> String?
    /// Where the provider's chips stand in a text, for a provider whose chips are not all a trigger and a run of
    /// name characters; nil for the usual chips (`UnderlingCompletion.chips`).
    func chipRanges(in text: String) -> [NSRange]?
    /// The token being completed at a collapsed caret and its query, for a provider whose token is not its trigger
    /// and a run of name characters; nil for the usual token (`UnderlingCompletion.query`).
    func token(in text: String, caret: Int) -> (range: NSRange, query: String)?
    /// The items for a query in the order the list shows them, for a provider that ranks its own; nil for the usual
    /// ranking (`UnderlingCompletion.rank`).
    func ranked(for query: String) -> [UnderlingCompletionItem]?
    /// The edit that accepts an item, for a provider that accepts in its own way, and whether the list stays open
    /// after it; nil for the usual acceptance (`UnderlingCompletion.accept`). `descending` is true for Tab, which may
    /// go into what the item holds rather than take it.
    func acceptance(of item: UnderlingCompletionItem, replacing range: NSRange, in text: String,
                    descending: Bool) -> UnderlingCompletionAcceptance?
    /// Called when the provider's items changed on their own, so the entry updates its list; set by the entry. A
    /// provider whose items never change on their own need not store it.
    var onChange: (() -> Void)? { get set }
}

public extension UnderlingCompletionProvider {
    func isNameCharacter(_ c: unichar) -> Bool { UnderlingCompletion.isNameCharacter(c) }
    func restingFrame(for item: UnderlingCompletionItem, count: Int) -> Int { count - 1 }
    func title(of name: String) -> String? { nil }
    func caution(of name: String) -> Bool { false }
    func tip(of name: String) -> String? { nil }
    func chipRanges(in text: String) -> [NSRange]? { nil }
    func token(in text: String, caret: Int) -> (range: NSRange, query: String)? { nil }
    func ranked(for query: String) -> [UnderlingCompletionItem]? { nil }
    func acceptance(of item: UnderlingCompletionItem, replacing range: NSRange, in text: String,
                    descending: Bool) -> UnderlingCompletionAcceptance? { nil }
    var onChange: (() -> Void)? {
        get { nil }
        set {}
    }
}

/// What accepting an item does: its edit, and whether the list stays open at the caret after it.
public struct UnderlingCompletionAcceptance: Equatable {
    public var edit: UnderlingEntryEditing.Edit
    public var keepsOpen: Bool

    public init(edit: UnderlingEntryEditing.Edit, keepsOpen: Bool = false) {
        self.edit = edit
        self.keepsOpen = keepsOpen
    }
}

public enum UnderlingCompletion {
    /// Whether a character can stand in a name: a lowercase letter, a digit or a hyphen.
    public static func isNameCharacter(_ c: unichar) -> Bool {
        (c >= 0x61 && c <= 0x7A) || (c >= 0x30 && c <= 0x39) || c == 0x2D
    }

    /// Whether a trigger may stand after this character: at the text's start, after whitespace or after `(`.
    public static func opens(_ string: NSString, before location: Int) -> Bool {
        guard location > 0 else { return true }
        let c = string.character(at: location - 1)
        if c == 0x28 { return true }
        guard let scalar = Unicode.Scalar(c) else { return false }
        return CharacterSet.whitespacesAndNewlines.contains(scalar)
    }

    /// The token being completed at a collapsed caret: the trigger at the start of the text or after whitespace or
    /// `(`, then name characters (`names`, `[a-z0-9-]` unless given) up to the caret. Nil otherwise. The range runs
    /// from the trigger through the name characters that follow the caret as well, so accepting replaces the whole
    /// word; the query is what stands before the caret.
    public static func query(in text: String, caret: Int, trigger: Character,
                             names isName: (unichar) -> Bool = isNameCharacter) -> (range: NSRange, query: String)? {
        let string = text as NSString
        guard caret >= 0, caret <= string.length, let mark = String(trigger).utf16.first,
              String(trigger).utf16.count == 1 else { return nil }
        var start = caret
        while start > 0, isName(string.character(at: start - 1)) { start -= 1 }
        guard start > 0, string.character(at: start - 1) == mark, opens(string, before: start - 1) else { return nil }
        var end = caret
        while end < string.length, isName(string.character(at: end)) { end += 1 }
        let range = NSRange(location: start - 1, length: end - start + 1)
        return (range, string.substring(with: NSRange(location: start, length: caret - start)))
    }

    /// The token at a selection, which must be collapsed: nil for a selection that covers text.
    public static func query(in text: String, selection: NSRange, trigger: Character,
                             names isName: (unichar) -> Bool = isNameCharacter) -> (range: NSRange, query: String)? {
        guard selection.length == 0 else { return nil }
        return query(in: text, caret: selection.location, trigger: trigger, names: isName)
    }

    /// Items for a query: names with the query as a prefix first, then containing it, then with its letters in order;
    /// each group keeps section order; an empty query gives everything. An item with a title is found by either, the
    /// title read without its spaces, since a typed name holds none.
    public static func rank(_ items: [UnderlingCompletionItem], query: String) -> [UnderlingCompletionItem] {
        guard !query.isEmpty else { return items }
        return rank(items, keys: items.map(RankKey.init), query: query)
    }

    /// What an item is ranked by: its name and its title, lowercased, the title with no spaces. A provider with many
    /// items works them out once and ranks with them at every keystroke.
    public struct RankKey: Sendable {
        let name: String
        let title: String?
        /// The two as bytes, which the common case, a query of plain ASCII, is matched on.
        let nameBytes: [UInt8]
        let titleBytes: [UInt8]?

        public init(_ item: UnderlingCompletionItem) {
            name = item.name.lowercased()
            title = item.title.map { $0.lowercased().filter { $0 != " " } }
            nameBytes = Array(name.utf8)
            titleBytes = title.map { Array($0.utf8) }
        }
    }

    /// `rank` with each item's key worked out already, `keys[i]` the key of `items[i]`.
    public static func rank(_ items: [UnderlingCompletionItem], keys: [RankKey], query: String) -> [UnderlingCompletionItem] {
        let query = query.lowercased()
        guard !query.isEmpty, keys.count == items.count else { return items }
        // An ASCII query is matched on bytes: a byte of it can only ever match the same character.
        let ascii = query.utf8.allSatisfy { $0 < 0x80 }
        let bytes = Array(query.utf8)
        func starts(_ text: [UInt8]) -> Bool { text.count >= bytes.count && text[0..<bytes.count].elementsEqual(bytes) }
        func holds(_ text: [UInt8]) -> Bool {
            guard text.count >= bytes.count else { return false }
            let first = bytes[0]
            var i = 0
            while i <= text.count - bytes.count {
                if text[i] == first, text[i..<i + bytes.count].elementsEqual(bytes) { return true }
                i += 1
            }
            return false
        }
        func holdsInOrder(_ text: [UInt8]) -> Bool {
            var at = 0
            for b in bytes {
                while at < text.count, text[at] != b { at += 1 }
                guard at < text.count else { return false }
                at += 1
            }
            return true
        }
        var prefixed: [UnderlingCompletionItem] = [], containing: [UnderlingCompletionItem] = []
        var ordered: [UnderlingCompletionItem] = []
        for (item, key) in zip(items, keys) {
            if ascii {
                if starts(key.nameBytes) || key.titleBytes.map(starts) == true {
                    prefixed.append(item)
                } else if holds(key.nameBytes) || key.titleBytes.map(holds) == true {
                    containing.append(item)
                } else if holdsInOrder(key.nameBytes) {
                    ordered.append(item)
                }
                continue
            }
            let name = key.name
            let title = key.title
            if name.hasPrefix(query) || title?.hasPrefix(query) == true {
                prefixed.append(item)
            } else if name.contains(query) || title?.contains(query) == true {
                containing.append(item)
            } else if inOrder(query, in: name) {
                ordered.append(item)
            }
        }
        return prefixed + containing + ordered
    }

    /// Whether every character of `query` stands in `name`, in the same order.
    static func inOrder(_ query: String, in name: String) -> Bool {
        var rest = name[...]
        for c in query {
            guard let at = rest.firstIndex(of: c) else { return false }
            rest = rest[rest.index(after: at)...]
        }
        return true
    }

    /// The edit that accepts an item: the token replaced by trigger + name + one space (no space added when a space
    /// already follows), caret after it.
    public static func accept(_ item: UnderlingCompletionItem, replacing range: NSRange, in text: String,
                              trigger: Character) -> UnderlingEntryEditing.Edit {
        let string = text as NSString
        let end = NSMaxRange(range)
        let spaced = end < string.length && string.character(at: end) == 0x20
        let replacement = String(trigger) + item.name + (spaced ? "" : " ")
        return UnderlingEntryEditing.Edit(range: range, replacement: replacement,
                                          caret: range.location + (replacement as NSString).length + (spaced ? 1 : 0))
    }

    /// Chip ranges: every trigger + known name standing as a token (start or after whitespace or `(`, ending at
    /// whitespace, punctuation or the end).
    public static func chips(in text: String, trigger: Character, knows: (String) -> Bool,
                             names isName: (unichar) -> Bool = isNameCharacter) -> [NSRange] {
        let string = text as NSString
        guard let mark = String(trigger).utf16.first, String(trigger).utf16.count == 1 else { return [] }
        let closers = CharacterSet.whitespacesAndNewlines.union(.punctuationCharacters).union(.symbols)
        var chips: [NSRange] = []
        var at = 0
        while at < string.length {
            guard string.character(at: at) == mark, opens(string, before: at) else { at += 1; continue }
            var end = at + 1
            while end < string.length, isName(string.character(at: end)) { end += 1 }
            let ends = end == string.length || Unicode.Scalar(string.character(at: end)).map { closers.contains($0) } == true
            if end > at + 1, ends, knows(string.substring(with: NSRange(location: at + 1, length: end - at - 1))) {
                chips.append(NSRange(location: at, length: end - at))
            }
            at = max(end, at + 1)
        }
        return chips
    }
}

/// The list as it stands: the items it offers and the one highlighted.
public struct UnderlingCompletionState: Equatable {
    public var items: [UnderlingCompletionItem]
    /// Wraps at both ends.
    public var highlighted: Int

    public init(items: [UnderlingCompletionItem], highlighted: Int = 0) {
        self.items = items
        self.highlighted = highlighted
    }

    /// Moves the highlight `step` rows down (up when negative), wrapping past either end.
    public mutating func move(by step: Int) {
        guard !items.isEmpty else { return }
        highlighted = ((highlighted + step) % items.count + items.count) % items.count
    }

    /// The highlighted item, when there is one.
    public var current: UnderlingCompletionItem? {
        items.indices.contains(highlighted) ? items[highlighted] : nil
    }
}
