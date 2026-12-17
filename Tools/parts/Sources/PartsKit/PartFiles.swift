import CryptoKit
import Foundation

/// Where the chain keeps a part's files, from the checkout's root. Every command reads its paths from here, so a
/// page never has to say one.
public struct PartFiles {
    public var part: String
    public init(part: String) { self.part = part }

    /// The baton.
    public var baton: String { "parts/\(part).md" }
    /// The maquette's folder, tracked.
    public var folder: String { "notebooks/\(part)/maquette" }
    public var member: String { "\(folder)/\(part).toml" }
    public var contoursSpec: String { "\(folder)/contours.spec" }
    public var cageSpec: String { "\(folder)/cage.spec" }
    public var viewsSpec: String { "\(folder)/views.spec" }
    /// The statements a look answers, one a line.
    public var list: String { "\(folder)/list.txt" }
    /// Measure's traced contours, a file a view.
    public var contours: String { "scratch/\(part)/contours" }
    /// The maquette's stills, a file a view, written by the folder's `draw.sh`.
    public var stills: String { "notebooks/\(part)/out/aim" }
    /// What the commands write for themselves.
    public var scratch: String { "scratch/\(part)/out/aim" }
    public var checkRecord: String { "\(scratch)/check.txt" }
    public var looks: String { "\(scratch)/looks.txt" }

    /// A digest of the maquette as written: its member and its specs. A check or a look is of one digest, and
    /// stands only while the files still give it.
    public func digest() -> String {
        var hash = SHA256()
        for path in [member, contoursSpec, cageSpec, viewsSpec] {
            hash.update(data: Data(path.utf8))
            hash.update(data: FileManager.default.contents(atPath: path) ?? Data())
        }
        return hash.finalize().prefix(6).map { String(format: "%02x", $0) }.joined()
    }

    /// A digest of the construction alone: the cage's grid and holes, less every number in it. Two maquettes of one
    /// construction differ only in where their points stand, which is what a mend changes.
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

    /// Whether the last check passed, and was of the maquette as it stands.
    public func checkStands() -> Bool {
        guard let record = try? String(contentsOfFile: checkRecord, encoding: .utf8) else { return false }
        return record.components(separatedBy: "\n").first == "pass \(digest())"
    }
}
