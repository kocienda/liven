import Foundation

extension Upgrade {
    /// What `liven upgrade` did with the files and folders it was given: a line for each file that needed or refused
    /// anything, in the order looked at, and the counts its summary says.
    public struct Run: Equatable {
        public var lines: [String] = []
        public var upgraded = 0
        public var refused = 0
        public var current = 0

        /// The line the run ends on.
        public var summary: String { "\(upgraded) files upgraded, \(refused) refused, \(current) already current" }

        /// The command's exit status: 1 where any file was refused.
        public var status: Int32 { refused > 0 ? 1 : 0 }
    }

    /// The folders a walk never enters.
    static let skipped: Set<String> = [".build", ".git", ".tug"]

    /// Upgrades each `.liven` and `.toml` file named in `paths` or found under a folder named there, each written
    /// over the bytes it was read from, and looks at each `.json` file, which is never written: one that holds an
    /// old key is drawn upgraded as it is read, and says so. With `dryRun` nothing is written. Each path is printed
    /// as it was given, a file under a folder as the folder's path and its own below it.
    public static func run(_ paths: [String], dryRun: Bool = false) -> Run {
        var run = Run()
        let files = FileManager.default
        for path in paths {
            var isFolder: ObjCBool = false
            guard files.fileExists(atPath: path, isDirectory: &isFolder) else {
                run.lines.append("\(path): refused: no such file or folder")
                run.refused += 1
                continue
            }
            if isFolder.boolValue {
                for below in found(under: path) { look(at: (path as NSString).appendingPathComponent(below), dryRun: dryRun, &run) }
            } else if ["liven", "toml", "json"].contains((path as NSString).pathExtension) {
                look(at: path, dryRun: dryRun, &run)
            } else {
                run.lines.append("\(path): refused: not a .liven, .toml or .json file")
                run.refused += 1
            }
        }
        return run
    }

    /// The `.liven`, `.toml` and `.json` files under `folder`, as paths below it, sorted, less those in a folder
    /// the walk skips.
    static func found(under folder: String) -> [String] {
        guard let walk = FileManager.default.enumerator(atPath: folder) else { return [] }
        var out: [String] = []
        while let below = walk.nextObject() as? String {
            let name = (below as NSString).lastPathComponent
            if skipped.contains(name) {
                walk.skipDescendants()
                continue
            }
            if ["liven", "toml", "json"].contains((name as NSString).pathExtension) { out.append(below) }
        }
        return out.sorted()
    }

    private static func look(at path: String, dryRun: Bool, _ run: inout Run) {
        let url = URL(fileURLWithPath: path)
        var isFolder: ObjCBool = false
        if FileManager.default.fileExists(atPath: path, isDirectory: &isFolder), isFolder.boolValue { return }
        if url.pathExtension == "json" {
            // Many `.json` files beside a scene are not scenes; only one that is an object holding an old key, or
            // a mix, has anything said of it.
            guard let data = try? Data(contentsOf: url),
                  let values = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return }
            do {
                if try !report(values).isEmpty {
                    run.lines.append("\(path): upgraded as it is read; a .json file is not rewritten")
                    run.upgraded += 1
                }
            } catch {
                run.lines.append("\(path): refused: \(error)")
                run.refused += 1
            }
            return
        }
        do {
            var (file, report) = try SceneFile.upgraded(contentsOf: url)
            if report.isEmpty {
                run.current += 1
                return
            }
            if !dryRun { try file.save() }
            run.lines.append("\(path): \(dryRun ? "would rename " : "")\(renames(report))")
            run.upgraded += 1
        } catch {
            run.lines.append("\(path): refused: \(error)")
            run.refused += 1
        }
    }

    /// What a report renamed, as `prop → cast-member ×3`, one part for each old key in the order first met.
    static func renames(_ report: Report) -> String {
        var order: [String] = [], counts: [String: (new: String, count: Int)] = [:]
        for r in report.renamed {
            if counts[r.old] == nil { order.append(r.old) }
            counts[r.old, default: (r.new, 0)].count += 1
        }
        return order.map { "\($0) → \(counts[$0]!.new) ×\(counts[$0]!.count)" }.joined(separator: ", ")
    }
}
