// A file linked in the prompt, held in the prompt's own text so that everything that carries the text as a string, a
// draft, a history, a queue and a kept transcript, carries the link with no record beside it. A link is written
// `@⟨<path>⟩`, its path percent-encoded so that no whitespace, no other completion's trigger and no markdown span
// can stand inside it, and the entry draws each one as one chip, the file's icon and its name. This is the one
// place that spells the encoding.
import AppKit

public enum UnderlingLinks {
    /// Opens a link's body: the trigger and U+27E8.
    public static let open = "@\u{27E8}"
    /// Closes it: U+27E9.
    public static let close = "\u{27E9}"

    /// What a link's body keeps as it is: the ASCII letters and digits and `-`, `.` and `/`, spelled out, so a path's
    /// spaces, `%`, the angle brackets and every character another provider or the markdown grammar reads are escaped.
    public static let allowed: CharacterSet = {
        var set = CharacterSet()
        set.insert(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-./")
        return set
    }()

    /// The URL scheme a link takes in markdown, which the transcript draws as a chip.
    public static let scheme = "underling-link"

    /// The entry's text on the pasteboard, its links encoded, which a paste in the entry prefers to the plain text.
    public static let pasteboardType = NSPasteboard.PasteboardType("com.kocienda.underling.entry-text")

    /// The encoded body of an absolute path.
    static func encoded(_ path: String) -> String {
        path.addingPercentEncoding(withAllowedCharacters: allowed) ?? path
    }

    /// A link's text for a file.
    public static func text(for url: URL) -> String {
        open + encoded(url.standardizedFileURL.path) + close
    }

    /// Every well-formed link standing where a token may start, in order: its range and its file. One with no closing
    /// bracket, an empty or undecodable body or a relative path is not a link, and stays text.
    public static func ranges(in text: String) -> [(range: NSRange, url: URL)] {
        let string = text as NSString
        var found: [(NSRange, URL)] = []
        var from = 0
        while from < string.length {
            let start = string.range(of: open, options: .literal, range: NSRange(location: from, length: string.length - from))
            guard start.location != NSNotFound else { break }
            let bodyFrom = NSMaxRange(start)
            let end = string.range(of: close, options: .literal, range: NSRange(location: bodyFrom, length: string.length - bodyFrom))
            guard end.location != NSNotFound else { break }
            let body = string.substring(with: NSRange(location: bodyFrom, length: end.location - bodyFrom))
            if UnderlingCompletion.opens(string, before: start.location), let url = url(ofBody: body) {
                found.append((NSRange(location: start.location, length: NSMaxRange(end) - start.location), url))
                from = NSMaxRange(end)
            } else {
                from = start.location + 1
            }
        }
        return found
    }

    /// The file a body names, where it is a well-formed absolute path with nothing but what the encoding keeps.
    static func url(ofBody body: String) -> URL? {
        guard !body.isEmpty, body.unicodeScalars.allSatisfy({ allowed.contains($0) || $0 == "%" }),
              let path = body.removingPercentEncoding, path.hasPrefix("/") else { return nil }
        return URL(fileURLWithPath: path)
    }

    /// Each link replaced by what `replace` makes of it.
    static func replacing(_ text: String, _ replace: (URL) -> String) -> String {
        let string = text as NSString
        var out = ""
        var at = 0
        for link in ranges(in: text) {
            out += string.substring(with: NSRange(location: at, length: link.range.location - at))
            out += replace(link.url)
            at = NSMaxRange(link.range)
        }
        out += string.substring(from: at)
        return out
    }

    /// Each link replaced by its path in backticks: what is sent, what Copy puts on the pasteboard as plain text and
    /// what a sent prompt's Copy copies.
    public static func plain(_ text: String) -> String {
        replacing(text) { "`" + $0.path + "`" }
    }

    /// Each link replaced by a markdown link of its own scheme, the file's name its words: what the transcript draws.
    public static func markdown(_ text: String) -> String {
        replacing(text) { url in
            var name = ""
            for character in url.lastPathComponent {
                if character == "[" || character == "]" || character == "\\" { name.append("\\") }
                name.append(character)
            }
            return "[\(name)](\(scheme):\(encoded(url.path)))"
        }
    }

    /// The file an `underling-link:` URL names.
    public static func url(fromLink link: URL) -> URL? {
        guard link.scheme == scheme else { return nil }
        let body = String(link.absoluteString.dropFirst(scheme.count + 1))
        return url(ofBody: body)
    }

    /// The links for these files put in at a place, one space between each, a space before where the character before
    /// is not one a token may follow and a space after unless one follows; the caret after them.
    public static func insertion(of urls: [URL], at location: Int, in text: String) -> UnderlingEntryEditing.Edit {
        let string = text as NSString
        var insert = urls.map { Self.text(for: $0) }.joined(separator: " ")
        if !UnderlingCompletion.opens(string, before: location) { insert = " " + insert }
        let next = location < string.length ? string.character(at: location) : nil
        let spaced = next.map { Unicode.Scalar($0).map(CharacterSet.whitespacesAndNewlines.contains) ?? false } ?? false
        if !spaced { insert += " " }
        return .init(range: NSRange(location: location, length: 0), replacement: insert,
                     caret: location + (insert as NSString).length)
    }
}
