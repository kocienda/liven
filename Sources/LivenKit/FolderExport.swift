import Foundation

/// Every scene of a folder written in one go: a movie, the frames, or the named stills of each.
///
/// Making one reads the folder and each scene in it, so before anything is written it can say which files are
/// scenes, what each will be written as, which of those names are already taken (`existing`), and which files were
/// passed over or could not be read. `run` then writes them.
///
/// - **Which files:** every `.toml` and `.json` directly in the folder that reads as a scene, by name. Folders
///   within it are not entered, so `props/` is passed over. A file that is no scene (a style, a cast member with
///   `[params]`, a `.bind.json`, a file that does not parse) is listed in `skipped` with why.
/// - **Names:** `<scene>.mov` or `<scene>.mp4` for a movie, a folder `<scene>/` of `frame-0000.png` onward for the
///   frames, `<scene> <still>.png` for each still. A scene of one frame asked for a movie or for frames is written
///   as `<scene>.png`. A scene with no stills asked for stills has nothing to write and is listed in `skipped`.
/// - **Strictness:** each scene is drawn as `liven render` draws it, not leniently, so one that needs a cell no
///   bindings give fails where an editor would draw a stand-in.
/// - **Failures:** a scene that cannot be read or written is noted in `failed` in the engine's words, and the rest
///   go on.
/// - **Replacing:** what is already there under a name is replaced; a `<scene>/` folder is emptied first, so no
///   frame of a longer earlier export is left in it. `existing` lists those names for a caller that asks first.
/// - **Stopping:** when `progress` answers false the file under way is removed, the scenes already finished are
///   kept, since each is whole, and the rest are not started.
public struct FolderExport {
    /// What is written for each scene.
    public enum What: Equatable {
        case movie(MovieFormat)
        case frames
        /// Every still of `[stills]`, at a size, with the ground or without.
        case stills(size: StillSize, ground: Bool)
    }

    /// How each scene is read: what `loadDrawing` takes.
    public struct Reading {
        /// A style to draw every scene in, whatever each names.
        public var style: String?
        /// Where `<name>.toml` styles are.
        public var styles: URL?
        /// Where cast members are; with none, `props/` beside the scenes.
        public var props: URL?
        /// A library's moves, looked in after `moves/` beside each scene.
        public var moves: URL?
        /// A library's fonts, looked in after `fonts/` beside each scene.
        public var fonts: URL?
        /// A library's behaviors, looked in after `behaviors/` beside each scene.
        public var behaviors: URL?
        /// A library's shared `bingo/` programs, read after `bingo/` beside each scene.
        public var bingo: URL?
        /// The bindings of a scene. With none given, the file `<scene>.bind.json` beside it where there is one.
        public var bindings: (URL) throws -> Bindings
        /// Data handed to every scene, name by name; a scene that holds no such name is passed over, not refused.
        public var data: GivenData

        public init(style: String? = nil, styles: URL? = nil, props: URL? = nil, moves: URL? = nil, fonts: URL? = nil, behaviors: URL? = nil, bingo: URL? = nil, bindings: ((URL) throws -> Bindings)? = nil, data: GivenData = GivenData()) {
            self.style = style
            self.styles = styles
            self.props = props
            self.moves = moves
            self.fonts = fonts
            self.behaviors = behaviors
            self.bingo = bingo
            self.bindings = bindings ?? FolderExport.bindingsBeside
            self.data = GivenData(files: data.files, forAll: true)
        }
    }

    /// A file and what is said of it.
    public struct Note: Equatable {
        public let file: URL
        public let why: String
    }

    /// One scene and what it is written as.
    public struct Job {
        public let scene: URL
        /// The files and folders it writes, in `out`.
        public let outputs: [URL]
        let drawing: Drawing
        let stills: [SceneSchedule.Still]

        /// How many hidden things its pictures leave out.
        public var hidden: Int { (drawing as? Scene)?.schedule.hiddenCount ?? 0 }
    }

    /// What a run wrote.
    public struct Written: Equatable {
        public let scene: URL
        public let files: [URL]
    }

    public struct Result {
        public var written: [Written] = []
        public var skipped: [Note] = []
        public var failed: [Note] = []
        /// True when `progress` stopped the run; `unstarted` are the scenes it never reached.
        public var canceled = false
        public var unstarted: [URL] = []

        /// The result as lines a person reads: one per file written, passed over and failed, then the count.
        public var lines: [String] {
            var out: [String] = []
            for w in written { for f in w.files { out.append("wrote \(f.lastPathComponent)\(f.hasDirectoryPath ? "/" : "")") } }
            for s in skipped { out.append("skipped \(s.file.lastPathComponent): \(s.why)") }
            for f in failed { out.append("failed \(f.file.lastPathComponent): \(f.why)") }
            for u in unstarted { out.append("stopped before \(u.lastPathComponent)") }
            func count(_ n: Int, _ what: String) -> String { "\(n) \(what)" }
            var total = [count(written.count, written.count == 1 ? "scene written" : "scenes written")]
            if !skipped.isEmpty { total.append(count(skipped.count, "skipped")) }
            if !failed.isEmpty { total.append(count(failed.count, "failed")) }
            if canceled { total.append("stopped") }
            out.append(total.joined(separator: ", "))
            return out
        }
    }

    /// Where a run is: the scene under way, its place among the scenes to write, and its frames or stills so far.
    public struct Progress {
        public let scene: URL
        public let index: Int, count: Int
        public let done: Int, total: Int
    }

    public let folder: URL
    public let out: URL
    public let what: What
    /// The scenes to write, by name.
    public let jobs: [Job]
    /// The files passed over, each with why.
    public let skipped: [Note]
    /// The scenes that could not be read, each in the engine's words.
    public let failed: [Note]

    /// The names in `out` this would write that are already there.
    public var existing: [URL] {
        jobs.flatMap(\.outputs).filter { FileManager.default.fileExists(atPath: $0.path) }
    }

    /// Reads `folder` and every scene in it; nothing is written. It throws only where the folder cannot be listed.
    public init(folder: URL, out: URL, what: What, reading: Reading = Reading()) throws {
        self.folder = folder
        self.out = out
        self.what = what
        var jobs: [Job] = [], skipped: [Note] = [], failed: [Note] = []
        var taken: [String: URL] = [:]
        let fm = FileManager.default
        // Each file under the folder as the caller spelled it, which a listing by URL does not keep (`/private/var`).
        let files = try fm.contentsOfDirectory(atPath: folder.path)
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
            .map { folder.appendingPathComponent($0) }
            .filter { file in
                var isFolder: ObjCBool = false
                return SceneFiles.extensions.contains(file.pathExtension.lowercased()) && fm.fileExists(atPath: file.path, isDirectory: &isFolder) && !isFolder.boolValue
            }
        for file in files {
            if let why = FolderExport.notAScene(file) {
                skipped.append(Note(file: file, why: why))
                continue
            }
            let name = file.deletingPathExtension().lastPathComponent
            do {
                let drawing = try loadDrawing(scene: file, style: reading.style, styles: reading.styles, props: reading.props, moves: reading.moves, fonts: reading.fonts, behaviors: reading.behaviors, bingo: reading.bingo, bindings: try reading.bindings(file), data: reading.data, lenient: false)
                var outputs: [URL] = []
                var stills: [SceneSchedule.Still] = []
                switch what {
                case .movie(let format):
                    outputs = [out.appendingPathComponent(drawing.frames > 1 ? "\(name).\(format.fileExtension)" : "\(name).png")]
                case .frames:
                    outputs = [drawing.frames > 1 ? out.appendingPathComponent(name, isDirectory: true) : out.appendingPathComponent("\(name).png")]
                case .stills(let size, _):
                    stills = (drawing as? Scene)?.schedule.stills ?? []
                    if stills.isEmpty {
                        skipped.append(Note(file: file, why: "the movie has no stills"))
                        continue
                    }
                    _ = try drawing.scale(for: size)
                    outputs = stills.map { out.appendingPathComponent("\(name) \($0.name).png") }
                }
                // `a.toml` and `a.json` would be written under one name: the first keeps it.
                if let other = outputs.compactMap({ taken[$0.lastPathComponent] }).first {
                    failed.append(Note(file: file, why: "it would be written as \(outputs[0].lastPathComponent), which \(other.lastPathComponent) is"))
                    continue
                }
                for o in outputs { taken[o.lastPathComponent] = file }
                jobs.append(Job(scene: file, outputs: outputs, drawing: drawing, stills: stills))
            } catch {
                failed.append(Note(file: file, why: "\(error)"))
            }
        }
        self.jobs = jobs
        self.skipped = skipped
        self.failed = failed
    }

    /// Writes every scene. `progress`, when given, is told after each frame or still, and stops the run by
    /// answering false.
    public func run(progress: ((Progress) -> Bool)? = nil) -> Result {
        var result = Result(skipped: skipped, failed: failed)
        let fm = FileManager.default
        do {
            try fm.createDirectory(at: out, withIntermediateDirectories: true)
        } catch {
            result.failed += jobs.map { Note(file: $0.scene, why: "cannot make \(out.path): \(error.localizedDescription)") }
            result.failed.sort { $0.file.lastPathComponent.localizedStandardCompare($1.file.lastPathComponent) == .orderedAscending }
            return result
        }
        for (i, job) in jobs.enumerated() {
            let told: WriteProgress? = progress.map { progress in { done, total in progress(Progress(scene: job.scene, index: i, count: jobs.count, done: done, total: total)) } }
            do {
                try FolderExport.write(job, what: what, progress: told)
                result.written.append(Written(scene: job.scene, files: job.outputs))
            } catch is CancellationError {
                result.canceled = true
                result.unstarted = jobs[i...].map(\.scene)
                break
            } catch {
                for o in job.outputs { try? fm.removeItem(at: o) }
                result.failed.append(Note(file: job.scene, why: "\(error)"))
            }
        }
        result.failed.sort { $0.file.lastPathComponent.localizedStandardCompare($1.file.lastPathComponent) == .orderedAscending }
        return result
    }

    /// One scene's files. Stopped, it leaves none of them.
    private static func write(_ job: Job, what: What, progress: WriteProgress?) throws {
        let fm = FileManager.default
        let drawing = job.drawing
        func stopped() throws -> Never {
            for o in job.outputs { try? fm.removeItem(at: o) }
            throw CancellationError()
        }
        switch what {
        case .stills(let size, let ground):
            let scale = try drawing.scale(for: size)
            for (k, still) in job.stills.enumerated() {
                try autoreleasepool { try drawing.writeFrame(at: still.time, scale: scale, ground: ground, to: job.outputs[k]) }
                if let progress, !progress(k + 1, job.stills.count) { try stopped() }
            }
        case .movie, .frames:
            let url = job.outputs[0]
            try? fm.removeItem(at: url)
            if drawing.frames <= 1 {
                try drawing.writeFrame(at: 0, to: url)
                if let progress, !progress(1, 1) { try stopped() }
            } else if case .movie(let format) = what {
                try writeMovie(drawing, to: url, format: format, progress: progress)
            } else {
                try writeFrames(drawing, to: url, progress: progress)
            }
        }
    }

    /// Why a `.toml` or `.json` file is no scene, or nil for one that is: it parses, is not a `.bind.json`, has no
    /// `[params]`, and says at least one of `size`, `shape`, `choreography` and `refer`, whose file may give its
    /// size. A cast member of bare `[[shape]]` entries is a scene by this, which it also is. A `.data.json` is a scene's
    /// data, a `.words.json` its narration, and a `.json` that is an array is data.
    public static func notAScene(_ file: URL) -> String? {
        if file.lastPathComponent.hasSuffix(".bind.json") { return "it is a movie's bindings" }
        if file.lastPathComponent.lowercased().hasSuffix(".data.json") { return "it is a movie's data" }
        if file.lastPathComponent.lowercased().hasSuffix(".words.json") { return "it is a movie's words" }
        if file.pathExtension.lowercased() == "json", let bytes = FileManager.default.contents(atPath: file.path), (try? JSONSerialization.jsonObject(with: bytes)) is [Any] { return "it is data" }
        let values: [String: Any]
        do {
            values = try sceneValues(try String(contentsOf: file, encoding: .utf8), at: file)
        } catch {
            return "it does not read: \(error is LivenError ? "\(error)" : error.localizedDescription)"
        }
        if values["params"] != nil { return "it is a cast member" }
        if values["size"] == nil, values["shape"] == nil, values["choreography"] == nil, values["refer"] == nil { return "it is not a movie: it has no `size` and no shapes" }
        return nil
    }

    /// The bindings in `<scene>.bind.json` beside a scene, where there is such a file; otherwise none.
    public static func bindingsBeside(_ scene: URL) throws -> Bindings {
        let file = bindingsFile(for: scene)
        return FileManager.default.fileExists(atPath: file.path) ? try Bindings(json: file) : Bindings()
    }

    /// Where a scene's bindings are: `<scene>.bind.json` beside it, whether or not there is a file there yet. The
    /// one rule the command and the app both find a scene's bindings by.
    public static func bindingsFile(for scene: URL) -> URL {
        scene.deletingPathExtension().appendingPathExtension("bind.json")
    }

    /// Where a scene's data beside it is: `<scene>.data.json`, whether or not there is a file there yet. The engine
    /// reads it wherever the scene is drawn.
    public static func dataFile(for scene: URL) -> URL {
        scene.deletingPathExtension().appendingPathExtension("data.json")
    }

    /// Where a scene's words are: `<scene>.words.json` beside it, whether or not there is a file there yet. The
    /// engine reads it only for a scene with a beat that quotes the narration.
    public static func wordsFile(for scene: URL) -> URL {
        scene.deletingPathExtension().appendingPathExtension("words.json")
    }
}
