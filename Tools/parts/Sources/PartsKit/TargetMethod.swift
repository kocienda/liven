import CryptoKit
import Foundation

/// The `target` method: the aim is a target surface, drawn. A target is a mesh with named places (`atlas targets`);
/// its own points and faces are written into the member as its cage, so what Liven draws is the target's surface and
/// no second cage is fitted to it or traced from a photograph. A point that is one of the target's named places is
/// named for it in the cage, so the exam and every later step find the places on the member itself. The check is the
/// part's exam, the drawn surface against the target and the yardstick's measures, which the aim passes by what it
/// is; what the method leaves to judge is whether the target is the right thing to aim at, and the looks beside the
/// photographs judge that.
///
/// Its tracked files are in `notebooks/<subject>/maquette/`: the member, whose cage block `just parts cage` writes;
/// `target.spec`; and one movie a declared view. `target.spec`:
///
///     target <target.points>      the target, with its `<name>.places` beside it
///     yardstick <file>            the measures' marks, for the exam
///     origin <place>              the named place that is the member's origin
///     scale <k>                   member units to one of the target's
///
/// The exam is the spike's tool, `spikes/outside-in/tools/exam.swift`, built into `.build/fit/` when missing or older
/// than its source.
public struct TargetMethod: AimMethod {
    public static let name = "target"
    public var name: String { Self.name }

    public let subject: Subject
    public init(subject: Subject) { self.subject = subject }

    public var folder: String { "notebooks/\(subject.name)/maquette" }
    public var member: String { "\(folder)/\(subject.name).toml" }
    public var targetSpec: String { "\(folder)/target.spec" }
    public var stills: String { "notebooks/\(subject.name)/out/aim" }

    public func movie(_ view: String) -> String { "\(folder)/\(view).liven" }
    public func still(_ view: String) -> String { "\(stills)/\(view).png" }

    /// `target.spec`, read strictly.
    public struct Spec: Equatable {
        public var target = "", yardstick = "", origin = ""
        public var scale = 1.0

        public init(text: String, path: String) throws {
            var said: Set<String> = []
            for (number, raw) in text.components(separatedBy: "\n").enumerated() {
                let line = raw.trimmingCharacters(in: .whitespaces)
                if line.isEmpty || line.hasPrefix("#") { continue }
                let words = line.split(separator: " ").map(String.init)
                let place = "\(path):\(number + 1)"
                guard words.count == 2 else { throw PartsError("\(place): a line is `target <file>`, `yardstick <file>`, `origin <place>` or `scale <k>`") }
                guard said.insert(words[0]).inserted else { throw PartsError("\(place): a second `\(words[0])`") }
                switch words[0] {
                case "target": target = words[1]
                case "yardstick": yardstick = words[1]
                case "origin": origin = words[1]
                case "scale":
                    guard let k = Double(words[1]), k > 0 else { throw PartsError("\(place): `scale <k>`, above 0") }
                    scale = k
                default:
                    throw PartsError("\(place): a line is `target <file>`, `yardstick <file>`, `origin <place>` or `scale <k>`")
                }
            }
            for (name, value) in [("target", target), ("yardstick", yardstick), ("origin", origin)] where value.isEmpty {
                throw PartsError("\(path): wants a `\(name)` line")
            }
        }
    }

    public func spec() throws -> Spec {
        guard let text = try? String(contentsOfFile: targetSpec, encoding: .utf8) else { throw PartsError("no \(targetSpec)") }
        return try Spec(text: text, path: targetSpec)
    }

    /// A target's points, faces and named places, as its two files give them.
    public struct Target {
        public var points: [(index: Int, at: [Double])] = []
        public var faces: [[Int]] = []
        /// Each named place's point, by the target's own index.
        public var places: [(name: String, index: Int)] = []

        public init(points text: String, places placesText: String, path: String) throws {
            for line in text.components(separatedBy: "\n") {
                let words = line.split(separator: " ")
                if words.first == "v", words.count == 5, let n = Int(words[1]) {
                    let at = words[2...].compactMap { Double($0) }
                    guard at.count == 3 else { throw PartsError("\(path): cannot read `\(line)`") }
                    points.append((n, at))
                } else if words.first == "f" {
                    let corners = words.dropFirst().compactMap { Int($0) }
                    guard corners.count == words.count - 1, corners.count >= 3 else { throw PartsError("\(path): cannot read `\(line)`") }
                    faces.append(corners)
                }
            }
            guard !points.isEmpty, !faces.isEmpty else { throw PartsError("\(path): no points and faces; a target is written by `atlas targets`") }
            for line in placesText.components(separatedBy: "\n") {
                let words = line.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false)[0].split(separator: " ")
                // `place <name> <index> <x> <y> <z>`
                if words.first == "place", words.count == 6, let n = Int(words[2]) { places.append((String(words[1]), n)) }
            }
        }

        /// The cage block: every point of a face, named for its place where it is one and `v<index>` where it is not,
        /// moved to the member's frame, and every face.
        public func cage(origin: String, scale: Double, path: String) throws -> (lines: [String], points: Int, faces: Int, places: Int) {
            var named: [Int: String] = [:]
            for place in places {
                if let taken = named[place.index] { throw PartsError("\(path): the places `\(taken)` and `\(place.name)` are one point, \(place.index), and a cage point has one name") }
                named[place.index] = place.name
            }
            let at = Dictionary(uniqueKeysWithValues: points.map { ($0.index, $0.at) })
            guard let home = places.first(where: { $0.name == origin }), let zero = at[home.index] else {
                throw PartsError("\(path): no place `\(origin)` to be the member's origin; there are \(places.map(\.name).joined(separator: ", "))")
            }
            let used = Set(faces.flatMap { $0 })
            for face in faces { for corner in face where at[corner] == nil { throw PartsError("\(path): a face names the point \(corner), which the target does not give") } }
            func name(_ index: Int) -> String { named[index] ?? "v\(index)" }
            var lines = ["cage = { points = ["]
            for point in points where used.contains(point.index) {
                let p = zip(point.at, zero).map { ($0 - $1) * scale }
                lines.append(String(format: "  { name = \"%@\", at = [%.3f, %.3f, %.3f] },", name(point.index) as NSString, p[0], p[1], p[2]))
            }
            lines.append("], faces = [")
            for face in faces { lines.append("  [" + face.map { "\"\(name($0))\"" }.joined(separator: ", ") + "],") }
            lines.append("] }")
            return (lines, used.count, faces.count, named.keys.filter(used.contains).count)
        }
    }

    func target(_ spec: Spec) throws -> Target {
        guard let points = try? String(contentsOfFile: spec.target, encoding: .utf8) else { throw PartsError("no \(spec.target)") }
        let placesPath = (spec.target as NSString).deletingPathExtension + ".places"
        guard let places = try? String(contentsOfFile: placesPath, encoding: .utf8) else { throw PartsError("no \(placesPath), the target's named places") }
        return try Target(points: points, places: places, path: spec.target)
    }

    public func digestFiles() -> [String] {
        let named = (try? spec()).map { [$0.target, ($0.target as NSString).deletingPathExtension + ".places", $0.yardstick] } ?? []
        return [member, targetSpec] + named + subject.views.map(movie)
    }

    /// The target's faces: the surface's layout, which a change of where its points stand leaves as it was.
    public func construction() -> String {
        let text = (try? spec()).flatMap { try? String(contentsOfFile: $0.target, encoding: .utf8) } ?? ""
        let faces = text.components(separatedBy: "\n").filter { $0.hasPrefix("f ") }.joined(separator: "\n")
        return SHA256.hash(data: Data(faces.utf8)).prefix(4).map { String(format: "%02x", $0) }.joined()
    }

    public var constructionHint: String { "the target itself, in \(targetSpec): another target, or the atlas's region and places it is cut by" }

    public func nextRung() -> String? {
        let fm = FileManager.default
        guard fm.fileExists(atPath: targetSpec) else { return "write \(targetSpec) (parts/tools.md, \"The maquette\")." }
        guard let text = try? String(contentsOfFile: member, encoding: .utf8), text.contains(CageGrid.begin), text.contains(CageGrid.end) else {
            return "write the member \(member), with the two lines `\(CageGrid.begin)` and `\(CageGrid.end)` where its cage goes, then `just parts cage \(subject.name)`."
        }
        if !text.contains("], faces = [") { return "write the target into the member: `just parts cage \(subject.name)`." }
        if let spec = try? spec(), let written = fm.modified(member) {
            let newer = [targetSpec, spec.target].filter { fm.modified($0).map { $0 > written } ?? false }
            if !newer.isEmpty { return "write the cage again, since \(newer.joined(separator: ", ")) changed: `just parts cage \(subject.name)`." }
        }
        for view in subject.views where !fm.fileExists(atPath: movie(view)) {
            return "write the movie of the view `\(view)`, \(movie(view))."
        }
        if subject.views.isEmpty { return "declare the views in \(subject.spec), a `view <name>` line each." }
        if !staleStills().isEmpty { return "draw the stills and the judge sheet: `just parts sheet \(subject.name)`." }
        return nil
    }

    public func staleStills() -> [String] {
        let fm = FileManager.default
        return subject.views.filter { view in
            guard let drawn = fm.modified(still(view)) else { return true }
            return [member, movie(view)].contains { fm.modified($0).map { $0 > drawn } ?? false }
        }
    }

    public var commands: [String] { ["cage"] }

    public func run(_ command: String) throws -> [String] {
        guard command == "cage" else { throw PartsError("the method \(name) has no command `\(command)`") }
        let spec = try spec()
        guard let written = try? String(contentsOfFile: member, encoding: .utf8) else { throw PartsError("no \(member)") }
        let cage = try target(spec).cage(origin: spec.origin, scale: spec.scale, path: spec.target)
        let now = try ContourLists.written(member: written, memberPath: member, lists: cage.lines, begin: CageGrid.begin, end: CageGrid.end)
        if now != written { try now.write(toFile: member, atomically: true, encoding: .utf8) }
        return ["\(member): a cage of \(cage.points) points and \(cage.faces) faces, \(cage.places) of the points named places, from \(spec.target)"]
    }

    /// The spike's exam, built into `.build/fit/` when it is missing or older than its source.
    func exam() throws -> String {
        let source = "spikes/outside-in/tools/exam.swift", binary = ".build/fit/exam"
        let fm = FileManager.default
        guard fm.fileExists(atPath: source) else { throw PartsError("no \(source)") }
        if let built = fm.modified(binary), let written = fm.modified(source), built >= written { return binary }
        try fm.createDirectory(atPath: ".build/fit", withIntermediateDirectories: true)
        let said = try Self.run("/usr/bin/xcrun", ["swiftc", "-O", source, "-o", binary])
        guard said.status == 0 else { throw PartsError("\(source) does not build: \(said.output)") }
        return binary
    }

    static func run(_ binary: String, _ arguments: [String]) throws -> (status: Int32, output: String) {
        let process = Ground.process(binary, arguments)
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        try process.run()
        let said = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        return (process.terminationStatus, said)
    }

    /// The exam: the drawn surface against the target, and the yardstick's measures.
    public func check() throws -> MethodCheck {
        let spec = try spec()
        var report: [String] = []
        let stale = staleStills()
        for view in stale {
            report.append("FAIL \(still(view)) is missing or older than \(member) or \(movie(view)): draw it again with `just parts sheet \(subject.name)`")
        }
        let said = try Self.run(try exam(), ["score", member, spec.target, "--yardstick", spec.yardstick, "--liven", Liven.binary])
        report += said.output.components(separatedBy: "\n").filter { !$0.isEmpty }
        return MethodCheck(report: report, passed: said.status == 0 && stale.isEmpty, holding: holding())
    }

    public func holding() -> Holding {
        guard let spec = try? spec() else { return Holding(held: [], setAside: [], unchecked: subject.views) }
        return Holding(
            held: [
                "the drawn surface against \(spec.target), over its region and both ways, under the mark beside it",
                "the measures of \(spec.yardstick), each read on both from the named places, each under its mark",
            ],
            setAside: [], unchecked: [])
    }

    public let cannotCheck = [
        "whether the target is the right aim: the check holds the member to the target, which it is, so only the looks beside the photographs judge whether it reads as the real thing",
        "inside an opening's rim, the target's `open` points, where the exam reads nothing",
        "anything the target does not have: a crease, a real opening's inside, skin",
        "the surface outside the target's region, its margin, which is drawn and not held",
    ]

    @discardableResult public func drawOverlays() -> [String] { [] }

    public func rawShowing() -> [String] {
        var out: [String] = []
        let drawn = subject.views.filter { FileManager.default.fileExists(atPath: still($0)) }
        out.append("the stills, a view each: " + drawn.map(still).joined(separator: ", "))
        if let spec = try? spec() { out.append("the form is the target \(spec.target) itself, its points and faces the member's cage") }
        out.append("coordinates typed by eye: none")
        out.append("what the check cannot hold: " + cannotCheck.joined(separator: "; "))
        return out
    }
}
