import Foundation

/// The little of HTML the parsers need: start tags with their attributes, entities, and JavaScript string escapes.
public enum HTML {
    /// Every start tag named `name` (any case) in `html`, each as its attributes, names lowercased and values decoded.
    public static func tags(_ name: String, in html: String) -> [[String: String]] {
        let bytes = Array(html.utf8)
        let target = Array(name.lowercased().utf8)
        var out: [[String: String]] = []
        var i = 0
        let n = bytes.count
        while i < n {
            guard bytes[i] == UInt8(ascii: "<") else { i += 1; continue }
            // Skip comments whole, so a tag inside one is not read.
            if i + 3 < n, bytes[i + 1] == UInt8(ascii: "!"), bytes[i + 2] == UInt8(ascii: "-"), bytes[i + 3] == UInt8(ascii: "-") {
                if let end = find(Array("-->".utf8), in: bytes, from: i + 4) { i = end + 3 } else { break }
                continue
            }
            var j = i + 1
            var k = 0
            while k < target.count, j < n, lower(bytes[j]) == target[k] { j += 1; k += 1 }
            guard k == target.count, j < n, isSpace(bytes[j]) || bytes[j] == UInt8(ascii: ">") || bytes[j] == UInt8(ascii: "/") else {
                i += 1
                continue
            }
            let (attributes, end) = readAttributes(bytes, from: j)
            out.append(attributes)
            i = end
        }
        return out
    }

    private static func readAttributes(_ b: [UInt8], from start: Int) -> ([String: String], Int) {
        var attrs: [String: String] = [:]
        var i = start
        let n = b.count
        while i < n {
            while i < n, isSpace(b[i]) || b[i] == UInt8(ascii: "/") { i += 1 }
            guard i < n else { break }
            if b[i] == UInt8(ascii: ">") { return (attrs, i + 1) }
            let nameStart = i
            while i < n, !isSpace(b[i]), b[i] != UInt8(ascii: "="), b[i] != UInt8(ascii: ">"), b[i] != UInt8(ascii: "/") { i += 1 }
            let name = String(decoding: b[nameStart..<i], as: UTF8.self).lowercased()
            while i < n, isSpace(b[i]) { i += 1 }
            var value = ""
            if i < n, b[i] == UInt8(ascii: "=") {
                i += 1
                while i < n, isSpace(b[i]) { i += 1 }
                if i < n, b[i] == UInt8(ascii: "\"") || b[i] == UInt8(ascii: "'") {
                    let quote = b[i]
                    i += 1
                    let valueStart = i
                    while i < n, b[i] != quote { i += 1 }
                    value = String(decoding: b[valueStart..<min(i, n)], as: UTF8.self)
                    i += 1
                } else {
                    let valueStart = i
                    while i < n, !isSpace(b[i]), b[i] != UInt8(ascii: ">") { i += 1 }
                    value = String(decoding: b[valueStart..<i], as: UTF8.self)
                }
            }
            if !name.isEmpty, attrs[name] == nil { attrs[name] = decodeEntities(value) }
        }
        return (attrs, n)
    }

    private static func find(_ needle: [UInt8], in hay: [UInt8], from: Int) -> Int? {
        guard needle.count <= hay.count else { return nil }
        var i = from
        while i + needle.count <= hay.count {
            if hay[i] == needle[0], Array(hay[i..<(i + needle.count)]) == needle { return i }
            i += 1
        }
        return nil
    }

    private static func isSpace(_ c: UInt8) -> Bool { c == 0x20 || c == 0x09 || c == 0x0A || c == 0x0D || c == 0x0C }
    private static func lower(_ c: UInt8) -> UInt8 { (c >= 0x41 && c <= 0x5A) ? c + 32 : c }

    /// `s` with its character references decoded: the named ones a results page uses and every numeric one.
    public static func decodeEntities(_ s: String) -> String {
        guard s.contains("&") else { return s }
        let named: [String: String] = ["amp": "&", "quot": "\"", "apos": "'", "lt": "<", "gt": ">", "nbsp": "\u{00A0}"]
        var out = ""
        out.reserveCapacity(s.count)
        var rest = s[...]
        while let amp = rest.firstIndex(of: "&") {
            out += rest[..<amp]
            let after = rest[rest.index(after: amp)...]
            if let semi = after.prefix(12).firstIndex(of: ";") {
                let body = after[..<semi]
                var replacement: String?
                if body.hasPrefix("#x") || body.hasPrefix("#X") {
                    if let v = UInt32(body.dropFirst(2), radix: 16), let u = Unicode.Scalar(v) { replacement = String(Character(u)) }
                } else if body.hasPrefix("#") {
                    if let v = UInt32(body.dropFirst(1)), let u = Unicode.Scalar(v) { replacement = String(Character(u)) }
                } else {
                    replacement = named[String(body)]
                }
                if let r = replacement {
                    out += r
                    rest = after[after.index(after: semi)...]
                    continue
                }
            }
            out += "&"
            rest = after
        }
        out += rest
        return out
    }

    /// `s` with a JavaScript or JSON string's escapes undone: `\/`, `\"`, `\\` and `\uXXXX`.
    public static func unescapeJS(_ s: String) -> String {
        guard s.contains("\\") else { return s }
        var out = ""
        var it = Array(s.unicodeScalars)[...]
        while let c = it.first {
            it = it.dropFirst()
            guard c == "\\", let next = it.first else { out.unicodeScalars.append(c); continue }
            it = it.dropFirst()
            switch next {
            case "u":
                let hex = String(String.UnicodeScalarView(it.prefix(4)))
                if hex.count == 4, let v = UInt32(hex, radix: 16), let u = Unicode.Scalar(v) {
                    out.unicodeScalars.append(u)
                    it = it.dropFirst(4)
                } else {
                    out += "\\u"
                }
            case "n": out += "\n"
            case "t": out += "\t"
            default: out.unicodeScalars.append(next)
            }
        }
        return out
    }

    /// The URLs of a `srcset`, each with its width (`w`) or density (`x`) descriptor as a number, 0 where it has none.
    public static func srcset(_ value: String) -> [(url: String, size: Double)] {
        var out: [(String, Double)] = []
        let chars = Array(value)
        var i = 0
        while i < chars.count {
            while i < chars.count, chars[i].isWhitespace || chars[i] == "," { i += 1 }
            guard i < chars.count else { break }
            let start = i
            while i < chars.count, !chars[i].isWhitespace { i += 1 }
            var url = String(chars[start..<i])
            var descriptor = ""
            if url.hasSuffix(",") {
                url.removeLast()
            } else {
                while i < chars.count, chars[i].isWhitespace { i += 1 }
                let d = i
                while i < chars.count, chars[i] != "," { i += 1 }
                descriptor = String(chars[d..<i]).trimmingCharacters(in: .whitespaces)
            }
            var size = 0.0
            if let last = descriptor.last, last == "w" || last == "x", let v = Double(descriptor.dropLast()) {
                size = last == "w" ? v : v * 1000
            }
            if !url.isEmpty { out.append((url, size)) }
        }
        return out
    }

    /// Every match of `pattern` in `text`, each as its capture groups (index 0 the whole match), with its offset.
    static func matches(_ pattern: String, in text: String) -> [(groups: [String?], location: Int)] {
        guard let re = try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators]) else { return [] }
        let ns = text as NSString
        return re.matches(in: text, range: NSRange(location: 0, length: ns.length)).map { m in
            let groups = (0..<m.numberOfRanges).map { g -> String? in
                let r = m.range(at: g)
                return r.location == NSNotFound ? nil : ns.substring(with: r)
            }
            return (groups, m.range.location)
        }
    }
}
