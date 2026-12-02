// Completing a file after `@`, as Tug's prompt does: the files under a host's folders, walked off the main thread each
// time a list opens and served from the last walk meanwhile, with `.git`, what a `.gitignore` ignores and the files
// that hold secrets left out; a query ranked fuzzily against each file's name and then its path, the matched letters
// marked; a query that starts `/` or `~` listing that folder's children instead; and the provider that offers them, a
// file accepted as a link (`UnderlingLinks`) and a folder, on Tab, gone into. Underling knows nothing of which folders
// these are; the host names them.
import AppKit

/// A folder a host searches, and the name a row's folder starts with.
public struct UnderlingFileRoot: Equatable {
    public var url: URL
    public var label: String

    public init(url: URL, label: String? = nil) {
        self.url = url.standardizedFileURL
        self.label = label ?? url.standardizedFileURL.lastPathComponent
    }
}

/// A file or folder of an index: which root, and its path under it written with `/`, a folder's with no slash after.
public struct UnderlingFileEntry: Equatable {
    public var root: Int
    public var relative: String
    public var isFolder: Bool

    public init(root: Int, relative: String, isFolder: Bool) {
        self.root = root
        self.relative = relative
        self.isFolder = isFolder
    }

    /// Its last component.
    public var name: String { (relative as NSString).lastPathComponent }
    /// What stands before its name, empty at a root's top level.
    public var folder: String { (relative as NSString).deletingLastPathComponent }
}

/// One `.gitignore`: its lines, read as git reads them, about the folder it stands in.
public struct UnderlingIgnore {
    struct Rule {
        var pattern: [Character]
        var negated: Bool
        var foldersOnly: Bool
        var anchored: Bool
    }

    let rules: [Rule]

    public init(_ text: String) {
        var rules: [Rule] = []
        for raw in text.components(separatedBy: .newlines) {
            var line = raw
            while line.hasSuffix(" ") && !line.hasSuffix("\\ ") { line.removeLast() }
            guard !line.isEmpty, !line.hasPrefix("#") else { continue }
            var negated = false
            if line.hasPrefix("!") {
                negated = true
                line.removeFirst()
            } else if line.hasPrefix("\\!") || line.hasPrefix("\\#") {
                line.removeFirst()
            }
            var foldersOnly = false
            if line.hasSuffix("/") {
                foldersOnly = true
                line.removeLast()
            }
            let anchored = line.contains("/")
            if line.hasPrefix("/") { line.removeFirst() }
            guard !line.isEmpty else { continue }
            rules.append(Rule(pattern: Array(line), negated: negated, foldersOnly: foldersOnly, anchored: anchored))
        }
        self.rules = rules
    }

    /// The `.gitignore` in a folder, where it has one that reads.
    public init?(folder: URL) {
        guard let text = try? String(contentsOf: folder.appendingPathComponent(".gitignore"), encoding: .utf8) else { return nil }
        self.init(text)
    }

    /// Whether a path below this file's folder is ignored: true or false by the last line that speaks of it, nil where
    /// none does.
    public func ignores(_ relative: String, isFolder: Bool) -> Bool? {
        let name = Array((relative as NSString).lastPathComponent)
        let path = Array(relative)
        var verdict: Bool?
        for rule in rules where !rule.foldersOnly || isFolder {
            if Self.glob(rule.pattern[...], rule.anchored ? path[...] : name[...]) { verdict = !rule.negated }
        }
        return verdict
    }

    /// Whether a pattern matches the whole of a text as git's wildmatch does: `*` and `?` within one component, `[…]`
    /// a class, `**` across components and `**/` any number of folders, none among them.
    static func glob(_ pattern: ArraySlice<Character>, _ text: ArraySlice<Character>) -> Bool {
        guard let p = pattern.first else { return text.isEmpty }
        switch p {
        case "*":
            let rest = pattern.dropFirst()
            if rest.first == "*" {
                let after = rest.dropFirst()
                if after.first == "/" {
                    // `**/`: no folders at all, or any run of them.
                    if glob(after.dropFirst(), text) { return true }
                    var t = text
                    while let slash = t.firstIndex(of: "/") {
                        t = t[(slash + 1)...]
                        if glob(after.dropFirst(), t) { return true }
                    }
                    return false
                }
                var t = text
                while true {
                    if glob(after, t) { return true }
                    guard !t.isEmpty else { return false }
                    t = t.dropFirst()
                }
            }
            var t = text
            while true {
                if glob(rest, t) { return true }
                guard let c = t.first, c != "/" else { return false }
                t = t.dropFirst()
            }
        case "?":
            guard let c = text.first, c != "/" else { return false }
            return glob(pattern.dropFirst(), text.dropFirst())
        case "[":
            guard let c = text.first, c != "/", let (matched, rest) = Self.classMatch(pattern.dropFirst(), c) else {
                return pattern.count > 0 && text.first == "[" && glob(pattern.dropFirst(), text.dropFirst())
            }
            return matched && glob(rest, text.dropFirst())
        case "\\":
            let escaped = pattern.dropFirst()
            guard let e = escaped.first else { return text.first == "\\" && text.count == 1 }
            return text.first == e && glob(escaped.dropFirst(), text.dropFirst())
        default:
            return text.first == p && glob(pattern.dropFirst(), text.dropFirst())
        }
    }

    /// A bracket class read from after its `[`: whether it holds the character, and the pattern after its `]`; nil
    /// for a `[` that closes nowhere, which is then a literal.
    private static func classMatch(_ pattern: ArraySlice<Character>, _ c: Character) -> (Bool, ArraySlice<Character>)? {
        var p = pattern
        var negated = false
        if p.first == "!" || p.first == "^" {
            negated = true
            p = p.dropFirst()
        }
        var matched = false
        var first = true
        while let x = p.first {
            if x == "]" && !first { return (matched != negated, p.dropFirst()) }
            first = false
            p = p.dropFirst()
            if p.first == "-", let hi = p.dropFirst().first, hi != "]" {
                if x <= c && c <= hi { matched = true }
                p = p.dropFirst(2)
            } else if x == c {
                matched = true
            }
        }
        return nil
    }
}

/// The files under a host's folders, walked again on asking.
public final class UnderlingFileIndex {
    /// The most a walk gathers.
    public static let limit = 20_000

    public let roots: [UnderlingFileRoot]
    /// The last walk's files, in walk order.
    public private(set) var entries: [UnderlingFileEntry] = []
    /// Whether any walk has landed.
    public private(set) var hasWalked = false
    /// Called on the main queue when a walk lands.
    public var onChange: (() -> Void)?

    private var walking = false
    private var again = false
    private static let queue = DispatchQueue(label: "underling.file-index", qos: .userInitiated)

    public init(roots: [UnderlingFileRoot]) {
        self.roots = roots
    }

    /// Walks the roots again off the main thread; the files land on the main queue, then `onChange`. A refresh asked
    /// for during a walk walks once more after it.
    public func refresh() {
        guard !walking else {
            again = true
            return
        }
        walking = true
        let roots = roots
        Self.queue.async { [weak self] in
            let found = Self.walk(roots)
            DispatchQueue.main.async {
                guard let self else { return }
                self.entries = found
                self.hasWalked = true
                self.walking = false
                self.onChange?()
                if self.again {
                    self.again = false
                    self.refresh()
                }
            }
        }
    }

    /// Every file and folder under the roots, depth first in name order: `.git`, the secrets, what a `.gitignore`
    /// ignores and a package's insides left out; a folder reached from two roots walked under the first; at most
    /// `limit`.
    public static func walk(_ roots: [UnderlingFileRoot]) -> [UnderlingFileEntry] {
        var found: [UnderlingFileEntry] = []
        var seen = Set<String>()
        for (index, root) in roots.enumerated() {
            guard found.count < limit else { break }
            let real = root.url.resolvingSymlinksInPath().path
            guard !seen.contains(real) else { continue }
            seen.insert(real)
            let ignores: [(folder: String, ignore: UnderlingIgnore)] = UnderlingIgnore(folder: root.url).map { [("", $0)] } ?? []
            walk(root.url, relative: "", root: index, ignores: ignores, seen: &seen, into: &found)
        }
        return found
    }

    private static func walk(_ folder: URL, relative: String, root: Int, ignores: [(folder: String, ignore: UnderlingIgnore)],
                             seen: inout Set<String>, into found: inout [UnderlingFileEntry]) {
        for child in children(of: folder) {
            guard found.count < limit else { return }
            let name = child.url.lastPathComponent
            guard name != ".git" else { continue }
            let path = relative.isEmpty ? name : relative + "/" + name
            let isFolder = child.isFolder && !child.isPackage
            guard !isSecret(name: name, relative: path), !ignored(path, isFolder: isFolder, by: ignores) else { continue }
            found.append(UnderlingFileEntry(root: root, relative: path, isFolder: isFolder))
            guard isFolder else { continue }
            let real = child.url.resolvingSymlinksInPath().path
            guard !seen.contains(real) else { continue }
            seen.insert(real)
            var inner = ignores
            if let ignore = UnderlingIgnore(folder: child.url) { inner.append((path, ignore)) }
            walk(child.url, relative: path, root: root, ignores: inner, seen: &seen, into: &found)
        }
    }

    /// Whether the `.gitignore` files above a path ignore it, the nearest that speaks deciding.
    static func ignored(_ path: String, isFolder: Bool, by ignores: [(folder: String, ignore: UnderlingIgnore)]) -> Bool {
        var verdict = false
        for (folder, ignore) in ignores {
            let below = folder.isEmpty ? path : String(path.dropFirst(folder.count + 1))
            if let said = ignore.ignores(below, isFolder: isFolder) { verdict = said }
        }
        return verdict
    }

    /// A folder's children in name order, with whether each is a folder and a package; none for a folder that does
    /// not read.
    static func children(of folder: URL) -> [(url: URL, isFolder: Bool, isPackage: Bool)] {
        let keys: [URLResourceKey] = [.isDirectoryKey, .isPackageKey]
        guard let urls = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: keys,
                                                                          options: []) else { return [] }
        return urls.map { url in
            let values = try? url.resourceValues(forKeys: Set(keys))
            return (url, values?.isDirectory ?? false, values?.isPackage ?? false)
        }
        .sorted { $0.url.lastPathComponent.localizedStandardCompare($1.url.lastPathComponent) == .orderedAscending }
    }

    /// Whether a file holds secrets, by its name or its path: never indexed and never listed.
    public static func isSecret(name: String, relative: String) -> Bool {
        if name.hasPrefix(".env") || name.hasSuffix(".pem") || name.hasSuffix(".key") { return true }
        if name.hasPrefix("id_rsa") || name.hasPrefix("id_ed25519") { return true }
        if ["secrets.json", "credentials.json", ".npmrc", ".ssh"].contains(name) { return true }
        if relative == ".aws/credentials" || relative.hasSuffix("/.aws/credentials") { return true }
        return relative.split(separator: "/").contains(".ssh")
    }
}

/// A file ranked against a query, with the letters of its name and of its path the query matched.
public struct UnderlingFileMatch: Equatable {
    public var entry: UnderlingFileEntry
    public var nameMarks: [NSRange]
    public var pathMarks: [NSRange]
}

public enum UnderlingFileRanking {
    /// The most a list offers.
    public static let rows = 8

    /// A typed query less the punctuation a sentence puts after it.
    public static func query(_ raw: String) -> String {
        var query = raw
        while let last = query.last, ".,;:!?)]}\"'".contains(last) { query.removeLast() }
        return query
    }

    /// The best files for a query, at most `rows`. An empty query offers each root's top level, folders first;
    /// otherwise every name match ranks above every match on the path alone, a query holding `/` is matched against
    /// the path alone, and within a group the higher score, the shorter path, the path in order and the root's order
    /// decide.
    public static func rank(_ entries: [UnderlingFileEntry], roots: [UnderlingFileRoot], query: String) -> [UnderlingFileMatch] {
        guard !query.isEmpty else {
            return entries.filter { !$0.relative.contains("/") && !$0.relative.hasPrefix(".") }
                .sorted { a, b in
                    if a.root != b.root { return a.root < b.root }
                    if a.isFolder != b.isFolder { return a.isFolder }
                    return a.relative.localizedStandardCompare(b.relative) == .orderedAscending
                }
                .prefix(rows).map { UnderlingFileMatch(entry: $0, nameMarks: [], pathMarks: []) }
        }
        let wanted = Array(query.utf16).map(fold)
        let byPath = query.contains("/")
        var scored: [(group: Int, score: Int, match: UnderlingFileMatch)] = []
        for entry in entries {
            if !byPath, let found = score(wanted, in: entry.name) {
                scored.append((0, found.score, UnderlingFileMatch(entry: entry, nameMarks: found.marks, pathMarks: [])))
            } else if let found = score(wanted, in: entry.relative) {
                scored.append((1, found.score, UnderlingFileMatch(entry: entry, nameMarks: [], pathMarks: found.marks)))
            }
        }
        scored.sort { a, b in
            if a.group != b.group { return a.group < b.group }
            if a.score != b.score { return a.score > b.score }
            let x = a.match.entry, y = b.match.entry
            if x.relative.utf16.count != y.relative.utf16.count { return x.relative.utf16.count < y.relative.utf16.count }
            if x.relative != y.relative { return x.relative < y.relative }
            return x.root < y.root
        }
        return scored.prefix(rows).map(\.match)
    }

    /// A UTF-16 unit compared without case.
    static func fold(_ u: unichar) -> unichar {
        if u >= 0x41 && u <= 0x5A { return u + 32 }
        guard u >= 0x80, let s = String(utf16CodeUnits: [u], count: 1).lowercased().utf16.first,
              String(utf16CodeUnits: [u], count: 1).lowercased().utf16.count == 1 else { return u }
        return s
    }

    private static let separators: Set<unichar> = [0x2F, 0x2D, 0x5F, 0x2E, 0x20]

    /// The best score of a query's letters in order in a text, tried from each place its first letter stands, and the
    /// ranges the letters matched; nil where they do not all stand.
    static func score(_ wanted: [unichar], in text: String) -> (score: Int, marks: [NSRange])? {
        let units = Array(text.utf16)
        let folded = units.map(fold)
        guard let first = wanted.first, wanted.count <= units.count else { return nil }
        var best: (score: Int, places: [Int])?
        for start in folded.indices where folded[start] == first {
            var places = [start]
            var at = start + 1
            for w in wanted.dropFirst() {
                while at < folded.count, folded[at] != w { at += 1 }
                guard at < folded.count else { break }
                places.append(at)
                at += 1
            }
            guard places.count == wanted.count else { break }
            var score = start == 0 ? 16 : 0
            for (i, place) in places.enumerated() {
                if place > 0 {
                    let before = units[place - 1]
                    let lowerToUpper = before >= 0x61 && before <= 0x7A && units[place] >= 0x41 && units[place] <= 0x5A
                    if separators.contains(before) || lowerToUpper { score += 8 }
                }
                if i > 0 {
                    if place == places[i - 1] + 1 { score += 4 } else { score -= place - places[i - 1] - 1 }
                }
            }
            if best == nil || score > best!.score { best = (score, places) }
        }
        guard let best else { return nil }
        var marks: [NSRange] = []
        for place in best.places {
            if let last = marks.last, NSMaxRange(last) == place {
                marks[marks.count - 1].length += 1
            } else {
                marks.append(NSRange(location: place, length: 1))
            }
        }
        return (best.score, marks)
    }
}

/// A folder's children for a query that starts `/` or `~`.
public enum UnderlingFileListing {
    /// One child listed: its file, whether it is a folder, and the letters of its name the query matched.
    public struct Child: Equatable {
        public var url: URL
        public var isFolder: Bool
        public var marks: [NSRange]
    }

    /// Whether a query lists a folder rather than searching the index.
    public static func lists(_ query: String) -> Bool { query.hasPrefix("/") || query.hasPrefix("~") }

    /// The folder a listing query names as written, through its last `/`, and what follows it.
    public static func split(_ query: String) -> (folder: String, rest: String)? {
        guard lists(query), let slash = query.lastIndex(of: "/") else { return nil }
        return (String(query[...slash]), String(query[query.index(after: slash)...]))
    }

    /// The children of the folder a query names, ranked by name against what follows the folder, at most
    /// `UnderlingFileRanking.rows`: hidden names only where that starts with `.`, never a secret, and nothing for a
    /// folder that does not read.
    public static func list(_ query: String) -> (folder: String, children: [Child]) {
        guard let (folder, rest) = split(query) else { return (query, []) }
        let url = URL(fileURLWithPath: (folder as NSString).expandingTildeInPath, isDirectory: true)
        return (folder, children(of: url, matching: rest, ignore: nil))
    }

    /// A folder's children ranked by name against a query as the index's names are, folders first for an empty one.
    static func children(of folder: URL, matching rest: String, ignore: UnderlingIgnore?) -> [Child] {
        let hidden = rest.hasPrefix(".")
        let entries = UnderlingFileIndex.children(of: folder).compactMap { child -> (URL, UnderlingFileEntry)? in
            let name = child.url.lastPathComponent
            let isFolder = child.isFolder && !child.isPackage
            guard hidden || !name.hasPrefix("."), name != ".git",
                  !UnderlingFileIndex.isSecret(name: name, relative: child.url.path),
                  ignore?.ignores(name, isFolder: isFolder) != true else { return nil }
            return (child.url, UnderlingFileEntry(root: 0, relative: name, isFolder: isFolder))
        }
        let urls = Dictionary(entries.map { ($0.1.relative, $0.0) }, uniquingKeysWith: { a, _ in a })
        let ranked: [UnderlingFileMatch]
        if rest.isEmpty {
            ranked = entries.map(\.1).sorted { a, b in
                if a.isFolder != b.isFolder { return a.isFolder }
                return a.relative.localizedStandardCompare(b.relative) == .orderedAscending
            }
            .prefix(UnderlingFileRanking.rows).map { UnderlingFileMatch(entry: $0, nameMarks: [], pathMarks: []) }
        } else {
            ranked = UnderlingFileRanking.rank(entries.map(\.1), roots: [], query: rest)
        }
        return ranked.compactMap { match in
            urls[match.entry.relative].map { Child(url: $0, isFolder: match.entry.isFolder, marks: match.nameMarks) }
        }
    }
}

/// `@` and a file: the host's folders searched as typed, a file accepted as a link, a folder gone into with Tab.
public final class UnderlingFileCompletion: UnderlingCompletionProvider {
    public let trigger: Character = "@"
    /// The heading of a search of the index; a listing is headed by its folder as written.
    public static let section = "Files"
    public var sections: [String] { [Self.section] }
    public var onChange: (() -> Void)?

    /// The folders searched, in order.
    public var roots: [UnderlingFileRoot] {
        didSet {
            guard roots != oldValue else { return }
            index = Self.index(roots, for: self)
        }
    }
    public private(set) var index: UnderlingFileIndex

    /// What each item the last list offered stands for, by its name and detail, read off the main thread by the
    /// previews.
    private var kept: [String: (url: URL, isFolder: Bool)] = [:]
    private let lock = NSLock()
    /// Where the token the list was last opened for starts.
    private var opened: Int?

    public init(roots: [UnderlingFileRoot]) {
        self.roots = roots
        index = UnderlingFileIndex(roots: roots)
        index.onChange = { [weak self] in self?.onChange?() }
    }

    private static func index(_ roots: [UnderlingFileRoot], for provider: UnderlingFileCompletion) -> UnderlingFileIndex {
        let index = UnderlingFileIndex(roots: roots)
        index.onChange = { [weak provider] in provider?.onChange?() }
        return index
    }

    public func items() -> [UnderlingCompletionItem] { ranked(for: "") ?? [] }
    public func knows(_ name: String) -> Bool { false }

    /// `@` where a token may start, then anything but whitespace, the link's brackets and another `@`, up to the
    /// caret; the query and the range stop before a sentence's punctuation. A new token walks the folders again.
    public func token(in text: String, caret: Int) -> (range: NSRange, query: String)? {
        let string = text as NSString
        guard caret >= 0, caret <= string.length else { return nil }
        var start = caret
        while start > 0, Self.isTokenCharacter(string.character(at: start - 1)) { start -= 1 }
        guard start > 0, string.character(at: start - 1) == 0x40, UnderlingCompletion.opens(string, before: start - 1) else {
            opened = nil
            return nil
        }
        let query = UnderlingFileRanking.query(string.substring(with: NSRange(location: start, length: caret - start)))
        let range = NSRange(location: start - 1, length: (query as NSString).length + 1)
        if opened != range.location {
            opened = range.location
            index.refresh()
        }
        return (range, query)
    }

    static func isTokenCharacter(_ c: unichar) -> Bool {
        if c == 0x40 || c == 0x27E8 || c == 0x27E9 { return false }
        guard let scalar = Unicode.Scalar(c) else { return true }
        return !CharacterSet.whitespacesAndNewlines.contains(scalar)
    }

    public func ranked(for query: String) -> [UnderlingCompletionItem]? {
        var keep: [String: (URL, Bool)] = [:]
        var items: [UnderlingCompletionItem] = []
        if UnderlingFileListing.lists(query) {
            let (folder, children) = UnderlingFileListing.list(query)
            for child in children {
                let name = child.url.lastPathComponent
                let item = UnderlingCompletionItem(name: folder + name, detail: folder, section: folder, title: name,
                                                   marks: child.marks)
                keep[Self.key(item)] = (child.url, child.isFolder)
                items.append(item)
            }
        } else {
            let matches: [UnderlingFileMatch]
            if index.hasWalked {
                matches = UnderlingFileRanking.rank(index.entries, roots: roots, query: query)
            } else if query.isEmpty {
                matches = firstList()
            } else {
                matches = []
            }
            for match in matches {
                let item = self.item(match)
                keep[Self.key(item)] = (roots[match.entry.root].url.appendingPathComponent(match.entry.relative), match.entry.isFolder)
                items.append(item)
            }
        }
        lock.lock()
        kept = keep
        lock.unlock()
        return items
    }

    /// Each root's top level read directly, for the list that opens before any walk has landed.
    private func firstList() -> [UnderlingFileMatch] {
        var entries: [UnderlingFileEntry] = []
        for (i, root) in roots.enumerated() {
            for child in UnderlingFileListing.children(of: root.url, matching: "", ignore: UnderlingIgnore(folder: root.url)) {
                entries.append(UnderlingFileEntry(root: i, relative: child.url.lastPathComponent, isFolder: child.isFolder))
            }
        }
        return UnderlingFileRanking.rank(entries, roots: roots, query: "")
    }

    /// A match's row: its path as typed, its name, and its folder under its root's label, each with its marks.
    private func item(_ match: UnderlingFileMatch) -> UnderlingCompletionItem {
        let entry = match.entry
        let label = roots[entry.root].label
        let folder = entry.folder
        let detail = folder.isEmpty ? label : label + "/" + folder
        var marks = match.nameMarks
        var detailMarks: [NSRange] = []
        let nameStart = folder.isEmpty ? 0 : (folder as NSString).length + 1
        let shift = (label as NSString).length + 1
        for mark in match.pathMarks {
            if mark.location >= nameStart {
                marks.append(NSRange(location: mark.location - nameStart, length: mark.length))
            } else {
                // A run of marked letters may cross the slash before the name.
                let inFolder = min(NSMaxRange(mark), (folder as NSString).length) - mark.location
                if inFolder > 0 { detailMarks.append(NSRange(location: mark.location + shift, length: inFolder)) }
                if NSMaxRange(mark) > nameStart {
                    marks.append(NSRange(location: 0, length: NSMaxRange(mark) - nameStart))
                }
            }
        }
        return UnderlingCompletionItem(name: entry.relative, detail: detail, section: Self.section, title: entry.name,
                                       marks: marks, detailMarks: detailMarks)
    }

    private static func key(_ item: UnderlingCompletionItem) -> String { item.name + "\u{0}" + item.detail }

    /// The file an item of the last list stands for.
    func resolve(_ item: UnderlingCompletionItem) -> (url: URL, isFolder: Bool)? {
        lock.lock()
        defer { lock.unlock() }
        return kept[Self.key(item)]
    }

    /// Tab on a folder goes into it, the list kept open; anything else is linked, the list closed. A folder whose
    /// path holds whitespace cannot be gone into, since the token ends there, and is linked.
    public func acceptance(of item: UnderlingCompletionItem, replacing range: NSRange, in text: String,
                           descending: Bool) -> UnderlingCompletionAcceptance? {
        guard let file = resolve(item) else { return nil }
        if file.isFolder, descending, !item.name.contains(where: { $0.isWhitespace }) {
            let replacement = "@" + item.name + "/"
            return .init(edit: .init(range: range, replacement: replacement,
                                     caret: range.location + (replacement as NSString).length), keepsOpen: true)
        }
        let without = (text as NSString).replacingCharacters(in: range, with: "")
        let insertion = UnderlingLinks.insertion(of: [file.url], at: range.location, in: without)
        return .init(edit: .init(range: range, replacement: insertion.replacement, caret: insertion.caret))
    }

    /// The file's icon as the Finder shows it, one frame.
    public func previewFrames(for item: UnderlingCompletionItem, side: CGFloat, scale: CGFloat) -> [CGImage] {
        guard let file = resolve(item) else { return [] }
        let icon = NSWorkspace.shared.icon(forFile: file.url.path)
        var rect = NSRect(x: 0, y: 0, width: side * scale, height: side * scale)
        return icon.cgImage(forProposedRect: &rect, context: nil, hints: nil).map { [$0] } ?? []
    }
}
