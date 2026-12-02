import AppKit

/// A mention a host drags into the prompt: its text, as the prompt writes it, on a pasteboard of a type of its own,
/// so a drop into the entry puts it in whole and nothing else takes it for text.
public enum UnderlingMentions {
    /// The type a mention goes on a pasteboard as; only an entry reads it.
    public static let pasteboardType = NSPasteboard.PasteboardType("com.kocienda.underling.mention")
    /// The URL scheme a mention chip takes in the transcript's markdown, and the one a gone mention takes.
    public static let scheme = "underling-mention"
    public static let goneScheme = "underling-mention-gone"

    /// A provider's chip in a text: where it stands, what it shows (its trigger and title, or the text written),
    /// whether its provider draws it gone, the tooltip it gives, and whether what it shows differs from what is written.
    public struct Chip: Equatable {
        public var range: NSRange
        public var title: String
        public var gone: Bool
        public var tip: String?
        public var titled: Bool

        public init(range: NSRange, title: String, gone: Bool = false, tip: String? = nil, titled: Bool = false) {
            self.range = range
            self.title = title
            self.gone = gone
            self.tip = tip
            self.titled = titled
        }
    }

    /// Every provider's chips in a text, in each provider's order, none meeting a linked file: the rule the entry
    /// draws its chips by, so the transcript draws a sent prompt's exactly as its entry did.
    public static func chips(in text: String, providers: [UnderlingCompletionProvider]) -> [Chip] {
        let string = text as NSString
        let links = UnderlingLinks.ranges(in: text)
        var out: [Chip] = []
        for provider in providers {
            let ranges = provider.chipRanges(in: text)
                ?? UnderlingCompletion.chips(in: text, trigger: provider.trigger, knows: provider.knows, names: provider.isNameCharacter)
            for range in ranges where !links.contains(where: { NSIntersectionRange($0.range, range).length > 0 }) {
                let name = string.substring(with: NSRange(location: range.location + 1, length: range.length - 1))
                let title = provider.title(of: name).flatMap { $0 == name ? nil : $0 }
                out.append(Chip(range: range, title: title.map { String(provider.trigger) + $0 } ?? string.substring(with: range),
                                gone: provider.caution(of: name), tip: provider.tip(of: name), titled: title != nil))
            }
        }
        return out
    }

    /// The text as the transcript draws it: each linked file a link of the link scheme, and each chip that meets no
    /// link a link of the mention scheme, or the gone scheme, its title the words, in one pass in order.
    public static func markdown(_ text: String, chips: [Chip]) -> String {
        let string = text as NSString
        let links = UnderlingLinks.ranges(in: text)
        var spans: [(range: NSRange, markdown: String)] = links.map { ($0.range, UnderlingLinks.markdown(for: $0.url)) }
        for chip in chips where !spans.contains(where: { NSIntersectionRange($0.range, chip.range).length > 0 }) {
            guard NSMaxRange(chip.range) <= string.length else { continue }
            let written = string.substring(with: chip.range)
            let body = written.addingPercentEncoding(withAllowedCharacters: UnderlingLinks.allowed) ?? written
            spans.append((chip.range, "[\(UnderlingLinks.escaped(chip.title))](\(chip.gone ? goneScheme : scheme):\(body))"))
        }
        spans.sort { $0.range.location < $1.range.location }
        var out = ""
        var at = 0
        for span in spans {
            out += string.substring(with: NSRange(location: at, length: span.range.location - at))
            out += span.markdown
            at = NSMaxRange(span.range)
        }
        return out + string.substring(from: at)
    }

    /// The mention a link of the mention scheme or the gone scheme writes, and whether it is gone; nil for any other.
    public static func written(fromLink link: URL) -> (written: String, gone: Bool)? {
        for (prefix, gone) in [(scheme, false), (goneScheme, true)] {
            let head = prefix + ":"
            guard link.absoluteString.hasPrefix(head) else { continue }
            guard let written = String(link.absoluteString.dropFirst(head.count)).removingPercentEncoding, !written.isEmpty else { return nil }
            return (written, gone)
        }
        return nil
    }

    /// A pasteboard item holding the mention under the mention type alone.
    public static func item(for mention: String) -> NSPasteboardItem {
        let item = NSPasteboardItem()
        item.setString(mention, forType: pasteboardType)
        return item
    }

    /// The mention put in at a place, spaced as a link is, with the caret after it.
    public static func insertion(of mention: String, at location: Int, in text: String) -> UnderlingEntryEditing.Edit {
        spaced(mention, at: location, in: text)
    }

    /// Text put in at a place as a token: a space before where the character before is not one a token may follow,
    /// and a space after unless one follows; the caret after it.
    public static func spaced(_ insert: String, at location: Int, in text: String) -> UnderlingEntryEditing.Edit {
        let string = text as NSString
        var insert = insert
        if !UnderlingCompletion.opens(string, before: location) { insert = " " + insert }
        let next = location < string.length ? string.character(at: location) : nil
        let followed = next.map { Unicode.Scalar($0).map(CharacterSet.whitespacesAndNewlines.contains) ?? false } ?? false
        if !followed { insert += " " }
        return .init(range: NSRange(location: location, length: 0), replacement: insert,
                     caret: location + (insert as NSString).length)
    }
}
