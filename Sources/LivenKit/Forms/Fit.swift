import AppKit

/// Text fitted to a place in a diagram or a chart, measured with the very line the `text` shape draws (`wordWidth`),
/// in the face it is drawn in: a name cut with `…` where it is too long for its place, and secondary text wrapped by
/// words to at most two lines, the second cut with `…` where words remain.
enum Fit {
    /// The code face a `mono` name is set in, a face built in, which the pen writes as the text's `font`.
    static let mono = "IBMPlexMono-Bold"

    /// The face a part's text is set in at `size`: the style's, as a `text` with no `font` is set, or for `mono` the
    /// code face, the style's where the built-in faces are not found.
    static func font(_ env: Env, size: Double, mono: Bool) -> NSFont {
        if mono, let face = env.fontCatalog.face(named: Fit.mono) { return face.font(size) }
        return env.type(size)
    }

    /// The width of `text` set in `font`, as drawn.
    static func width(_ text: String, font: NSFont) -> Double { wordWidth(text, font: font) }

    /// The height of a line set in `font`, its ascent to its descent.
    static func lineHeight(font: NSFont) -> Double { Double(font.ascender - font.descender) }

    /// `text` whole where it fits `within`, else the longest start of it, its trailing spaces trimmed, that fits with
    /// `…` after it, else `…` alone.
    static func cut(_ text: String, font: NSFont, within: Double) -> (text: String, cut: Bool) {
        if width(text, font: font) <= within { return (text, false) }
        let chars = Array(text)
        func fitted(_ n: Int) -> String {
            var start = String(chars.prefix(n))
            while start.last?.isWhitespace == true { start.removeLast() }
            return start + "…"
        }
        // The widths of a start grow with its length, so the longest that fits is found by halving.
        var low = 0, high = chars.count - 1
        while low < high {
            let mid = (low + high + 1) / 2
            if width(fitted(mid), font: font) <= within { low = mid } else { high = mid - 1 }
        }
        return (fitted(low), true)
    }

    /// `text`'s words laid into lines no wider than `within`, each line filled before the next is begun, a word wider
    /// than a line cut on its own, and at most `lines` lines: where words remain, the last line runs on with them and
    /// is cut with `…`. Empty text gives no lines.
    static func wrap(_ text: String, font: NSFont, within: Double, lines: Int = 2) -> (lines: [String], cut: Bool) {
        let words = text.split(whereSeparator: \.isWhitespace).map(String.init)
        guard !words.isEmpty, lines > 0 else { return ([], false) }
        var out: [String] = [], current = "", cut = false
        // Whether `current` is a word already cut on its own, which ends the line it is on.
        var currentCut = false
        var i = 0
        while i < words.count {
            let word = words[i]
            let tried = current.isEmpty ? word : current + " " + word
            if width(tried, font: font) <= within {
                current = tried
                i += 1
                continue
            }
            if current.isEmpty {
                // A word wider than a line is cut on its own and takes the line.
                let (shown, wasCut) = Fit.cut(word, font: font, within: within)
                current = shown
                cut = cut || wasCut
                currentCut = wasCut
                i += 1
            }
            if out.count == lines - 1 { break }
            out.append(current)
            current = ""
            currentCut = false
        }
        if i < words.count {
            // Words remain past the last line: it runs on with them and is cut, unless it is a word cut already.
            if currentCut { out.append(current) } else {
                let rest = ([current].filter { !$0.isEmpty } + words[i...]).joined(separator: " ")
                out.append(Fit.cut(rest, font: font, within: within).text)
            }
            return (out, true)
        }
        if !current.isEmpty { out.append(current) }
        return (out, cut)
    }

    /// Text measured in units of `s`, a form's one measure: every width and height read at one reference size and
    /// divided by it, so a decision made in units holds at any `s`.
    struct Units {
        let env: Env
        static let reference = 100.0
        /// A width measured in units and multiplied back is a hair short of the width it was measured from, so a
        /// place exactly as wide as its text is given this much more, lest the widest name be cut by rounding.
        static let slack = 1e-6

        func font(_ mult: Double, mono: Bool) -> NSFont { Fit.font(env, size: mult * Self.reference, mono: mono) }
        func width(_ text: String, _ mult: Double, mono: Bool = false) -> Double {
            Fit.width(text, font: font(mult, mono: mono)) / Self.reference
        }
        func lineHeight(_ mult: Double, mono: Bool = false) -> Double { Fit.lineHeight(font: font(mult, mono: mono)) / Self.reference }
        func ascender(_ mult: Double, mono: Bool) -> Double { Double(font(mult, mono: mono).ascender) / Self.reference }
        func xHeight(_ mult: Double, mono: Bool) -> Double { Double(font(mult, mono: mono).xHeight) / Self.reference }
        func cut(_ text: String, _ mult: Double, mono: Bool = false, within: Double) -> (text: String, cut: Bool) {
            Fit.cut(text, font: font(mult, mono: mono), within: (within + Self.slack) * Self.reference)
        }
        func wrap(_ text: String, _ mult: Double, within: Double) -> [String] {
            Fit.wrap(text, font: font(mult, mono: false), within: (within + Self.slack) * Self.reference).lines
        }
        /// The top of a line of text set at `mult` turned into the `at` the pen takes, the middle of its x-height.
        func middle(top: Double, _ mult: Double, mono: Bool = false) -> Double {
            top + ascender(mult, mono: mono) - xHeight(mult, mono: mono) / 2 - 0.02 * mult
        }
    }
}
