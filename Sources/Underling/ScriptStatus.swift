// The Script's own furniture, which the prompt's entry does not have: the status line under it, with the caret's line
// and column and the counts of lines, words and characters, and the spaces and tabs drawn on request, a choice kept
// for every Script under one defaults key. The current line's highlight is drawn by the text view itself
// (`UnderlingScriptTextView.currentLineRect`).

import AppKit

/// What the status line says: the caret's place and the text's counts, worked out apart so a caret move counts no
/// words.
public struct UnderlingScriptStatus: Equatable, Sendable {
    public var line = 1
    public var column = 1
    /// The characters selected, 0 at a caret.
    public var selected = 0
    public var lines = 1
    public var words = 0
    public var characters = 0

    public init(line: Int = 1, column: Int = 1, selected: Int = 0, lines: Int = 1, words: Int = 0, characters: Int = 0) {
        self.line = line
        self.column = column
        self.selected = selected
        self.lines = lines
        self.words = words
        self.characters = characters
    }

    /// The counts of a text: its lines, as an editor numbers them (a text ending in a newline has an empty last line),
    /// its words as the system breaks them, and its characters as a reader counts them.
    public static func counts(of text: String) -> (lines: Int, words: Int, characters: Int) {
        let ns = text as NSString
        var words = 0
        ns.enumerateSubstrings(in: NSRange(location: 0, length: ns.length), options: [.byWords, .substringNotRequired]) {
            _, _, _, _ in words += 1
        }
        let lines = text.reduce(1) { $1 == "\n" ? $0 + 1 : $0 }
        return (lines, words, text.count)
    }

    /// The caret's line and column, both from 1, the column counted in characters a reader sees, and the characters
    /// a selection holds; the caret is the selection's end, where the next key acts.
    public static func place(of selection: NSRange, in text: String) -> (line: Int, column: Int, selected: Int) {
        let ns = text as NSString
        let caret = min(NSMaxRange(selection), ns.length)
        // The line by its newlines, read as one copy of the characters before the caret; the column by the
        // characters a reader sees on the caret's line alone.
        var units = [unichar](repeating: 0, count: caret)
        ns.getCharacters(&units, range: NSRange(location: 0, length: caret))
        var line = 1, lineStart = 0
        for (i, unit) in units.enumerated() where unit == 0x0A {
            line += 1
            lineStart = i + 1
        }
        let column = ns.substring(with: NSRange(location: lineStart, length: caret - lineStart)).count + 1
        let clipped = NSIntersectionRange(selection, NSRange(location: 0, length: ns.length))
        return (line, column, clipped.length == 0 ? 0 : ns.substring(with: clipped).count)
    }

    /// Counts a text as `counts(of:)` does, paragraph by paragraph, keeping each paragraph's counts so that a
    /// keystroke, which changes one paragraph, has only that one counted again. A word never runs across a newline,
    /// so the paragraphs' words add up to the text's.
    public final class Counter {
        private var kept: [String: (words: Int, characters: Int)] = [:]

        public init() {}

        public func counts(of text: String) -> (lines: Int, words: Int, characters: Int) {
            let ns = text as NSString
            var units = [unichar](repeating: 0, count: ns.length)
            ns.getCharacters(&units, range: NSRange(location: 0, length: ns.length))
            var next: [String: (words: Int, characters: Int)] = [:]
            var lines = 1, words = 0, characters = 0
            var start = 0
            func paragraph(_ end: Int) {
                let piece = ns.substring(with: NSRange(location: start, length: end - start))
                let counted = next[piece] ?? kept[piece] ?? {
                    let whole = UnderlingScriptStatus.counts(of: piece)
                    return (whole.words, whole.characters)
                }()
                next[piece] = counted
                words += counted.words
                characters += counted.characters
            }
            for (i, unit) in units.enumerated() where unit == 0x0A {
                paragraph(i)
                // The newline is a character and a line of its own, but for one that ends a `\r\n`, which a reader
                // counts as one character, and `counts(of:)` as no line break.
                let crlf = i > start && units[i - 1] == 0x0D
                characters += crlf ? 0 : 1
                lines += crlf ? 0 : 1
                start = i + 1
            }
            paragraph(units.count)
            kept = next
            return (lines, words, characters)
        }
    }

    /// The caret's half: "Line 3, Column 12", with the selection's characters after it.
    public var placeText: String {
        let place = "Line \(Self.number(line)), Column \(Self.number(column))"
        return selected == 0 ? place : place + " (\(Self.number(selected)) selected)"
    }

    /// The counts' half: "120 lines   900 words   5,000 characters".
    public var countsText: String {
        [Self.counted(lines, "line"), Self.counted(words, "word"), Self.counted(characters, "character")]
            .joined(separator: "   ")
    }

    private static func counted(_ n: Int, _ noun: String) -> String { "\(number(n)) \(noun)\(n == 1 ? "" : "s")" }

    private static func number(_ n: Int) -> String {
        n.formatted(.number.grouping(.automatic).locale(Locale(identifier: "en_US")))
    }
}

/// The line under the Script: the caret's place at its left, the counts at its right, in the quiet tone.
public final class UnderlingScriptStatusBar: NSView {
    public static let height: CGFloat = 22
    let place = NSTextField(labelWithString: "")
    let counts = NSTextField(labelWithString: "")
    private let rule = NSBox()

    public var status = UnderlingScriptStatus() {
        didSet {
            guard status != oldValue else { return }
            place.stringValue = status.placeText
            counts.stringValue = status.countsText
        }
    }

    public override init(frame: NSRect) {
        super.init(frame: frame)
        rule.boxType = .separator
        for v in [rule, place, counts] as [NSView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            addSubview(v)
        }
        for label in [place, counts] {
            label.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
            label.textColor = .secondaryLabelColor
            label.lineBreakMode = .byTruncatingTail
            label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        }
        place.stringValue = status.placeText
        counts.stringValue = status.countsText
        counts.alignment = .right
        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: Self.height),
            rule.topAnchor.constraint(equalTo: topAnchor),
            rule.leadingAnchor.constraint(equalTo: leadingAnchor),
            rule.trailingAnchor.constraint(equalTo: trailingAnchor),
            place.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            place.centerYAnchor.constraint(equalTo: centerYAnchor, constant: 0.5),
            counts.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            counts.centerYAnchor.constraint(equalTo: centerYAnchor, constant: 0.5),
            counts.leadingAnchor.constraint(greaterThanOrEqualTo: place.trailingAnchor, constant: 16),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }
}

/// Whether the Script draws its spaces and tabs: one choice for every Script, kept in the defaults, and told to each
/// Script by a notification when it changes.
public enum UnderlingInvisibles {
    public nonisolated(unsafe) static var defaults = UserDefaults.standard
    public static let key = "UnderlingShowsInvisibles"
    public static let changed = Notification.Name("UnderlingInvisiblesChanged")

    public static var shown: Bool {
        get { defaults.bool(forKey: key) }
        set {
            guard newValue != shown else { return }
            defaults.set(newValue, forKey: key)
            NotificationCenter.default.post(name: changed, object: nil)
        }
    }
}

/// A layout manager that draws a middle dot over each space and an arrow over each tab, in the faint tone, when asked.
final class UnderlingInvisiblesLayoutManager: NSLayoutManager {
    var showsInvisibles = false
    var color: NSColor = .tertiaryLabelColor

    static let spaceMark = "·"
    static let tabMark = "→"

    override func drawGlyphs(forGlyphRange glyphsToShow: NSRange, at origin: NSPoint) {
        super.drawGlyphs(forGlyphRange: glyphsToShow, at: origin)
        guard showsInvisibles, let storage = textStorage else { return }
        let characters = characterRange(forGlyphRange: glyphsToShow, actualGlyphRange: nil)
        let ns = storage.string as NSString
        for index in characters.location ..< NSMaxRange(characters) {
            let c = ns.character(at: index)
            guard c == 0x20 || c == 0x09 else { continue }
            let glyph = glyphIndexForCharacter(at: index)
            let font = storage.attribute(.font, at: index, effectiveRange: nil) as? NSFont ?? .systemFont(ofSize: 12)
            let fragment = lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil)
            let at = location(forGlyphAt: glyph)
            let mark = NSAttributedString(string: c == 0x09 ? Self.tabMark : Self.spaceMark,
                                          attributes: [.font: font, .foregroundColor: color])
            let advance = boundingRect(forGlyphRange: NSRange(location: glyph, length: 1), in: textContainers[0]).width
            let x = origin.x + fragment.minX + at.x + (c == 0x09 ? 1 : max(0, (advance - mark.size().width) / 2))
            let y = origin.y + fragment.minY + at.y - font.ascender
            mark.draw(at: NSPoint(x: x, y: y))
        }
    }
}
