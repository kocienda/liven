import Foundation

/// The figures of a markdown text, as a Tug transcript exported as markdown holds them: each fenced `tugdiagram`
/// block of JSON, and for a `states` or `layers` figure the `[[diagram]]` table Liven draws it from, written by rote.
///
/// Liven owns its reading of the format. The field names it accepts are its own diagram fields, the lists beside
/// `StatesForm.entryKeys` and `Layers.layerKeys`, which were made Tug's names on purpose; `dropped` are the names it
/// knows and leaves out. Any other name is carried into the table, where Liven's own reader notes it and leaves it
/// out, so a field the format gains is said rather than lost. Nothing here reads, links or runs anything of Tug's:
/// the text alone is read, on Foundation alone.
public enum TugDiagrams {
    /// The fence's language that marks a figure.
    public static let language = "tugdiagram"
    /// The names a figure may carry that Liven leaves out: the format's own mark, its motion, and the keyed table's
    /// three fields, which a Liven diagram does not draw. A part's `what` is kept beside the figure, as `Explained`.
    public static let dropped = ["tugdiagram", "motion", "key", "what", "where"]
    /// The fields of a figure's entry that Liven reads by the same name, by form: its title and its form's own.
    static let entryFields = ["states": ["title"] + StatesForm.entryKeys, "layers": ["title"] + Diagrams.fields["layers", default: []]]

    /// The frame a figure is placed in when nothing says which, the default frame, and the margin its box stands in
    /// from the frame's edges on every side, so a figure placed alone fills the frame less its margin.
    public static let frame = [1080.0, 1920.0]
    public static let margin = 60.0

    /// The place and box a figure is given in a frame of `frame`: its center, and the frame less the margin.
    public static func box(in frame: [Double]) -> (at: [Double], size: [Double]) {
        ([frame[0] / 2, frame[1] / 2], [max(frame[0] - 2 * margin, 1), max(frame[1] - 2 * margin, 1)])
    }

    /// What `liven import` prints for a markdown text read in the default frame: each figure's table, a blank line
    /// between them, and after them a comment for each fence that wrote nothing, so the whole is TOML to paste.
    public static func importText(_ reading: Reading) -> String {
        var parts = reading.figures.map(\.toml)
        if !reading.lines.isEmpty { parts.append(reading.lines.map { "# " + $0 }.joined(separator: "\n") + "\n") }
        return parts.joined(separator: "\n")
    }

    /// A part's `what`, the one sentence the figure's keyed table said about it: the name of the part a thing stands
    /// `on` while it is said, and the part's name as drawn.
    public struct Explained: Equatable {
        public let on: String
        public let name: String
        public let what: String
    }

    /// A figure Liven draws, as the `[[diagram]]` table that draws it.
    public struct Figure {
        public let id: String
        public let form: String
        public let title: String?
        /// The table, `[[diagram]]` and the tables under it, as TOML text that ends in a newline.
        public let toml: String
        /// Each part's `what`, in the order the figure wrote its parts.
        public let explained: [Explained]
    }

    /// A figure in a form Liven does not draw yet: named, never approximated.
    public struct Undrawn: Equatable {
        public let form: String
        public let title: String?
    }

    /// A fence that holds no figure: its first line in the text and why.
    public struct Unreadable: Equatable {
        public let line: Int
        public let reason: String
    }

    /// Every fence of a text, in order of kind.
    public struct Reading {
        public var figures: [Figure] = []
        public var undrawn: [Undrawn] = []
        public var unreadable: [Unreadable] = []

        /// A line for each fence that wrote nothing, as `liven import` and the app's bar say them.
        public var lines: [String] {
            undrawn.map { "a \($0.form) figure\($0.title.map { " (\"\($0)\")" } ?? "") is not drawn: Liven draws \(Diagrams.drawn.joined(separator: " and "))" }
                + unreadable.map { "the figure at line \($0.line) is not read: \($0.reason)" }
        }
    }

    // MARK: Fences

    /// Whether a markdown text holds a closed `tugdiagram` fence, the one test that makes a markdown file a
    /// reference rather than a script.
    public static func holdsFigure(_ markdown: String) -> Bool {
        !fences(markdown).isEmpty
    }

    /// The body of each closed `tugdiagram` fence, with the line its opening fence is on, counting from 1.
    static func fences(_ markdown: String) -> [(line: Int, body: String)] {
        scan(markdown).compactMap { piece in
            if case let .fence(line, language, body) = piece, language == self.language { return (line, body) }
            return nil
        }
    }

    /// A piece of a markdown text: a line outside every fence, or a closed fence with the line it opens on, the
    /// first word of its info string and its body.
    enum Piece {
        case line(String)
        case fence(line: Int, language: String, body: String)
    }

    /// A markdown text in pieces, in order. A fence opens on three or more backticks or tildes, indented at most three
    /// spaces, whose info string's first word is its language, and closes on a line of the same character at least as
    /// long; a fence left open is code to the text's end, and none of its lines is a piece.
    static func scan(_ markdown: String) -> [Piece] {
        var out: [Piece] = []
        var open: (marker: Character, length: Int, line: Int, language: String)?
        var body: [Substring] = []
        let lines = markdown.split(separator: "\n", omittingEmptySubsequences: false)
        for (n, raw) in lines.enumerated() {
            let line = raw.hasSuffix("\r") ? raw.dropLast() : raw
            let indent = line.prefix { $0 == " " }.count
            let text = line.dropFirst(indent)
            if let o = open {
                let run = text.prefix { $0 == o.marker }.count
                if indent <= 3, run >= o.length, text.dropFirst(run).allSatisfy({ $0 == " " || $0 == "\t" }) {
                    out.append(.fence(line: o.line, language: o.language, body: body.joined(separator: "\n")))
                    open = nil
                    body = []
                } else {
                    body.append(line)
                }
                continue
            }
            guard indent <= 3, let first = text.first, first == "`" || first == "~" else { out.append(.line(String(line))); continue }
            let run = text.prefix { $0 == first }.count
            guard run >= 3 else { out.append(.line(String(line))); continue }
            let info = text.dropFirst(run)
            if first == "`", info.contains("`") { out.append(.line(String(line))); continue }
            let word = info.split(whereSeparator: { $0 == " " || $0 == "\t" }).first.map(String.init) ?? ""
            open = (first, run, n + 1, word)
        }
        return out
    }

    // MARK: Reading

    /// What one `tugdiagram` fence comes to: a figure Liven draws, one in a form it does not draw yet, or no figure.
    public enum Outcome {
        case figure(Figure)
        case undrawn(Undrawn)
        case unreadable(Unreadable)
    }

    /// A markdown text read as a document, in order: its headings, its paragraphs and each figure where it stands.
    /// A list item is a paragraph of its own, kept with its marker; any other fence is code and is left out.
    public enum Block {
        case heading(level: Int, text: String)
        case paragraph(String)
        case figure(Outcome)
    }

    /// Every figure of a markdown text: those Liven draws as `[[diagram]]` tables standing at `at` in a box of
    /// `size`, each `id` minted from its title and unique against `taken` and against the others; those in a form
    /// it does not draw; and the fences that hold no figure.
    public static func read(_ markdown: String, at: [Double], size: [Double], taken: Set<String> = []) -> Reading {
        var reading = Reading()
        for block in document(markdown, at: at, size: size, taken: taken) {
            guard case let .figure(outcome) = block else { continue }
            switch outcome {
            case let .figure(f): reading.figures.append(f)
            case let .undrawn(u): reading.undrawn.append(u)
            case let .unreadable(u): reading.unreadable.append(u)
            }
        }
        return reading
    }

    /// A markdown text as a document: its headings and paragraphs in order, each `tugdiagram` fence read where it
    /// stands, its figure's `id` unique against `taken` and against the figures before it.
    public static func document(_ markdown: String, at: [Double], size: [Double], taken: Set<String> = []) -> [Block] {
        var blocks: [Block] = []
        var names = taken
        var paragraph: [String] = []
        func close() {
            if !paragraph.isEmpty { blocks.append(.paragraph(paragraph.joined(separator: " "))) }
            paragraph = []
        }
        for piece in scan(markdown) {
            switch piece {
            case let .fence(line, language, body):
                close()
                guard language == self.language else { continue }
                let outcome = self.outcome(body, line: line, at: at, size: size, taken: names)
                if case let .figure(f) = outcome { names.insert(f.id) }
                blocks.append(.figure(outcome))
            case let .line(raw):
                let text = raw.trimmingCharacters(in: .whitespaces)
                if text.isEmpty { close(); continue }
                let hashes = text.prefix { $0 == "#" }.count
                if (1...6).contains(hashes), text.dropFirst(hashes).first == " " {
                    close()
                    blocks.append(.heading(level: hashes, text: text.dropFirst(hashes).trimmingCharacters(in: .whitespaces)))
                    continue
                }
                if isListItem(text) { close() }
                paragraph.append(text)
            }
        }
        close()
        return blocks
    }

    /// Whether a line starts a list item: a `-`, `*` or `+`, or a number and a `.` or `)`, then a space.
    static func isListItem(_ text: String) -> Bool {
        if let first = text.first, "-*+".contains(first), text.dropFirst().first == " " { return true }
        let digits = text.prefix { $0.isASCII && $0.isNumber }
        guard !digits.isEmpty, digits.count <= 9 else { return false }
        let rest = text.dropFirst(digits.count)
        return (rest.first == "." || rest.first == ")") && rest.dropFirst().first == " "
    }

    /// What one fence's body comes to.
    static func outcome(_ body: String, line: Int, at: [Double], size: [Double], taken: Set<String>) -> Outcome {
        guard let data = body.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data),
              let spec = object as? [String: Any] else {
            return .unreadable(Unreadable(line: line, reason: "it is not a JSON object"))
        }
        guard let form = spec["form"] as? String else {
            return .unreadable(Unreadable(line: line, reason: "it names no `form`"))
        }
        let title = spec["title"] as? String
        guard Diagrams.forms.contains(form) else {
            return .unreadable(Unreadable(line: line, reason: "`\(form)` is no form of a figure, which is one of \(Diagrams.forms.joined(separator: ", "))"))
        }
        guard Diagrams.drawn.contains(form) else { return .undrawn(Undrawn(form: form, title: title)) }
        let id = mint(title, taken: taken)
        let (toml, explained) = convert(spec, form: form, id: id, at: at, size: size)
        return .figure(Figure(id: id, form: form, title: title, toml: toml, explained: explained))
    }

    /// An id from a title in kebab case, cut at a word to at most 40 letters, and made unique against `taken` by a
    /// number after it.
    static func mint(_ title: String?, taken: Set<String>) -> String {
        var words: [String] = []
        var word = ""
        for c in (title ?? "").lowercased() {
            if c.isASCII, c.isLetter || c.isNumber { word.append(c) } else if !word.isEmpty { words.append(word); word = "" }
        }
        if !word.isEmpty { words.append(word) }
        var base = ""
        for w in words {
            let next = base.isEmpty ? w : base + "-" + w
            if next.count > 40, !base.isEmpty { break }
            base = String(next.prefix(40))
        }
        if base.isEmpty { base = "diagram" }
        var id = base
        var n = 2
        while taken.contains(id) { id = "\(base)-\(n)"; n += 1 }
        return id
    }

    // MARK: Writing

    /// The `[[diagram]]` table of one `states` or `layers` figure and each of its parts' `what`.
    static func convert(_ spec: [String: Any], form: String, id: String, at: [Double], size: [Double]) -> (String, [Explained]) {
        var out = "[[diagram]]\n"
        out += "id = \(quoted(id))\n"
        out += "form = \(quoted(form))\n"
        out += "at = \(value(at))\n"
        out += "size = \(value(size))\n"
        // The entry's own fields, the form's tables last; a name Liven reads as something else is not Tug's meaning
        // and is left out, and any other is carried to be noted.
        let tables = form == "states" ? ["states", "transitions"] : ["layers"]
        let known = entryFields[form, default: []]
        let liven = Set(Diagrams.keys(form) + Diagrams.refused)
        let scalars = known.filter { !tables.contains($0) } + spec.keys.filter { !known.contains($0) && !liven.contains($0) && !dropped.contains($0) }.sorted()
        for key in scalars { if let v = spec[key], let text = valueText(v) { out += "\(bare(key)) = \(text)\n" } }

        var explained: [Explained] = []
        if form == "states" {
            var n = 0
            for state in spec["states"] as? [Any] ?? [] {
                guard let s = state as? [String: Any] else { continue }
                out += "\n[[diagram.states]]\n" + fields(s, known: StatesForm.stateKeys)
                // Liven leaves out a state with no id or no name, a blank one counting as none, and numbers the rest.
                func written(_ key: String) -> String? {
                    (s[key] as? String).flatMap { $0.trimmingCharacters(in: .whitespaces).isEmpty ? nil : $0 }
                }
                guard written("id") != nil, let name = written("name") else { continue }
                n += 1
                if let what = s["what"] as? String { explained.append(Explained(on: "\(id)/state-\(n)/box", name: name, what: what)) }
            }
            for transition in spec["transitions"] as? [Any] ?? [] {
                guard let t = transition as? [String: Any] else { continue }
                out += "\n[[diagram.transitions]]\n" + fields(t, known: StatesForm.transitionKeys)
            }
        } else {
            for (i, layer) in (spec["layers"] as? [Any] ?? []).compactMap({ $0 as? [String: Any] }).enumerated() {
                var l = layer
                let cells = (l.removeValue(forKey: "cells") as? [Any] ?? []).compactMap { $0 as? [String: Any] }
                out += "\n[[diagram.layers]]\n" + fields(l, known: Layers.layerKeys.filter { $0 != "cells" })
                out += "cells = [\n"
                for (k, cell) in cells.enumerated() {
                    out += "  " + inline(cell, known: Layers.cellKeys) + ",\n"
                    if let name = cell["name"] as? String, let what = cell["what"] as? String {
                        explained.append(Explained(on: "\(id)/layer-\(i + 1)/cell-\(k + 1)", name: name, what: what))
                    }
                }
                out += "]\n"
            }
        }
        return (out, explained)
    }

    /// The names of `t` in order: `known` first, then any other but `dropped`, sorted.
    static func ordered(_ t: [String: Any], known: [String]) -> [String] {
        known.filter { t[$0] != nil } + t.keys.filter { !known.contains($0) && !dropped.contains($0) }.sorted()
    }

    /// One `key = value` line a field of `t`, a crossing `below` written as an inline table.
    static func fields(_ t: [String: Any], known: [String]) -> String {
        ordered(t, known: known).compactMap { key in
            let v = t[key]!
            let text = key == "below" ? (v as? [String: Any]).map { inline($0, known: Layers.belowKeys) } ?? valueText(v) : valueText(v)
            return text.map { "\(bare(key)) = \($0)\n" }
        }.joined()
    }

    /// `t` as an inline table, its fields in order.
    static func inline(_ t: [String: Any], known: [String]) -> String {
        let parts = ordered(t, known: known).compactMap { key in valueText(t[key]!).map { "\(bare(key)) = \($0)" } }
        return parts.isEmpty ? "{}" : "{ " + parts.joined(separator: ", ") + " }"
    }

    /// A JSON value as TOML: nil for a null, which is the value left out.
    static func valueText(_ v: Any) -> String? {
        switch v {
        case is NSNull: return nil
        case let s as String: return quoted(s)
        case let n as NSNumber:
            if CFGetTypeID(n) == CFBooleanGetTypeID() { return n.boolValue ? "true" : "false" }
            return number(n.doubleValue)
        case let list as [Any]: return "[" + list.compactMap(valueText).joined(separator: ", ") + "]"
        case let t as [String: Any]: return inline(t, known: [])
        default: return nil
        }
    }

    static func value(_ numbers: [Double]) -> String { "[" + numbers.map(number).joined(separator: ", ") + "]" }

    static func number(_ d: Double) -> String {
        d == d.rounded() && abs(d) < 1e15 ? String(Int64(d)) : "\(d)"
    }

    /// A TOML basic string.
    static func quoted(_ text: String) -> String {
        var out = "\""
        for scalar in text.unicodeScalars {
            switch scalar {
            case "\"": out += "\\\""
            case "\\": out += "\\\\"
            case "\n": out += "\\n"
            case "\t": out += "\\t"
            case "\r": out += "\\r"
            default:
                if scalar.value < 0x20 || scalar.value == 0x7f { out += String(format: "\\u%04X", scalar.value) }
                else { out.unicodeScalars.append(scalar) }
            }
        }
        return out + "\""
    }

    /// A key, bare where TOML allows it and quoted where it does not.
    static func bare(_ key: String) -> String {
        !key.isEmpty && key.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_" || $0 == "-") }) ? key : quoted(key)
    }
}
