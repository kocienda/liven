// Clay's type and colour, in one value a host may replace.
//
// System faces, the system's monospaced face for code, and semantic colours, at Tug's sizes and spacing with its
// pixels taken as points. A host that wants another look makes its own `ClayTokens` and hands it to Clay's views.
import AppKit

public struct ClayTokens {
    // MARK: Type

    /// The body's size, and its line height as a multiple of it.
    public var bodySize: CGFloat = 14
    public var lineHeight: CGFloat = 1.6
    /// Headings h1, h2 and h3, as multiples of the body's size.
    public var headingScales: [CGFloat] = [1.25, 1.15, 1.05]
    /// The name on a row ("You", "Opus 5.5"), semibold.
    public var nameSize: CGFloat = 16
    /// The time beside a name.
    public var stampSize: CGFloat = 12
    /// A status bar cell's label, uppercase in the mono face, and its value under it.
    public var cellLabelSize: CGFloat = 9
    public var cellValueSize: CGFloat = 12

    // MARK: Space

    /// The column a row's icon stands in, and the gap between it and the body.
    public var gutter: CGFloat = 36
    public var gutterGap: CGFloat = 4
    /// The space between rows.
    public var rowGap: CGFloat = 16
    /// The rule down a quote's left, and the gap between it and the quote's words.
    public var quoteRule: CGFloat = 3
    public var quoteInset: CGFloat = 12
    /// The space between a reply's blocks, and between the paragraphs inside one.
    public var blockGap: CGFloat = 10
    public var paragraphGap: CGFloat = 6
    /// How far each list nests in, and the corner of a code fence's box.
    public var listIndent: CGFloat = 18
    public var codeRadius: CGFloat = 6
    /// How near the bottom a scroll has to come back to for the transcript to follow it again.
    public var followSlack: CGFloat = 60

    // MARK: Colour

    public var text: NSColor = .labelColor
    public var muted: NSColor = .secondaryLabelColor
    public var faint: NSColor = .tertiaryLabelColor
    public var rule: NSColor = .separatorColor
    public var accent: NSColor = .controlAccentColor
    /// Headings in the entry, and what Tug calls a keyword.
    public var keyword: NSColor = .systemPurple
    /// Code, inline and fenced.
    public var code: NSColor = .systemPink
    /// Links, and what Tug calls a string.
    public var link: NSColor = .linkColor
    public var codeBackground: NSColor = .quaternaryLabelColor
    /// Markup in the entry: a `#`, a `*`, a backtick, a `>`, which stays on screen in this tone.
    public var marker: NSColor = .tertiaryLabelColor
    public var good: NSColor = .systemGreen
    public var caution: NSColor = .systemOrange
    public var danger: NSColor = .systemRed

    public init() {}

    /// Clay's own look.
    public static let standard = ClayTokens()

    // MARK: Faces

    public var body: NSFont { .systemFont(ofSize: bodySize) }
    public var bodyMono: NSFont { .monospacedSystemFont(ofSize: bodySize * 0.93, weight: .regular) }
    public var name: NSFont { .systemFont(ofSize: nameSize, weight: .semibold) }
    public var stamp: NSFont { .systemFont(ofSize: stampSize) }
    public var cellLabel: NSFont { .monospacedSystemFont(ofSize: cellLabelSize, weight: .medium) }
    public var cellValue: NSFont { .monospacedDigitSystemFont(ofSize: cellValueSize, weight: .regular) }

    /// Heading `level`, 1 to 3, bold; a deeper level is drawn as h3.
    public func heading(_ level: Int) -> NSFont {
        let index = min(max(level, 1), headingScales.count) - 1
        return .systemFont(ofSize: bodySize * headingScales[index], weight: .bold)
    }
}
