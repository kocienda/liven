// Underling's type and color, in one value a host may replace.
//
// System faces, the system's monospaced face for code, and semantic colors, at Tug's sizes and spacing with its
// pixels taken as points. A host that wants another look makes its own `UnderlingTokens` and hands it to Underling's views.
import AppKit

public struct UnderlingTokens {
    // MARK: Type

    /// The body's size, and its line height as a multiple of it.
    public var bodySize: CGFloat = 12
    public var lineHeight: CGFloat = 1.5
    /// Whether the body is set in italics, as a note of thinking is.
    public var italicBody = false
    /// Headings h1, h2 and h3, as multiples of the body's size.
    public var headingScales: [CGFloat] = [1.25, 1.15, 1.05]
    /// The name on a row ("You", "Opus 5.5"), semibold: Tug's 0.95 of the body.
    public var nameSize: CGFloat = 11.4
    /// The time beside a name, a point under the body.
    public var stampSize: CGFloat = 11
    /// A row's attribution icon, 1.2 of the body, and a Copy's icon, a point under the body.
    public var rowIconSize: CGFloat = 14.4
    public var copyIconSize: CGFloat = 11
    /// The line a turn ends on, two points under the body, and the space between its items, 0.75 of the body.
    public var endLineSize: CGFloat = 10
    public var endLineGap: CGFloat = 9
    /// The prompt entry's size, and whether it is set in the mono face.
    public var entrySize: CGFloat = 12
    public var entryMono = true
    /// A status bar cell's label, uppercase in the mono face and tracked 0.18 of its size, and its value under it,
    /// bold.
    public var cellLabelSize: CGFloat = 7
    public var cellLabelTracking: CGFloat = 0.18
    public var cellValueSize: CGFloat = 10
    /// Each cell's width in the value face's zeros, so a value that changes never moves its neighbor: Tug's 18ch,
    /// 15ch and 14ch.
    public var cellWidths: (state: CGFloat, time: CGFloat, context: CGFloat) = (18, 15, 14)
    /// The space between cells, and how far a label's rule ticks down at each end.
    public var cellGap: CGFloat = 26
    /// The size whose zero a cell's width is counted in: Tug's status row is set at 10.
    public var cellZeroSize: CGFloat = 10
    public var cellTick: CGFloat = 5

    // MARK: Space

    /// The column a row's icon stands in, flush left in it, and the gap between it and the body.
    public var gutter: CGFloat = 20
    public var gutterGap: CGFloat = 6
    /// The room between the transcript's edge and its rows.
    public var listInset: CGFloat = 8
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
    /// How tall a tool call's text or diff body grows before it scrolls.
    public var bodyCap: CGFloat = 280

    // MARK: Accordion

    /// An accordion header's height, its title's size, and the room before its chevron and after its detail.
    public var accordionHeaderHeight: CGFloat = 28
    public var accordionTitleSize: CGFloat = 13
    public var accordionInset: CGFloat = 8
    /// The disclosure chevron's box and the gap between it and the title.
    public var accordionTriangleSize: CGFloat = 10
    public var accordionTriangleGap: CGFloat = 6

    // MARK: Color

    public var text: NSColor = .labelColor
    public var muted: NSColor = .secondaryLabelColor
    public var faint: NSColor = .tertiaryLabelColor
    public var rule: NSColor = .separatorColor
    public var accent: NSColor = .controlAccentColor
    /// The wave under a reply in flight: the accent in the light appearance, white in the dark.
    public var wave: NSColor = NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? .white : .controlAccentColor
    }
    /// Headings in the entry, and what Tug calls a keyword.
    public var keyword: NSColor = .systemPurple
    /// Code, inline and fenced.
    public var code: NSColor = .systemPink
    /// Links, and what Tug calls a string.
    public var link: NSColor = .linkColor
    public var codeBackground: NSColor = .quaternaryLabelColor
    /// The Script's current line, under its text: fainter than any mark drawn on the words.
    public var currentLine: NSColor = NSColor(name: nil) { appearance in
        NSColor.labelColor.withAlphaComponent(appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? 0.06 : 0.04)
    }
    /// Markup in the entry: a `#`, a `*`, a backtick, a `>`, which stays on screen in this tone.
    public var marker: NSColor = .tertiaryLabelColor
    /// A name completion knows, drawn as a chip: its words, and the rounded fill behind them.
    /// In the dark appearance the accent is lifted toward white, so the words read over their own tinted fill.
    public var atom: NSColor = NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor.controlAccentColor.blended(withFraction: 0.55, of: .white) ?? .white
            : .controlAccentColor
    }
    public var atomBackground: NSColor = NSColor.controlAccentColor.withAlphaComponent(0.15)
    public var good: NSColor = .systemGreen
    public var caution: NSColor = .systemOrange
    public var danger: NSColor = .systemRed
    /// A turn the user stopped: yellow, darkened in the light appearance so it reads on white.
    public var interrupted: NSColor = UnderlingTokens.appearance(dark: (1.000, 0.839, 0.039), light: (0.620, 0.470, 0.000))
    /// A command and its output, as an old terminal shows them: phosphor green on black, in either appearance.
    public var terminalText: NSColor = NSColor(srgbRed: 0.200, green: 0.950, blue: 0.350, alpha: 1)
    public var terminalBackground: NSColor = .black
    /// The user's icon, Tug's orange, and the reply's, its lavender: Tug's `tone-icon` accent and active, dark and
    /// light.
    public var youIcon: NSColor = UnderlingTokens.appearance(dark: (1.000, 0.607, 0.312), light: (1.000, 0.475, 0.000))
    public var replyIcon: NSColor = UnderlingTokens.appearance(dark: (0.652, 0.638, 0.968), light: (0.318, 0.342, 0.639))
    /// An accordion header's ground, under its words and over the body a floating header scrolls above, the band
    /// laid on it that sets a header apart from the bodies, and the wash a header wears under the pointer and
    /// while pressed.
    public var accordionSurface: NSColor = .windowBackgroundColor
    public var accordionBand: NSColor = NSColor.labelColor.withAlphaComponent(0.07)
    public var accordionHover: NSColor = NSColor.labelColor.withAlphaComponent(0.05)
    public var accordionPressed: NSColor = NSColor.labelColor.withAlphaComponent(0.10)

    public init() {}

    /// Underling's own look.
    public static let standard = UnderlingTokens()

    /// These tokens with the body at another size, and what is measured from it with it: a row's name, time and icon,
    /// and the line a turn ends on, its gaps and its icons.
    public func withBody(_ size: CGFloat) -> UnderlingTokens {
        var tokens = self
        tokens.bodySize = size
        tokens.nameSize = size * 0.95
        tokens.rowIconSize = size * 1.2
        tokens.stampSize = size - 1
        tokens.copyIconSize = size - 1
        tokens.endLineSize = size - 2
        tokens.endLineGap = (size * 0.75).rounded()
        return tokens
    }

    // MARK: Faces

    public var body: NSFont {
        let face = NSFont.systemFont(ofSize: bodySize)
        guard italicBody else { return face }
        return NSFont(descriptor: face.fontDescriptor.withSymbolicTraits(.italic), size: bodySize) ?? face
    }
    public var bodyMono: NSFont { .monospacedSystemFont(ofSize: bodySize * 0.93, weight: .regular) }
    /// What is typed in the prompt entry.
    public var entry: NSFont {
        entryMono ? .monospacedSystemFont(ofSize: entrySize, weight: .regular) : .systemFont(ofSize: entrySize)
    }
    public var name: NSFont { .systemFont(ofSize: nameSize, weight: .semibold) }
    public var stamp: NSFont { .systemFont(ofSize: stampSize) }
    /// An accordion header's title.
    public var accordionTitle: NSFont { .systemFont(ofSize: accordionTitleSize, weight: .semibold) }
    /// An accordion header's detail, the word at its trailing edge.
    public var accordionDetail: NSFont { .systemFont(ofSize: accordionTitleSize - 1) }
    public var cellLabel: NSFont { .monospacedSystemFont(ofSize: cellLabelSize, weight: .medium) }
    public var cellValue: NSFont { .monospacedDigitSystemFont(ofSize: cellValueSize, weight: .bold) }
    /// The width of one zero in the face a cell's width is counted in.
    public var cellZero: CGFloat {
        let face = NSFont.monospacedDigitSystemFont(ofSize: cellZeroSize, weight: .regular)
        return ("0" as NSString).size(withAttributes: [.font: face]).width
    }
    /// A color for each appearance, in sRGB.
    public static func appearance(dark: (CGFloat, CGFloat, CGFloat), light: (CGFloat, CGFloat, CGFloat)) -> NSColor {
        NSColor(name: nil) { appearance in
            let c = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: c.0, green: c.1, blue: c.2, alpha: 1)
        }
    }

    /// Heading `level`, 1 to 3, bold; a deeper level is drawn as h3.
    public func heading(_ level: Int) -> NSFont {
        let index = min(max(level, 1), headingScales.count) - 1
        return .systemFont(ofSize: bodySize * headingScales[index], weight: .bold)
    }
}
