// Export Folder…: every scene of a folder written in one go, and the movie format Export Movie… and the batch
// share. The walk is the engine's `FolderExport`, which `liven export` calls too; what is here is how the app makes
// one (with the library's styles, and each scene's bindings beside it as the command finds them), the choices it
// offers and keeps, the one question it asks before replacing files, and what its sheet says as the run goes.

import Foundation
import LivenKit

public enum BatchExport {
    /// What is written for each scene, as the panel's pop-up offers it: a movie in each format, the frames, the
    /// stills.
    public enum Kind: Equatable, CaseIterable {
        case movie(MovieFormat), frames, stills

        public static var allCases: [Kind] { MovieFormat.allCases.map(Kind.movie) + [.frames, .stills] }

        public var title: String {
            switch self {
            case .movie(let format): return "Movie: \(format.title)"
            case .frames: return "Frames"
            case .stills: return "Stills"
            }
        }

        /// What the sheet counts under its bar.
        public var noun: String { self == .stills ? "still" : "frame" }
    }

    /// The size a batch's stills are written at. A custom size with no side typed is each scene's own, since the
    /// scenes of a folder need not be one size.
    public static func stillSize(_ options: Exporting.Options) -> StillSize {
        switch options.size {
        case .one: return .scale(1)
        case .two: return .scale(2)
        case .custom:
            guard let pixels = options.pixels else { return .scale(1) }
            return options.side == .width ? .width(pixels) : .height(pixels)
        }
    }

    /// The size as the panel says it, where there is no one frame to give pixels for.
    public static func label(_ options: Exporting.Options) -> String {
        switch stillSize(options) {
        case .scale(let n): return n == 1 ? "each scene at its own size" : "each scene at \(Int(n)) times its size"
        case .width(let px): return "each scene \(px) pixels wide"
        case .height(let px): return "each scene \(px) pixels high"
        }
    }

    /// What the engine's walk is asked for.
    public static func what(_ kind: Kind, _ options: Exporting.Options) -> FolderExport.What {
        switch kind {
        case .movie(let format): return .movie(format)
        case .frames: return .frames
        case .stills: return .stills(size: stillSize(options), ground: options.ground)
        }
    }

    /// The walk over `folder` as the app makes it: each scene drawn strictly, with the styles every window looks
    /// up and the `<scene>.bind.json` beside it, the engine's own rule, so the app and `liven export` read the same
    /// bindings by construction. Nothing is written until it is run.
    public static func walk(_ folder: URL, out: URL, kind: Kind, options: Exporting.Options, settings: Settings) throws -> FolderExport {
        try FolderExport(folder: folder, out: out, what: what(kind, options), reading: FolderExport.Reading(styles: settings.stylesFolder, moves: settings.library?.folder(.moves), fonts: settings.library?.folder(.fonts), behaviors: settings.library?.folder(.behaviors), bingo: settings.library?.folder(.bingo)))
    }

    /// The one question asked before a run replaces what is there, or nil with nothing to replace.
    public static func question(_ export: FolderExport) -> (message: String, detail: String)? {
        let existing = export.existing
        guard !existing.isEmpty else { return nil }
        let folders = existing.filter(\.hasDirectoryPath).count, files = existing.count - folders
        func count(_ n: Int, _ one: String) -> String? { n == 0 ? nil : n == 1 ? "1 \(one)" : "\(n) \(one)s" }
        let what = [count(files, "file"), count(folders, "folder")].compactMap { $0 }.joined(separator: " and ")
        let names = existing.prefix(12).map { $0.lastPathComponent + ($0.hasDirectoryPath ? "/" : "") }
        let more = existing.count > names.count ? ["and \(existing.count - names.count) more"] : []
        return ("Replace \(what) in “\(export.out.lastPathComponent)”?",
                "\(existing.count == 1 ? "It is" : "They are") there already under the names this export writes:\n" + (names + more).joined(separator: "\n"))
    }

    /// The sheet's heading while a scene is written: its file, and its place among the scenes.
    public static func heading(_ progress: FolderExport.Progress) -> String {
        "Exporting \(progress.scene.lastPathComponent) (\(progress.index + 1) of \(progress.count))"
    }

    /// The report's heading: the count the result's lines end in.
    public static func summary(_ result: FolderExport.Result) -> String {
        let last = result.lines.last ?? ""
        return last.prefix(1).uppercased() + last.dropFirst()
    }

    /// The report's lines under its heading: each file written, passed over and failed.
    public static func report(_ result: FolderExport.Result) -> [String] { Array(result.lines.dropLast()) }
}

public extension Settings {
    private static var movieKey: String { "MovieFormat" }
    private static var batchKey: String { "ExportFolderKind" }

    /// The format the last movie was exported in, for the next: ProRes 4444 until one is.
    var movieFormat: MovieFormat {
        get { defaults.string(forKey: Self.movieKey).flatMap(MovieFormat.init(rawValue:)) ?? .prores }
        nonmutating set { defaults.set(newValue.rawValue, forKey: Self.movieKey) }
    }

    /// What the last Export Folder… wrote, for the next: a movie in `movieFormat` until one is.
    var batchKind: BatchExport.Kind {
        get {
            switch defaults.string(forKey: Self.batchKey) {
            case "frames": return .frames
            case "stills": return .stills
            default: return .movie(movieFormat)
            }
        }
        nonmutating set {
            switch newValue {
            case .movie(let format):
                movieFormat = format
                defaults.set("movie", forKey: Self.batchKey)
            case .frames: defaults.set("frames", forKey: Self.batchKey)
            case .stills: defaults.set("stills", forKey: Self.batchKey)
            }
        }
    }
}
