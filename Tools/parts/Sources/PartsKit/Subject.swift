import CryptoKit
import Foundation

/// A subject of the chain, read from the checkout's root: its baton, and its spec, `parts/<name>.spec`, which says
/// what kind of subject it is, the method that makes its aim and the views it is seen in. The views are declared there
/// once and every command reads them from there, never from the names of the files on disk.
///
///     kind part              the kind of subject (`part` unless said)
///     method cage-grid       how its aim is made, once chosen: `cage-grid` from traced contours, `target` a target mesh drawn
///     view <name>            one view it is seen in, a line each, in order; once the model is drawn, its framing:
///                            `view <name> turn <x> <y> <z> size <n> at <x> <y>`
///     model <member>         the cast member file the model's views draw, from the checkout's root
///     switch <param> <value> a switch or measure set in every picture of the model, a line each
///     skin <param>           the switch the picture with the skin off sets to 0
///
/// The core knows the subject's name, kind, views and where its own records go, and asks its method for the rest.
public struct Subject {
    public var name: String
    public var kind: Kind
    public var views: [String]
    public var methodName: String?
    /// Where the model stands in each view, for every view whose line frames it.
    public var framings: [String: Framing] = [:]
    /// The model's cast member file, once its views are drawn.
    public var model: String?
    /// The switches and measures every picture of the model is drawn with, in the order written.
    public var switches: [(name: String, value: String)] = []
    /// The switch the skin-off picture sets to 0.
    public var skin: String?

    /// The baton.
    public var baton: String { "parts/\(name).md" }
    /// The spec this is read from.
    public var spec: String { "parts/\(name).spec" }
    /// What the commands write for themselves.
    public var scratch: String { "scratch/\(name)/out/aim" }
    /// The ledger: every state move, check, look, pass and word of the user's, tracked beside the baton (`Ledger`).
    public var ledger: String { "parts/\(name).ledger" }
    /// The chosen photographs, one a declared view.
    public var pairs: String { "scratch/\(name)/pairs" }
    /// Measure's traced contours, a file a declared view.
    public var contours: String { "scratch/\(name)/contours" }

    /// How the user names it in a prompt, `/part <spoken> …`: a map's region and `map`, any other subject its name.
    public var spoken: String { kind == .map ? "\(name.dropLast(4)) map" : name }

    /// A subject with no spec yet is a part with no views and no method, which is where Gather begins; a name that
    /// ends `.map` is a region's map (`Kind.of`).
    public init(name: String) throws {
        self.name = name
        kind = Kind.of(subject: name)
        views = []
        let path = "parts/\(name).spec"
        guard let text = try? String(contentsOfFile: path, encoding: .utf8) else { return }
        try read(text, path: path)
    }

    init(name: String, spec text: String) throws {
        self.name = name
        kind = Kind.of(subject: name)
        views = []
        try read(text, path: "parts/\(name).spec")
    }

    mutating func read(_ text: String, path: String) throws {
        var said: Set<String> = []
        for (number, raw) in text.components(separatedBy: "\n").enumerated() {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") { continue }
            let words = line.split(separator: " ").map(String.init)
            let place = "\(path):\(number + 1)"
            let shape = "\(place): a line is `kind <kind>`, `method <method>`, `view <name> [turn <x> <y> <z> size <n> at <x> <y>]`, `model <member>`, `switch <param> <value>` or `skin <param>`"
            guard words.count >= 2 else { throw PartsError(shape) }
            if words[0] != "view", words[0] != "switch", words.count != 2 { throw PartsError(shape) }
            switch words[0] {
            case "kind":
                guard said.insert("kind").inserted else { throw PartsError("\(place): a second `kind`") }
                guard let kind = Kind.named(words[1]) else {
                    throw PartsError("\(place): no kind `\(words[1])`; there are \(Kind.all.map { "`\($0.name)`" }.joined(separator: ", "))")
                }
                guard kind == Kind.of(subject: name) else {
                    throw PartsError("\(place): the kind `\(kind.name)` is not what the name `\(name)` says; a map is named `<region>.map`, and only a map")
                }
                self.kind = kind
            case "method":
                guard said.insert("method").inserted else { throw PartsError("\(place): a second `method`") }
                guard Methods.names.contains(words[1]) else {
                    throw PartsError("\(place): no method `\(words[1])`; there are \(Methods.names.map { "`\($0)`" }.joined(separator: ", "))")
                }
                methodName = words[1]
            case "view":
                guard !views.contains(words[1]) else { throw PartsError("\(place): the view `\(words[1])` is declared twice") }
                guard words[1].allSatisfy({ $0.isLetter || $0.isNumber || $0 == "-" }) else {
                    throw PartsError("\(place): a view's name is letters, numbers and `-`")
                }
                views.append(words[1])
                if words.count > 2 { framings[words[1]] = try Framing(Array(words[2...]), place: place) }
            case "model":
                guard model == nil else { throw PartsError("\(place): a second `model`") }
                guard words[1].hasSuffix(".toml") else { throw PartsError("\(place): the model is a cast member's `.toml` file") }
                model = words[1]
            case "switch":
                guard words.count == 3, Double(words[2]) != nil else { throw PartsError("\(place): a switch is `switch <param> <number>`") }
                guard !switches.contains(where: { $0.name == words[1] }) else { throw PartsError("\(place): the switch `\(words[1])` is set twice") }
                switches.append((words[1], words[2]))
            case "skin":
                guard skin == nil else { throw PartsError("\(place): a second `skin`") }
                skin = words[1]
            default:
                throw PartsError(shape)
            }
        }
        if let skin, !switches.contains(where: { $0.name == skin }) {
            throw PartsError("\(path): the skin `\(skin)` is no `switch` line; the skin is drawn on in every picture but the one with it off")
        }
    }

    /// The method that makes the subject's aim, once its spec names one.
    public func method() -> AimMethod? { methodName.flatMap { Methods.make($0, subject: self) } }

    /// The method, or why there is none.
    public func requireMethod() throws -> AimMethod {
        guard let method = method() else { throw PartsError("\(spec) names no method: add `method <method>`, one of \(Methods.names.joined(separator: ", "))") }
        return method
    }

    /// The statements a look answers, beside the method's tracked files.
    public var list: String? { method().map { "\($0.folder)/list.txt" } }

    /// A digest of the aim as written: every file the method makes it of, and the list of statements. A check or a
    /// look is of one digest, and stands only while the files still give it.
    public func digest() -> String {
        guard let method = method() else { return "none" }
        var hash = SHA256()
        for path in method.digestFiles() + [list ?? ""] {
            hash.update(data: Data(path.utf8))
            hash.update(data: FileManager.default.contents(atPath: path) ?? Data())
        }
        return hash.finalize().prefix(6).map { String(format: "%02x", $0) }.joined()
    }

    /// A digest of the construction alone, as the method reads it.
    public func construction() -> String { method()?.construction() ?? "none" }

    /// Whether the last check passed, and was of the aim as it stands.
    public func checkStands() -> Bool {
        guard let last = Ledger(subject: self).lastCheck else { return false }
        return last.passed && last.digest == digest()
    }

    /// The declared view each file of a folder is for: a file whose name, less its extension, is a declared view.
    public func file(in folder: String, for view: String) -> String? {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? []
        return names.sorted().first { ($0 as NSString).deletingPathExtension == view && !$0.hasPrefix(".") }
            .map { "\(folder)/\($0)" }
    }
}
