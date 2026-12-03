// The set of files an import is given, resolved before anything lands: a folder is its files, to any depth, less hidden
// files and those Liven writes; and of two files that would both be the narration's take, or both its script, one is
// kept and the other left out, with the reason said. A sound file is kept over a video, since its sound is the whole of
// it, and of two of a kind the longer is kept.
import Foundation
import LivenKit

public enum ImportSet {
    /// One file of the set, sorted: what it is, how long it runs (a take's seconds, a script's characters), and
    /// whether it has a picture.
    public struct File: Equatable, Sendable {
        public var url: URL
        public var kind: Importing.Kind
        public var length: Double
        public var video: Bool

        public init(url: URL, kind: Importing.Kind, length: Double = 0, video: Bool = false) {
            self.url = url
            self.kind = kind
            self.length = length
            self.video = video
        }
    }

    /// A file left out of the set, and the file kept in its place.
    public struct LeftOut: Equatable, Sendable {
        public var name: String
        public var kept: String
        public var role: String
        public var why: String
    }

    /// The set as it lands: the files kept, in the order given, and those left out.
    public struct Resolved: Equatable, Sendable {
        public var files: [File]
        public var leftOut: [LeftOut]
    }

    /// The files of `urls`, each folder walked to any depth for its files, sorted by path, less hidden files and the
    /// files Liven writes; a file is kept as given.
    public static func expand(_ urls: [URL]) -> [URL] {
        var out: [URL] = []
        for url in urls {
            var folder: ObjCBool = false
            guard FileManager.default.fileExists(atPath: url.path, isDirectory: &folder), folder.boolValue else {
                out.append(url)
                continue
            }
            let keys: [URLResourceKey] = [.isRegularFileKey]
            let walk = FileManager.default.enumerator(at: url, includingPropertiesForKeys: keys,
                                                      options: [.skipsHiddenFiles, .skipsPackageDescendants])
            var found: [URL] = []
            while let file = walk?.nextObject() as? URL {
                guard (try? file.resourceValues(forKeys: Set(keys)).isRegularFile) == true, !isLivenWritten(file) else { continue }
                found.append(file)
            }
            out += found.sorted { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
        }
        return out
    }

    /// A file Liven writes beside a movie: a movie, a cast member's or a style's `.toml`, a JSON file (words, data,
    /// bindings), a script or treatment it named, or a storyboard sheet.
    static func isLivenWritten(_ url: URL) -> Bool {
        let name = url.lastPathComponent.lowercased()
        if ["toml", "json", SceneFiles.own].contains(url.pathExtension.lowercased()) { return true }
        return [".script.md", ".treatment.md", ".storyboard.png"].contains { name.hasSuffix($0) }
    }

    /// The set with one take and one script at most: of two takes a sound file over a video and else the longer, of
    /// two scripts the longer, the first given on a tie.
    public static func resolve(_ files: [File]) -> Resolved {
        var kept = files
        var leftOut: [LeftOut] = []
        for (kind, role) in [(Importing.Kind.take, "take"), (.script, "script")] {
            let all = kept.filter { $0.kind == kind }
            guard all.count > 1 else { continue }
            var best = all[0]
            for file in all.dropFirst() where better(file, than: best) { best = file }
            for file in all where file.url != best.url {
                let why = file.video && !best.video ? "a sound file is kept over a video" : "it is the longer"
                leftOut.append(LeftOut(name: file.url.lastPathComponent, kept: best.url.lastPathComponent, role: role, why: why))
            }
            kept.removeAll { $0.kind == kind && $0.url != best.url }
        }
        return Resolved(files: kept, leftOut: leftOut)
    }

    static func better(_ file: File, than best: File) -> Bool {
        if file.video != best.video { return !file.video }
        return file.length > best.length
    }

    /// What the bar says of the files left out: one sentence each.
    public static func report(_ leftOut: [LeftOut]) -> String {
        leftOut.map { "Left out `\($0.name)`: `\($0.kept)` is the \($0.role), since \($0.why)." }.joined(separator: " ")
    }
}
