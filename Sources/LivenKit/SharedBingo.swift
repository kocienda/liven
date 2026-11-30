import Foundation

/// The `let` and `fn` lines a scene's folder and a library share with every file under them: each `<name>.bingo` of a
/// `bingo/` folder, read as a `bingo` block is. A scene, a cast member and a behavior file each get these names below their
/// own, so a file's own `let` or `fn` of a name wins over the shared one, and a scene's beat keeps its meaning.
///
/// `folders` are looked in first to last, `bingo/` beside the scene before the library's: a name defined in an
/// earlier folder wins over the same name in a later one. Within one folder, a name two files define is refused,
/// naming both, since nothing says which of them is meant. A folder that is not there gives nothing.
public final class SharedBingo {
    public let folders: [URL]
    /// The `bingo` blocks of the files a scene refers to, read before the folders, an earlier block winning a name.
    public let blocks: [(source: String, text: String)]
    private var read: Result<(program: Bingo.Program, files: [URL]), Error>?
    private let lock = NSLock()

    public init(blocks: [(source: String, text: String)] = [], folders: [URL]) {
        self.blocks = blocks
        self.folders = folders
    }

    /// The shared definitions, read once.
    public func program() throws -> Bingo.Program {
        try load().program
    }

    /// The `.bingo` files read, in the order they were read: none until `program()` has been asked for.
    public var files: [URL] {
        lock.lock()
        defer { lock.unlock() }
        guard case .success(let r)? = read else { return [] }
        return r.files
    }

    private func load() throws -> (program: Bingo.Program, files: [URL]) {
        lock.lock()
        defer { lock.unlock() }
        if let read { return try read.get() }
        let result = Result {
            guard !blocks.isEmpty else { return try SharedBingo.read(folders) }
            var program = Bingo.Program()
            for b in blocks { program = try program.over(try Bingo.Program(parsing: b.text, source: b.source)) }
            let folders = try SharedBingo.read(folders)
            return (try program.over(folders.program), folders.files)
        }
        read = result
        return try result.get()
    }

    /// The files of `folders` read and merged, earlier folders winning.
    static func read(_ folders: [URL]) throws -> (program: Bingo.Program, files: [URL]) {
        var program = Bingo.Program()
        var files: [URL] = []
        for folder in folders {
            let urls = ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [])
                .filter { $0.pathExtension == "bingo" }
                .sorted { $0.lastPathComponent < $1.lastPathComponent }
            guard !urls.isEmpty else { continue }
            var here = Bingo.Program()
            var definedIn: [String: String] = [:]
            for url in urls {
                let source = "\(folder.lastPathComponent)/\(url.lastPathComponent)"
                let text: String
                do { text = try String(contentsOf: url, encoding: .utf8) } catch { throw LivenError("\(url.path): \(error.localizedDescription)") }
                let file = try Bingo.Program(parsing: text, source: source)
                for name in file.names.sorted() {
                    if let other = definedIn[name] {
                        throw LivenError("`\(name)` is defined in both \(other) and \(source): a name is defined in one file of a `bingo/` folder")
                    }
                    definedIn[name] = source
                }
                here = try here.over(file)
                files.append(url)
            }
            program = try program.over(here)
        }
        return (program, files)
    }
}
