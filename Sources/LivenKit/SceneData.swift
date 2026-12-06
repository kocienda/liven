// A scene's data: the lists it holds by name under `[data]`, written inline or named as a CSV or JSON file beside
// it, the `<scene>.data.json` beside it, and the files handed in from outside (`liven --data`), read once when the
// scene is read and kept in `Env.data`.
//
// A list is numbers, points (`[x, y]`), words, or rows (tables), one kind to a list, every row with the first row's
// fields, each field named as a `$name` can be. A row's fields keep the order they were written in: a CSV's header,
// a TOML row's keys as written, a JSON row's keys as written. What does not fit is refused at the load with the
// place it is and what would fit, which is what `liven check` prints.

import Foundation

/// One list of a scene's data.
public struct DataList: Equatable {
    /// What a list holds.
    public enum Kind: String {
        case numbers, points, words, rows
    }

    /// One item of a list, or one field of a row.
    public enum Item: Equatable {
        case number(Double)
        case point(Double, Double)
        case word(String)

        /// The item as the engine reads a value: a `Double`, a `[Double, Double]` or a `String`.
        public var tomlValue: Any {
            switch self {
            case .number(let x): return x
            case .point(let x, let y): return [x, y]
            case .word(let s): return s
            }
        }

        /// The item written out: a whole number without `.0`, a point as `[x, y]`, a word as it is.
        public var written: String {
            switch self {
            case .number(let x): return CastMembers.written(x)
            case .point(let x, let y): return "[\(CastMembers.written(x)), \(CastMembers.written(y))]"
            case .word(let s): return s
            }
        }

        /// The kind a list of such items is.
        var kind: Kind {
            switch self {
            case .number: return .numbers
            case .point: return .points
            case .word: return .words
            }
        }

        /// What it is, said in a refusal: `a number`, `a point`, `a word`.
        var said: String {
            switch self {
            case .number: return "a number"
            case .point: return "a point"
            case .word: return "a word"
            }
        }

        /// A value read from TOML or JSON as an item, or nil where it is none: a number, two numbers, or a string.
        static func read(_ any: Any) -> Item? {
            if let d = Table.double(any) { return d.isFinite ? .number(d) : nil }
            if let s = any as? String { return .word(s) }
            if let a = any as? [Any], a.count == 2, let x = Table.double(a[0]), let y = Table.double(a[1]), x.isFinite, y.isFinite { return .point(x, y) }
            return nil
        }
    }

    /// The most items a list holds.
    public static let most = 100_000

    /// What it holds; nil for an empty list of no kind, as `[]` is.
    public let kind: Kind?
    /// A plain list's items; empty for rows.
    public let items: [Item]
    /// The fields of every row, in the order they were written; empty for a plain list.
    public let fields: [String]
    /// The rows, each a field's name to its value; empty for a plain list.
    public let rows: [[String: Item]]
    /// Per row, a number cell's text as its file wrote it, where that is not how the number is written (`007`,
    /// `1.50`): a text draws the cell so, and a formula reads its value. Empty for a list with none.
    public let texts: [[String: String]]

    public init(items: [Item]) {
        self.kind = items.first?.kind
        self.items = items
        self.fields = []
        self.rows = []
        self.texts = []
    }

    public init(fields: [String], rows: [[String: Item]], texts: [[String: String]] = []) {
        self.kind = .rows
        self.items = []
        self.fields = fields
        self.rows = rows
        self.texts = texts.allSatisfy(\.isEmpty) ? [] : texts
    }

    /// How many items or rows.
    public var count: Int { kind == .rows ? rows.count : items.count }

    /// The list's whole text, exact: its kind, its fields in order, and each item or cell, a number as its bit
    /// pattern, a point as two and a word as its length and its text. Two lists have one mark only where a formula
    /// reads the same of both, so it keys what is kept of a list's reads; no hash stands in for it.
    var mark: String {
        func text(_ item: Item) -> String {
            switch item {
            case .number(let x): return "n\(x.bitPattern)"
            case .point(let x, let y): return "p\(x.bitPattern),\(y.bitPattern)"
            case .word(let s): return "w\(s.utf8.count):\(s)"
            }
        }
        var out = "\(kind?.rawValue ?? "none")|\(fields.count)"
        for f in fields { out += "|\(f.utf8.count):\(f)" }
        out += "|\(count)"
        for item in items { out += "|" + text(item) }
        for row in rows { for f in fields { out += "|" + text(row[f]!) } }
        return out
    }

    /// The list a cast member param's default is the sample of, which makes the param a list param: a non-empty list of
    /// rows, words or points. Nil for any other default, an array of numbers among them, which is a point or a size.
    public static func sample(_ value: Any?) -> DataList? {
        guard let a = value as? [Any], !a.isEmpty, let list = try? DataList(array: a, path: ""), let kind = list.kind, kind != .numbers else { return nil }
        return list
    }

    /// The list as the engine reads a value: `[Double]`, `[[Double]]`, `[String]` or `[[String: Any]]`.
    public var tomlValue: Any {
        switch kind {
        case .rows?: return rows.map { $0.mapValues(\.tomlValue) }
        case .numbers?: return items.compactMap { if case .number(let x) = $0 { return x } else { return nil } }
        case .points?: return items.compactMap { if case .point(let x, let y) = $0 { return [x, y] } else { return nil } }
        case .words?: return items.compactMap { if case .word(let s) = $0 { return s } else { return nil } }
        case nil: return [Any]()
        }
    }

    /// What a copy over the `k`th item knows: a row's fields, or `item` for a plain list, each as a TOML value.
    public func fields(at k: Int) -> [String: Any] {
        kind == .rows ? rows[k].mapValues(\.tomlValue) : ["item": items[k].tomlValue]
    }

    /// The name a copy over the `k`th item goes by: its row's first field written out, or the item's.
    public func label(at k: Int) -> String? {
        if kind == .rows { return fields.first.flatMap { text(at: k, $0) ?? rows[k][$0]?.written } }
        return items[k].written
    }

    /// The text row `k`'s field `f` was written as, where it is not how its number is written; nil otherwise.
    public func text(at k: Int, _ f: String) -> String? {
        texts.isEmpty ? nil : texts[k][f]
    }

    /// The list said in a line: `4 rows (name, score)`, `3 numbers`, `1 point`, `0 items`.
    public var described: String {
        let n = count
        func plural(_ word: String) -> String { "\(n) \(word)\(n == 1 ? "" : "s")" }
        switch kind {
        case .rows?: return plural("row") + " (\(fields.joined(separator: ", ")))"
        case .numbers?: return plural("number")
        case .points?: return plural("point")
        case .words?: return plural("word")
        case nil: return plural("item")
        }
    }

    /// Whether `name` is written as a data name or a field must be: letters, digits and `_`, not starting with a digit.
    static func isName(_ name: String) -> Bool {
        guard let first = name.unicodeScalars.first, first == "_" || (first.isASCII && CharacterSet.letters.contains(first)) else { return false }
        return name.unicodeScalars.allSatisfy { $0 == "_" || ($0.isASCII && CharacterSet.alphanumerics.contains($0)) }
    }

    static let notAName = "letters, digits and `_`, not starting with a digit"

    /// `n` written with its thousands grouped: `100,001`.
    static func grouped(_ n: Int) -> String {
        let s = String(n)
        var out = ""
        for (k, c) in s.reversed().enumerated() {
            if k > 0, k % 3 == 0 { out.append(",") }
            out.append(c)
        }
        return String(out.reversed())
    }

    /// The list an array read from TOML or JSON is. `path` is where it is written (`data.team`), `prefix` what a
    /// refusal starts with (a file's name), and `order` the first row's fields as written, where the reader kept it;
    /// with none, the first row's fields are sorted.
    init(array any: Any, path: String, prefix: String = "", order: [String]? = nil) throws {
        func refuse(_ why: String) -> LivenError { LivenError(prefix + why) }
        guard let a = any as? [Any] else { throw refuse("`\(path)` is a list: numbers, points [x, y], words or rows, written [ … ]") }
        guard a.count <= DataList.most else {
            let what = a.first is [String: Any] ? "rows" : "items"
            throw refuse("`\(path)`: \(DataList.grouped(a.count)) \(what): a list holds at most \(DataList.grouped(DataList.most))")
        }
        guard let first = a.first else {
            self.init(items: [])
            return
        }
        if let row = first as? [String: Any] {
            let fields: [String] = {
                if let order, Set(order) == Set(row.keys), order.count == row.count { return order }
                return row.keys.sorted()
            }()
            for f in fields where !DataList.isName(f) {
                throw refuse("`\(path)[0]`: the field `\(f)` is not a name: \(DataList.notAName)")
            }
            var rows: [[String: Item]] = []
            rows.reserveCapacity(a.count)
            for (k, any) in a.enumerated() {
                guard let r = any as? [String: Any] else {
                    throw refuse("`\(path)[\(k)]` is \(DataList.said(any)): the list's first item is a row")
                }
                guard Set(r.keys) == Set(fields) else {
                    throw refuse("`\(path)[\(k)]` has the fields \(r.keys.sorted().joined(separator: ", ")): the first row has \(fields.joined(separator: ", "))")
                }
                var out: [String: Item] = [:]
                for f in fields {
                    guard let item = Item.read(r[f]!) else {
                        throw refuse("`\(path)[\(k)].\(f)` is \(BingoValues.shown(r[f]!)): a field is a number, a point [x, y] or a word")
                    }
                    out[f] = item
                }
                rows.append(out)
            }
            self.init(fields: fields, rows: rows)
            return
        }
        var items: [Item] = []
        items.reserveCapacity(a.count)
        var kind: Item?
        for (k, any) in a.enumerated() {
            guard let item = Item.read(any) else {
                if any is [String: Any] { throw refuse("`\(path)[\(k)]` is a row: the list's first item is \(kind?.said ?? "not one")") }
                throw refuse("`\(path)[\(k)]` is \(BingoValues.shown(any)): an item is a number, a point [x, y], a word or a row")
            }
            if let kind, kind.kind != item.kind {
                throw refuse("`\(path)[\(k)]` is \(item.said): the list's first item is \(kind.said)")
            }
            if kind == nil { kind = item }
            items.append(item)
        }
        self.init(items: items)
    }

    /// What a value is, said in a refusal.
    static func said(_ any: Any) -> String {
        if let item = Item.read(any) { return item.said }
        if any is [String: Any] { return "a row" }
        return BingoValues.shown(any)
    }
}

/// Data handed to a scene from outside: a `.csv` or `.json` file for each name, standing in for the scene's own.
public struct GivenData: Equatable {
    /// Each name and the file it is read from.
    public var files: [String: URL]
    /// True when the same data is handed to every scene of a folder: a scene that holds no such name is passed over,
    /// not refused.
    public var forAll: Bool

    public init(files: [String: URL] = [:], forAll: Bool = false) {
        self.files = files
        self.forAll = forAll
    }

    public var isEmpty: Bool { files.isEmpty }
}

/// A scene's data: every list by name, with where it was read from.
public struct SceneData {
    /// Where a list came from.
    public enum Source: Equatable {
        /// Written inline under `[data]`.
        case scene
        /// A file `[data]` names.
        case file(URL)
        /// The `<scene>.data.json` beside the scene.
        case beside(URL)
        /// A file handed in from outside.
        case handed(URL)

        /// The source said in a line: `in the scene`, `from team.csv`, `handed in, from other.csv`.
        public var described: String {
            switch self {
            case .scene: return "in the movie"
            case .file(let u), .beside(let u): return "from \(u.lastPathComponent)"
            case .handed(let u): return "handed in, from \(u.lastPathComponent)"
            }
        }
    }

    /// One list, its name and its source.
    public struct Entry {
        public let name: String
        public let list: DataList
        public let source: Source
    }

    /// Every list, sorted by name.
    public let entries: [Entry]

    public init(entries: [Entry] = []) {
        self.entries = entries.sorted { $0.name < $1.name }
    }

    /// The lists by name.
    public var lists: [String: DataList] { Dictionary(uniqueKeysWithValues: entries.map { ($0.name, $0.list) }) }

    public var isEmpty: Bool { entries.isEmpty }

    /// The data of a scene. `values` is the scene's `[data]` table as read, nil where it has none; `order` gives the
    /// first row's fields as written, by data name, where the scene's reader kept them; `folder` is where a file the
    /// scene names is read from; `beside` is the `<scene>.data.json` beside it, read where it exists; `given` stands
    /// in for both. A name handed in or beside that the scene does not hold is refused, save that data handed to
    /// every scene of a folder passes over a scene without it. Every file read is appended to `sources`.
    public static func read(_ values: Any?, order: [String: [String]] = [:], folder: URL, beside: URL?, given: GivenData = GivenData(), sources: inout [URL]) throws -> SceneData {
        let besideFile = beside.flatMap { FileManager.default.fileExists(atPath: $0.path) ? $0 : nil }
        if values == nil, besideFile == nil, given.isEmpty { return SceneData() }
        let table: [String: Any]
        if let values {
            guard let t = values as? [String: Any] else { throw LivenError("`data` is a table of lists by name, as `[data]` with `scores = [12, 40]` under it") }
            table = t
        } else {
            table = [:]
        }
        for name in table.keys.sorted() where !DataList.isName(name) {
            throw LivenError("`data.\(name)`: `\(name)` is not a name: \(DataList.notAName)")
        }
        let names = Set(table.keys)
        func has() -> String { names.isEmpty ? "it has none" : "it has: " + names.sorted().joined(separator: ", ") }

        var lists: [String: Entry] = [:]
        // Handed, then beside, then the scene's own: a name is read from the first that holds it.
        for (name, url) in given.files.sorted(by: { $0.key < $1.key }) {
            guard names.contains(name) else {
                if given.forAll { continue }
                throw LivenError("--data \(name): the movie has no data `\(name)` (\(has()))")
            }
            lists[name] = Entry(name: name, list: try readFile(url, name: name, place: "--data \(name)"), source: .handed(url))
            sources.append(url)
        }
        if let besideFile {
            let text = try fileText(besideFile, place: besideFile.lastPathComponent)
            let any = try json(text, file: besideFile)
            guard let object = any as? [String: Any] else {
                throw LivenError("\(besideFile.lastPathComponent) is a JSON object of lists by name, as {\"scores\": [12, 40]}")
            }
            for name in object.keys.sorted() {
                guard names.contains(name) else {
                    throw LivenError("\(besideFile.lastPathComponent): `\(name)` is no data of the movie (\(has()))")
                }
                guard lists[name] == nil else { continue }
                let list = try DataList(array: object[name]!, path: name, prefix: "\(besideFile.lastPathComponent): ", order: JSONOrder.firstRowKeys(in: text, path: [name]))
                lists[name] = Entry(name: name, list: list, source: .beside(besideFile))
            }
            sources.append(besideFile)
        }
        for name in table.keys.sorted() {
            let v = table[name]!
            if let file = v as? [String: Any] {
                guard file.count == 1, let path = file["file"] as? String else {
                    throw LivenError("`data.\(name)` is a list, or `{ file = \"…\" }` naming a .csv or .json file beside the movie")
                }
                guard lists[name] == nil else { continue }
                let url = path.hasPrefix("/") ? URL(fileURLWithPath: path) : folder.appendingPathComponent(path)
                guard FileManager.default.fileExists(atPath: url.path) else {
                    throw LivenError("`data.\(name).file` is `\(path)`: no such file (looked for \(url.path))")
                }
                lists[name] = Entry(name: name, list: try readFile(url, name: name, place: "`data.\(name).file`"), source: .file(url))
                sources.append(url)
            } else {
                guard lists[name] == nil else { continue }
                lists[name] = Entry(name: name, list: try DataList(array: v, path: "data.\(name)", order: order[name]), source: .scene)
            }
        }
        return SceneData(entries: Array(lists.values))
    }

    /// A `.csv` or `.json` file of one list. `place` is where it was named, for a refusal.
    static func readFile(_ url: URL, name: String, place: String) throws -> DataList {
        let ext = url.pathExtension.lowercased()
        guard ext == "csv" || ext == "json" else {
            throw LivenError("\(place) is `\(url.lastPathComponent)`: a data file is a .csv or a .json")
        }
        let text = try fileText(url, place: place)
        if ext == "csv" { return try CSVData.parse(text, file: url.lastPathComponent) }
        let any = try json(text, file: url)
        guard any is [Any] else { throw LivenError("\(url.lastPathComponent) is not a list: a data file is a JSON array") }
        return try DataList(array: any, path: name, prefix: "\(url.lastPathComponent): ", order: JSONOrder.firstRowKeys(in: text, path: []))
    }

    static func fileText(_ url: URL, place: String) throws -> String {
        guard let data = FileManager.default.contents(atPath: url.path) else {
            throw LivenError("\(place) is `\(url.lastPathComponent)`: no such file (looked for \(url.path))")
        }
        guard var text = String(data: data, encoding: .utf8) else { throw LivenError("\(url.lastPathComponent) is not UTF-8 text") }
        if text.hasPrefix("\u{FEFF}") { text.removeFirst() }
        return text
    }

    static func json(_ text: String, file: URL) throws -> Any {
        do {
            return try JSONSerialization.jsonObject(with: Data(text.utf8), options: [.fragmentsAllowed])
        } catch {
            let why = (error as NSError).userInfo[NSDebugDescriptionErrorKey] as? String ?? error.localizedDescription
            throw LivenError("\(file.lastPathComponent) does not read as JSON: \(why)")
        }
    }
}

/// A CSV file read as rows: UTF-8, the first line its header of field names, a cell that reads as a finite number
/// written in digits a number and any other a word. An unquoted cell is trimmed of spaces and tabs. A column is
/// numbers when every cell in it reads as one, and words otherwise; an empty cell in a column whose other cells are
/// all numbers is refused. A number keeps the text its cell wrote, so `007` is drawn as `007` and read as 7.
public enum CSVData {
    /// The rows of `text`, the file named `file` in a refusal.
    public static func parse(_ text: String, file: String) throws -> DataList {
        var text = text
        if text.hasPrefix("\u{FEFF}") { text.removeFirst() }
        let records = try self.records(text, file: file)
        guard let header = records.first else { throw LivenError("\(file) has no header line: its first line names the fields") }
        for f in header.cells where !DataList.isName(f) {
            throw LivenError("\(file), line \(header.line): the field `\(f)` is not a name: \(DataList.notAName)")
        }
        if Set(header.cells).count != header.cells.count {
            let twice = header.cells.first { f in header.cells.filter { $0 == f }.count > 1 }!
            throw LivenError("\(file), line \(header.line): the field `\(twice)` is named twice")
        }
        let body = records.dropFirst()
        guard body.count <= DataList.most else {
            throw LivenError("\(file): \(DataList.grouped(body.count)) rows: a list holds at most \(DataList.grouped(DataList.most))")
        }
        var rows: [[String: DataList.Item]] = []
        rows.reserveCapacity(body.count)
        for r in body {
            guard r.cells.count == header.cells.count else {
                throw LivenError("\(file), line \(r.line): \(r.cells.count) cell\(r.cells.count == 1 ? "" : "s"), where the header has \(header.cells.count)")
            }
        }
        // A column is numbers when every cell reads as one; an empty cell among numbers is a gap, refused.
        var numbers: [Bool] = []
        for c in header.cells.indices {
            let cells = body.map { $0.cells[c] }
            let filled = cells.filter { !$0.isEmpty }
            let all = !filled.isEmpty && filled.allSatisfy { number($0) != nil }
            if all, let gap = body.first(where: { $0.cells[c].isEmpty }) {
                throw LivenError("\(file), line \(gap.line): the field `\(header.cells[c])` is empty, in a column of numbers: write its number")
            }
            numbers.append(all)
        }
        var texts: [[String: String]] = []
        for r in body {
            var row: [String: DataList.Item] = [:]
            var text: [String: String] = [:]
            for (c, (f, cell)) in zip(header.cells, r.cells).enumerated() {
                if numbers[c], let d = number(cell) {
                    row[f] = .number(d)
                    if CastMembers.written(d) != cell { text[f] = cell }
                } else {
                    row[f] = .word(cell)
                }
            }
            rows.append(row)
            texts.append(text)
        }
        return DataList(fields: header.cells, rows: rows, texts: texts)
    }

    /// A cell's number when it is a finite number written in digits; nil otherwise.
    static func number(_ cell: String) -> Double? {
        guard isNumber(cell), let d = Double(cell), d.isFinite else { return nil }
        return d
    }

    /// An optional sign, digits with at most one `.`, and an optional exponent.
    static func isNumber(_ s: String) -> Bool {
        var c = Array(s.utf8)[...]
        if c.first == UInt8(ascii: "+") || c.first == UInt8(ascii: "-") { c = c.dropFirst() }
        func digits() -> Int {
            var n = 0
            while let d = c.first, d >= UInt8(ascii: "0"), d <= UInt8(ascii: "9") { c = c.dropFirst(); n += 1 }
            return n
        }
        var n = digits()
        if c.first == UInt8(ascii: ".") { c = c.dropFirst(); n += digits() }
        guard n > 0 else { return false }
        if c.first == UInt8(ascii: "e") || c.first == UInt8(ascii: "E") {
            c = c.dropFirst()
            if c.first == UInt8(ascii: "+") || c.first == UInt8(ascii: "-") { c = c.dropFirst() }
            guard digits() > 0 else { return false }
        }
        return c.isEmpty
    }

    /// The file's records, each with the line it starts on. Blank lines at the end are dropped.
    static func records(_ text: String, file: String) throws -> [(cells: [String], line: Int)] {
        var out: [(cells: [String], line: Int)] = []
        var cells: [String] = []
        var cell = ""
        var line = 1, start = 1
        var quoted = false, wasQuoted = false
        var chars = Array(text)[...]
        /// The cell as read: a quoted cell as it is, an unquoted one trimmed of spaces and tabs.
        func done() -> String { wasQuoted ? cell : cell.trimmingCharacters(in: CharacterSet(charactersIn: " \t")) }
        func endRecord() {
            cells.append(done())
            out.append((cells, start))
            cells = []
            cell = ""
            wasQuoted = false
        }
        while let c = chars.first {
            chars = chars.dropFirst()
            if quoted {
                if c == "\"" {
                    if chars.first == "\"" { cell.append("\""); chars = chars.dropFirst() } else { quoted = false }
                } else {
                    if c == "\n" || c == "\r\n" || c == "\r" { line += 1 }
                    cell.append(c == "\r\n" ? "\n" : c)
                }
                continue
            }
            switch c {
            case "\"":
                // Spaces before a quoted cell's opening quote are not part of it.
                if !wasQuoted, cell.allSatisfy({ $0 == " " || $0 == "\t" }) { cell = "" }
                guard cell.isEmpty, !wasQuoted else { throw LivenError("\(file), line \(line): a quote inside a cell that is not quoted") }
                quoted = true
                wasQuoted = true
            case ",":
                cells.append(done())
                cell = ""
                wasQuoted = false
            case "\n", "\r\n", "\r":
                endRecord()
                line += 1
                start = line
            default:
                // Spaces after a quoted cell's closing quote are not part of it.
                if wasQuoted, c == " " || c == "\t" { continue }
                guard !wasQuoted else { throw LivenError("\(file), line \(line): text after a quoted cell's closing quote") }
                cell.append(c)
            }
        }
        if quoted { throw LivenError("\(file), line \(start): a quoted cell is never closed") }
        if !cell.isEmpty || !cells.isEmpty || wasQuoted { endRecord() }
        while let last = out.last, last.cells == [""] { out.removeLast() }
        return out
    }
}

/// The order a JSON text writes an object's keys in, which `JSONSerialization` does not keep.
public enum JSONOrder {
    /// The keys of the first object of the array at `path` in `text`, in written order: `[]` for an array that is
    /// the whole text, `["team"]` for the array under a top-level key, `["data", "team"]` for one deeper. Nil where
    /// there is no such array, its first item is no object, or the text does not scan.
    public static func firstRowKeys(in text: String, path: [String]) -> [String]? {
        var s = Scan(bytes: Array(text.utf8))
        return s.find(path[...])
    }

    /// The keys of the object at `path` in `text`, in written order: `["shot"]` for the object under a top-level
    /// key. Nil where there is no such object or the text does not scan.
    public static func objectKeys(in text: String, path: [String]) -> [String]? {
        var s = Scan(bytes: Array(text.utf8))
        for key in path { guard s.object(want: key) != nil else { return nil } }
        return s.object(want: nil)
    }

    struct Scan {
        let bytes: [UInt8]
        var i = 0

        mutating func space() {
            while i < bytes.count, [0x20, 0x09, 0x0A, 0x0D].contains(bytes[i]) { i += 1 }
        }

        mutating func peek() -> UInt8? {
            space()
            return i < bytes.count ? bytes[i] : nil
        }

        /// A string at `i`, decoded, with `i` past its closing quote.
        mutating func string() -> String? {
            guard peek() == UInt8(ascii: "\"") else { return nil }
            let start = i
            i += 1
            while i < bytes.count {
                if bytes[i] == UInt8(ascii: "\\") { i += 2; continue }
                if bytes[i] == UInt8(ascii: "\"") {
                    i += 1
                    let slice = Data(bytes[start..<i])
                    return (try? JSONSerialization.jsonObject(with: slice, options: [.fragmentsAllowed])) as? String
                }
                i += 1
            }
            return nil
        }

        /// Steps over one value.
        mutating func skip() -> Bool {
            guard let c = peek() else { return false }
            switch c {
            case UInt8(ascii: "\""): return string() != nil
            case UInt8(ascii: "{"), UInt8(ascii: "["):
                var depth = 0
                while i < bytes.count {
                    let b = bytes[i]
                    if b == UInt8(ascii: "\"") { guard string() != nil else { return false }; continue }
                    if b == UInt8(ascii: "{") || b == UInt8(ascii: "[") { depth += 1 }
                    if b == UInt8(ascii: "}") || b == UInt8(ascii: "]") {
                        depth -= 1
                        if depth == 0 { i += 1; return true }
                    }
                    i += 1
                }
                return false
            default:
                while i < bytes.count, ![UInt8(ascii: ","), UInt8(ascii: "}"), UInt8(ascii: "]"), 0x20, 0x09, 0x0A, 0x0D].contains(bytes[i]) { i += 1 }
                return true
            }
        }

        /// The keys of the object at `i`, in order, with `i` past it; or, with a `want`, `i` left at that key's value.
        mutating func object(want: String?) -> [String]? {
            guard peek() == UInt8(ascii: "{") else { return nil }
            i += 1
            var keys: [String] = []
            if peek() == UInt8(ascii: "}") { i += 1; return keys }
            while true {
                guard let k = string(), peek() == UInt8(ascii: ":") else { return nil }
                i += 1
                if let want, k == want { return [k] }
                keys.append(k)
                guard skip() else { return nil }
                switch peek() {
                case UInt8(ascii: ",")?: i += 1
                case UInt8(ascii: "}")?: i += 1; return want == nil ? keys : nil
                default: return nil
                }
            }
        }

        mutating func find(_ path: ArraySlice<String>) -> [String]? {
            if let key = path.first {
                guard object(want: key) != nil else { return nil }
                return find(path.dropFirst())
            }
            guard peek() == UInt8(ascii: "[") else { return nil }
            i += 1
            return object(want: nil)
        }
    }
}
