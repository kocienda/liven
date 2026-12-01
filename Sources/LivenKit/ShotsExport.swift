import Foundation

/// A breakdown exported for an editor, as `liven export-shots` and the app's Export Shots… both write it: into one
/// folder, a movie for each shot Liven draws (`ShotExport`), the shot list (`ShotList`) and the animatic
/// (`Animatic`), each of which can be left out, and the one report both end on. It is read and planned when made, so
/// every refusal comes before anything is written: a scene that is not a breakdown, nothing chosen, and H.264 for a
/// split or an overlay. `existing` says which of the names it writes are already in the folder; `run` writes them.
public struct ShotsExport {
    /// What is written: each of the three, and the shots' movies' format.
    public struct Choices: Equatable, Sendable {
        public var movies: Bool
        public var list: Bool
        public var animatic: Bool
        public var format: MovieFormat

        public init(movies: Bool = true, list: Bool = true, animatic: Bool = true, format: MovieFormat = .prores) {
            self.movies = movies
            self.list = list
            self.animatic = animatic
            self.format = format
        }

        /// Whether nothing at all is chosen.
        public var isEmpty: Bool { !movies && !list && !animatic }
    }

    /// The animatic's file in the folder.
    public static let animaticFile = "animatic.mp4"

    /// What an export wrote, and the facts an editor needs beside it.
    public struct Report: Equatable, Sendable {
        /// The shots' movies, by file name, and their format; empty where none were asked for.
        public var movies: [String]
        public var format: MovieFormat?
        /// The shot list's files, where it was written.
        public var list: [String]
        /// The animatic's file, where it was written.
        public var animatic: String?
        /// The camera's shots, `<number> \`<name>\``, which have no movie.
        public var cameras: [String]
        /// The footage shots, `<number> \`<name>\``, film from elsewhere, which have no movie.
        public var footage: [String] = []
        /// The drawn shots given no movie, `shot <number> \`<name>\`, it <why>`.
        public var omitted: [String]
        /// Whether the times are estimated from a speaking rate.
        public var estimated: Bool
        /// Why the animatic is silent, where it was written and is; nil for one that carries its take or none written.
        public var silence: String?
        /// The take the animatic carries, by its name in `[narration]`.
        public var take: String?

        /// The report's heading: what was written, counted.
        public var summary: String {
            var parts: [String] = []
            if format != nil { parts.append(movies.count == 1 ? "1 movie" : "\(movies.count) movies") }
            if !list.isEmpty { parts.append("the shot list") }
            if animatic != nil { parts.append("the animatic") }
            let joined = parts.count < 2 ? parts.joined() : parts.dropLast().joined(separator: ", ") + " and " + parts.last!
            return "Exported " + joined
        }

        /// The report, one line a fact, in the words both the command and the app show.
        public var lines: [String] {
            var out: [String] = []
            if let format {
                out.append(movies.isEmpty
                    ? "no movies: no drawn shot has frames to write"
                    : "\(movies.count == 1 ? "1 movie" : "\(movies.count) movies") in \(format.title): " + movies.joined(separator: ", "))
                if !cameras.isEmpty {
                    let one = cameras.count == 1
                    out.append("\(one ? "1 shot is" : "\(cameras.count) shots are") the camera's and \(one ? "has" : "have") no movie: " + cameras.joined(separator: ", "))
                }
                if !footage.isEmpty {
                    let one = footage.count == 1
                    out.append("\(one ? "1 shot is" : "\(footage.count) shots are") footage from elsewhere and \(one ? "has" : "have") no movie: " + footage.joined(separator: ", "))
                }
                for omission in omitted { out.append("left out " + omission) }
            }
            if !list.isEmpty { out.append("the shot list: " + list.joined(separator: " and ")) }
            if let animatic {
                out.append("the animatic: \(animatic), with a slate before every shot")
                if let silence { out.append("the animatic is silent: \(silence)") } else if let take { out.append("the animatic carries the take `\(take)`") }
            }
            if estimated { out.append("the times are estimated from a speaking rate, not heard in a take: they move when a take is transcribed") }
            return out
        }
    }

    public let folder: URL
    public let choices: Choices
    /// The breakdown drawn with the cards off, which the movies and the list are made from.
    public let drawing: Drawing
    /// The movies, where they are chosen.
    public let plan: ShotExport.Plan?
    public let list: ShotList?
    public let animatic: Animatic?
    let title: String
    let take: String?

    /// The export of the breakdown scene `text`, as if it were the file at `url`, into `folder`, each scene loaded by
    /// `load`. Nothing is written.
    public init(text: String, at url: URL, into folder: URL, choices: Choices, load: Animatic.Loader = Animatic.plainLoader) throws {
        guard !choices.isEmpty else { throw LivenError("nothing to export: choose the shots' movies, the shot list or the animatic") }
        drawing = try load(text, url, false)
        guard drawing.breakdown != nil else {
            throw LivenError("the scene is not a breakdown: it has no `[shot.<name>]` tables, so it has no shots to export")
        }
        self.folder = folder
        self.choices = choices
        title = url.deletingPathExtension().lastPathComponent
        plan = choices.movies ? try ShotExport.plan(drawing, format: choices.format) : nil
        list = choices.list ? try ShotList(drawing, movies: choices.movies ? choices.format : nil) : nil
        animatic = choices.animatic ? try Animatic(text: text, at: url, load: load) : nil
        take = try NarrationSettings.read(try sceneValues(text, at: url))?.audio
    }

    /// The scene file at `url`, read, exported into `folder`.
    public init(scene url: URL, into folder: URL, choices: Choices, load: Animatic.Loader = Animatic.plainLoader) throws {
        try self.init(text: try String(contentsOf: url, encoding: .utf8), at: url, into: folder, choices: choices, load: load)
    }

    /// Every file this writes, in the order it writes them.
    public var outputs: [URL] {
        var names: [String] = []
        if list != nil { names += [ShotList.markdownFile, ShotList.jsonFile] }
        names += plan?.movies.map(\.file) ?? []
        if animatic != nil { names.append(Self.animaticFile) }
        return names.map { folder.appendingPathComponent($0) }
    }

    /// The names this writes that are already in the folder.
    public var existing: [URL] { outputs.filter { FileManager.default.fileExists(atPath: $0.path) } }

    /// Frames to write in all, the movies' and the animatic's, which `progress` counts.
    public var frames: Int { (plan?.movies.reduce(0) { $0 + $1.frames.count } ?? 0) + (animatic?.frames ?? 0) }

    /// Writes the chosen files into the folder, made if it is not there, and answers the report. `progress`, when
    /// given, is told the frames written across every movie and the animatic, and their total; answering false
    /// stops the export, removes what it wrote and throws `CancellationError`. A failure removes what it wrote too.
    public func run(progress: WriteProgress? = nil) throws -> Report {
        let fm = FileManager.default
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        let total = frames
        var written: [URL] = []
        do {
            if let list {
                written += [ShotList.markdownFile, ShotList.jsonFile].map { folder.appendingPathComponent($0) }
                try list.write(into: folder, title: title)
            }
            var before = 0
            if let plan {
                written += plan.movies.map { folder.appendingPathComponent($0.file) }
                try ShotExport.writeMovies(drawing, into: folder, format: choices.format, progress: progress.map { progress in { done, _ in progress(done, total) } })
                before = plan.movies.reduce(0) { $0 + $1.frames.count }
            }
            if let animatic {
                written.append(folder.appendingPathComponent(Self.animaticFile))
                try animatic.write(to: folder.appendingPathComponent(Self.animaticFile), progress: progress.map { progress in { done, _ in progress(before + done, total) } })
            }
        } catch {
            for url in written { try? fm.removeItem(at: url) }
            throw error
        }
        let shots = drawing.breakdown?.shots ?? []
        return Report(
            movies: plan?.movies.map(\.file) ?? [],
            format: plan == nil ? nil : choices.format,
            list: list == nil ? [] : [ShotList.markdownFile, ShotList.jsonFile],
            animatic: animatic == nil ? nil : Self.animaticFile,
            cameras: plan?.cameras.map { "\(shots[$0].number) `\(shots[$0].name)`" } ?? [],
            footage: plan?.footage.map { "\(shots[$0].number) `\(shots[$0].name)`" } ?? [],
            omitted: plan?.omitted.map { "shot \(shots[$0.shot].number) `\(shots[$0.shot].name)`: it \($0.why)" } ?? [],
            estimated: drawing.breakdown?.estimated ?? false,
            silence: animatic?.silence,
            take: animatic?.sound == nil ? nil : take)
    }
}
