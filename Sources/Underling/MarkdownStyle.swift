// A block's words as AppKit draws them: the faces, colors and paragraph styles of Underling's tokens put on the lines the
// parser found, with emphasis, strong, inline code, strikethrough and links inside them.
import AppKit

public enum UnderlingMarkdownStyle {
    /// A paragraph, heading, list or quote, as one attributed string of its lines.
    public static func attributed(_ block: MarkdownBlock, tokens: UnderlingTokens = .standard) -> NSAttributedString {
        let out = NSMutableAttributedString()
        let lines = UnderlingMarkdown.lines(block)
        for (index, line) in lines.enumerated() {
            if index > 0 { out.append(NSAttributedString(string: "\n")) }
            let base: NSFont = line.heading.map(tokens.heading) ?? (line.code ? tokens.bodyMono : tokens.body)
            let color: NSColor = line.quoted ? tokens.muted : tokens.text
            let style = paragraph(for: base, tokens: tokens)
            let indent = CGFloat(line.depth) * tokens.listIndent
            style.headIndent = indent
            style.firstLineHeadIndent = indent
            if line.depth > 0 {
                style.firstLineHeadIndent = indent - tokens.listIndent
                style.tabStops = [NSTextTab(textAlignment: .left, location: indent)]
            }
            // Items of one list sit close; separate paragraphs take the paragraph gap.
            let nextIsItem = index + 1 < lines.count && lines[index + 1].marker != nil
            style.paragraphSpacing = nextIsItem ? tokens.paragraphGap / 2 : tokens.paragraphGap
            let start = out.length
            if let marker = line.marker {
                out.append(NSAttributedString(string: marker + "\t", attributes: [.font: base, .foregroundColor: tokens.muted]))
            } else if line.depth > 0 {
                out.append(NSAttributedString(string: "\t", attributes: [.font: base]))
            }
            out.append(inline(line.content, font: base, color: color, tokens: tokens))
            out.addAttribute(.paragraphStyle, value: style, range: NSRange(location: start, length: out.length - start))
        }
        return out
    }

    /// Words with their inline marks, on a base face and color.
    public static func inline(_ content: AttributedString, font: NSFont, color: NSColor,
                              tokens: UnderlingTokens = .standard) -> NSAttributedString {
        let out = NSMutableAttributedString()
        for run in content.runs {
            let text = String(content[run.range].characters).replacingOccurrences(of: "\u{2028}", with: "\n")
            var face = font
            var attributes: [NSAttributedString.Key: Any] = [.foregroundColor: color]
            let marks = run.inlinePresentationIntent ?? []
            if marks.contains(.code) {
                face = .monospacedSystemFont(ofSize: font.pointSize * 0.93, weight: .regular)
                attributes[.foregroundColor] = tokens.code
                attributes[.backgroundColor] = tokens.codeBackground
            }
            var traits: NSFontDescriptor.SymbolicTraits = []
            if marks.contains(.stronglyEmphasized) { traits.insert(.bold) }
            if marks.contains(.emphasized) { traits.insert(.italic) }
            if !traits.isEmpty {
                let descriptor = face.fontDescriptor.withSymbolicTraits(face.fontDescriptor.symbolicTraits.union(traits))
                face = NSFont(descriptor: descriptor, size: face.pointSize) ?? face
            }
            if marks.contains(.strikethrough) { attributes[.strikethroughStyle] = NSUnderlineStyle.single.rawValue }
            if let link = run.link {
                attributes[.link] = link
                attributes[.foregroundColor] = tokens.link
                // A file linked in a prompt is a chip: the file's icon, then its name, in the atom tone on the atom
                // ground, or the caution tone where the file is gone.
                if let file = UnderlingLinks.url(fromLink: link) {
                    let there = FileManager.default.fileExists(atPath: file.path)
                    attributes[.foregroundColor] = there ? tokens.atom : tokens.caution
                    attributes[.backgroundColor] = tokens.atomBackground
                    attributes[.font] = face
                    out.append(icon(for: file, font: face, attributes: attributes))
                } else if let mention = UnderlingMentions.written(fromLink: link) {
                    // A mention in a sent prompt is a chip as a file's is, with no icon.
                    attributes[.foregroundColor] = mention.gone ? tokens.caution : tokens.atom
                    attributes[.backgroundColor] = tokens.atomBackground
                }
            }
            attributes[.font] = face
            out.append(NSAttributedString(string: text, attributes: attributes))
        }
        return out
    }

    /// A file's icon as an attachment the height of the face's line, sitting on its descender, then a thin space,
    /// both carrying the chip's attributes so a click on either opens the file.
    static func icon(for file: URL, font: NSFont, attributes: [NSAttributedString.Key: Any]) -> NSAttributedString {
        let image = NSWorkspace.shared.icon(forFile: file.path)
        let side = (font.ascender - font.descender).rounded()
        let attachment = NSTextAttachment()
        attachment.image = image
        attachment.bounds = CGRect(x: 0, y: font.descender, width: side, height: side)
        let out = NSMutableAttributedString(attachment: attachment)
        out.append(NSAttributedString(string: "\u{2009}"))
        out.addAttributes(attributes, range: NSRange(location: 0, length: out.length))
        return out
    }

    /// A code fence's text, in the mono face.
    public static func code(_ text: String, tokens: UnderlingTokens = .standard) -> NSAttributedString {
        let font = tokens.bodyMono
        let style = paragraph(for: font, tokens: tokens, lineHeight: 1.4)
        return NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: tokens.text,
                                                             .paragraphStyle: style])
    }

    /// A paragraph style whose lines stand `lineHeight` times the face's size apart.
    static func paragraph(for font: NSFont, tokens: UnderlingTokens, lineHeight: CGFloat? = nil) -> NSMutableParagraphStyle {
        let style = NSMutableParagraphStyle()
        let natural = font.ascender - font.descender + font.leading
        style.lineSpacing = max(0, font.pointSize * (lineHeight ?? tokens.lineHeight) - natural)
        return style
    }
}
