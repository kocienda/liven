import CryptoKit
import Foundation

/// The `cage-grid` method: an aim made as one cage whose points read Measure's traced contours, carried over as it
/// stands from the nose's maquette. Its tracked files are in `notebooks/<subject>/maquette/`: the member, its
/// `contours.spec` (which curves become which lists), its `cage.spec` (the grid of rows), its `views.spec` (where a
/// contour falls on each still and which curves the model shows as an edge), the list of statements, and one movie a
/// declared view, which the tool draws into `notebooks/<subject>/out/aim/` (`Sheets.drawAim`).
public struct CageGridMethod: AimMethod {
    public static let name = "cage-grid"
    public var name: String { Self.name }

    public let subject: Subject
    public init(subject: Subject) { self.subject = subject }

    public var folder: String { "notebooks/\(subject.name)/maquette" }
    public var member: String { "\(folder)/\(subject.name).toml" }
    public var contoursSpec: String { "\(folder)/contours.spec" }
    public var cageSpec: String { "\(folder)/cage.spec" }
    public var viewsSpec: String { "\(folder)/views.spec" }
    public var stills: String { "notebooks/\(subject.name)/out/aim" }
    /// Traced contours, read from the subject's.
    public var contours: String { subject.contours }
    /// What the check writes beside its record.
    public var scratch: String { subject.scratch }

    /// A declared view's movie, which the tool draws into its still.
    public func movie(_ view: String) -> String { "\(folder)/\(view).liven" }
    public func still(_ view: String) -> String { "\(stills)/\(view).png" }

    public func digestFiles() -> [String] {
        [member, contoursSpec, cageSpec, viewsSpec] + subject.views.map(movie)
    }

    /// The cage's grid and holes, less every number in it. Two maquettes of one construction differ only in where
    /// their points stand, which is what a mend changes.
    public func construction() -> String {
        let spec = (try? String(contentsOfFile: cageSpec, encoding: .utf8)) ?? ""
        var shape: [String] = []
        for raw in spec.components(separatedBy: "\n") {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("row ") { shape.append("row \(line.components(separatedBy: "|").count)") }
            if line.hasPrefix("hole ") { shape.append(line) }
        }
        let digest = SHA256.hash(data: Data(shape.joined(separator: "\n").utf8))
        return digest.prefix(4).map { String(format: "%02x", $0) }.joined()
    }

    public var constructionHint: String { "the cage's grid or its holes, in \(cageSpec)" }

    public func nextRung() -> String? {
        let fm = FileManager.default
        for path in [contoursSpec, cageSpec, viewsSpec, member] where !fm.fileExists(atPath: path) {
            return "write \(path) (parts/tools.md, \"The maquette\"), then `just parts lists \(subject.name)` and `just parts cage \(subject.name)`."
        }
        for view in subject.views where !fm.fileExists(atPath: movie(view)) {
            return "write the movie of the view `\(view)`, \(movie(view))."
        }
        if subject.views.isEmpty { return "declare the views in \(subject.spec), a `view <name>` line each." }
        if !staleStills().isEmpty { return "draw the stills and the judge sheet: `just parts sheet \(subject.name)`." }
        return nil
    }

    /// The declared views whose still is missing, or older than the member or the view's own movie.
    public func staleStills() -> [String] {
        let fm = FileManager.default
        return subject.views.filter { view in
            guard let drawn = fm.modified(still(view)) else { return true }
            return [member, movie(view)].contains { fm.modified($0).map { $0 > drawn } ?? false }
        }
    }

    public var commands: [String] { ["lists", "cage"] }

    public func run(_ command: String) throws -> [String] {
        guard let written = try? String(contentsOfFile: member, encoding: .utf8) else { throw PartsError("no \(member)") }
        switch command {
        case "lists":
            guard let spec = try? String(contentsOfFile: contoursSpec, encoding: .utf8) else { throw PartsError("no \(contoursSpec)") }
            let lists = try ContourLists.lines(spec: spec, specPath: contoursSpec, contoursFolder: contours)
            let now = try ContourLists.written(member: written, memberPath: member, lists: lists)
            if now != written { try now.write(toFile: member, atomically: true, encoding: .utf8) }
            return ["\(member): \(lists.count / 2) lists from \(contoursSpec)"]
        case "cage":
            guard let spec = try? String(contentsOfFile: cageSpec, encoding: .utf8) else { throw PartsError("no \(cageSpec)") }
            let grid = try CageGrid(spec: spec, specPath: cageSpec)
            let now = try ContourLists.written(
                member: written, memberPath: member, lists: grid.lines(), begin: CageGrid.begin, end: CageGrid.end)
            if now != written { try now.write(toFile: member, atomically: true, encoding: .utf8) }
            return ["\(member): a cage of \(grid.pointCount) points and \(grid.faceCount) faces from \(cageSpec)"]
        default:
            throw PartsError("the method \(name) has no command `\(command)`")
        }
    }

    public func check() throws -> MethodCheck {
        let check = try ContourCheck(method: self)
        return MethodCheck(report: check.report(), passed: check.passed, holding: holding())
    }

    /// What the check holds: each traced curve a contour list reads, and each curve laid on a view's still as an
    /// edge; what `contours.spec` sets aside; and the declared views with no `edge` line, whose shape is not checked.
    public func holding() -> Holding {
        var held: [String] = []
        let spec = (try? String(contentsOfFile: contoursSpec, encoding: .utf8)) ?? ""
        for (number, raw) in spec.components(separatedBy: "\n").enumerated() {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") || line.hasPrefix("unused ") { continue }
            guard let list = try? ListSpec(line: line, place: "\(contoursSpec):\(number + 1)") else { continue }
            switch list.form {
            case .raw(let curve): held.append("\(list.view) \(curve), read by the list `\(list.name)`")
            case .by(_, _, _, _, let curves): held += curves.map { "\(list.view) \($0), read by the list `\(list.name)`" }
            }
        }
        var edged: Set<String> = []
        let views = (try? String(contentsOfFile: viewsSpec, encoding: .utf8)) ?? ""
        for raw in views.components(separatedBy: "\n") {
            let words = raw.split(separator: " ").map(String.init)
            guard words.first == "edge", words.count >= 3 else { continue }
            edged.insert(words[1])
            held += words[2...].map { "\(words[1]) \($0), laid on its still as an edge" }
        }
        return Holding(
            held: held,
            setAside: setAside().map { "\($0.view) \($0.curve): \($0.why)" },
            unchecked: subject.views.filter { !edged.contains($0) })
    }

    public let cannotCheck = [
        "a traced curve that is neither an outline nor a hole in its view: only `edge` curves are laid over the still, so most of a part set in a larger surface is not held to its trace",
        "a coordinate no contour list reads: a point typed by eye, and every depth the views do not trace",
        "a view with no `edge` line: its shape is not checked at all",
        "proportion within a fifth: each axis's unit is fitted on its own, so a model a fifth too wide one way still fits",
        "a curve set aside with `unused`: it is held to nothing, and the check counts it as set aside rather than held",
    ]
}
