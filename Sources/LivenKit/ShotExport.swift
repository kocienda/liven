import Foundation

/// A breakdown written out in pieces for an editor: a movie for each shot Liven draws, at the scene's full frame so it
/// drops onto the editor's timeline in place. A `scene` shot is the whole frame on the style's ground, a `split` its
/// half with the camera's half transparent, an `overlay` its scrim and content with the scrim's opacity in the
/// alpha, and a `pip` the whole frame, opaque, with nothing in its window, since the editor lays the speaker over it
/// there (the shot list gives the window's box); each as the drawing paints it with the cards off
/// (`Scene.paintGround`). A `camera` or a `footage` shot has no movie, and nor has a drawn shot that holds nothing yet
/// or one too short to hold a frame; each is named in the plan's omissions. A shot's movie is the drawing's own frames
/// for its stretch (`Breakdown.frames(fps:count:)`), so the movies, the camera's shots and the footage laid end to end
/// are the video, no frame dropped or doubled.
public enum ShotExport {
    /// One shot's movie: which shot, the file's name and the frames of the video it holds.
    public struct Movie: Equatable, Sendable {
        /// The shot's index in the breakdown's shots.
        public var shot: Int
        /// `<number>-<name>`, with no extension.
        public var name: String
        /// The name with the format's extension.
        public var file: String
        /// The video's frames it holds.
        public var frames: Range<Int>
    }

    /// A drawn shot given no movie, and why.
    public struct Omission: Equatable, Sendable {
        public enum Reason: Equatable, Sendable {
            /// A `scene`, `split`, `overlay` or `pip` shot that holds nothing yet.
            case empty
            /// A shot whose stretch holds no frame's time.
            case noFrames
        }
        /// The shot's index in the breakdown's shots.
        public var shot: Int
        public var reason: Reason

        /// Why, as the report says it, after the shot's name.
        public var why: String {
            switch reason {
            case .empty: return "holds nothing yet"
            case .noFrames: return "is shorter than a frame"
            }
        }
    }

    /// What an export of a breakdown's shots writes: a movie for each drawn shot, the camera's shots and the
    /// footage, which have none, and the drawn shots left out.
    public struct Plan: Equatable, Sendable {
        public var movies: [Movie]
        /// The indices of the `camera` shots.
        public var cameras: [Int]
        /// The indices of the `footage` shots, film from elsewhere that Liven does not draw.
        public var footage: [Int] = []
        public var omitted: [Omission]
    }

    /// A shot's name in the folder: `<number>-<name>`, the number its place among all the shots, camera shots counted,
    /// with as many digits as the last shot's number needs and at least two, so the folder sorts in the shots' order
    /// and the gaps in the numbers are the camera's shots.
    public static func name(of shot: Breakdown.Shot, among count: Int) -> String {
        let digits = max(2, String(count).count)
        let number = String(shot.number)
        return String(repeating: "0", count: max(0, digits - number.count)) + number + "-" + shot.name
    }

    /// The movies a breakdown's export writes in `format`. Refused for a drawing that is not a breakdown, for one
    /// drawn with the cards on, which belong to the animatic alone, and for H.264 where a split or an overlay is to be
    /// written, since H.264 has no alpha and would fill what must be transparent with the ground. A pip's movie is
    /// opaque, so H.264 is allowed for it.
    public static func plan(_ drawing: Drawing, format: MovieFormat) throws -> Plan {
        guard let breakdown = drawing.breakdown, let ranges = drawing.shotFrames else {
            throw LivenError("the movie is not a breakdown: it has no `[shot.<name>]` tables, so it has no shots to export")
        }
        if drawing.env.cards {
            throw LivenError("a shot's video is drawn with the cards off: load the movie without `cards` to export its shots")
        }
        let plan = movies(breakdown, ranges: ranges, format: format)
        if !format.hasAlpha {
            let clear = plan.movies.map { breakdown.shots[$0.shot] }.filter { $0.kind == .split || $0.kind == .overlay }
            if !clear.isEmpty {
                let named = clear.map { "\($0.number) `\($0.name)`, \($0.kind == .split ? "a split" : "an overlay")" }
                throw LivenError("an H.264 movie has no alpha, so it would fill what must be transparent with the ground: shot \(named.joined(separator: "; shot ")). Write ProRes 4444 or HEVC with alpha")
            }
        }
        return plan
    }

    /// The movies of a breakdown whose shots hold `ranges` of the video, named for `format`, with no refusal: what
    /// `plan` answers once it has found nothing to refuse, and what the shot list names each shot's movie by.
    static func movies(_ breakdown: Breakdown, ranges: [Range<Int>], format: MovieFormat) -> Plan {
        var plan = Plan(movies: [], cameras: [], omitted: [])
        for (i, shot) in breakdown.shots.enumerated() {
            if shot.kind == .camera {
                plan.cameras.append(i)
            } else if shot.kind == .footage {
                plan.footage.append(i)
            } else if !shot.holds {
                plan.omitted.append(Omission(shot: i, reason: .empty))
            } else if ranges[i].isEmpty {
                plan.omitted.append(Omission(shot: i, reason: .noFrames))
            } else {
                let name = name(of: shot, among: breakdown.shots.count)
                plan.movies.append(Movie(shot: i, name: name, file: name + "." + format.fileExtension, frames: ranges[i]))
            }
        }
        return plan
    }

    /// Writes each drawn shot's movie into `folder`, made if it is not there, and answers the plan it wrote.
    /// `progress`, when given, is told the frames written across every movie and their total; answering false stops
    /// the export, removes the movies this call wrote and throws `CancellationError`. A movie that fails is removed
    /// with those before it, and the error thrown.
    @discardableResult
    public static func writeMovies(_ drawing: Drawing, into folder: URL, format: MovieFormat = .prores, progress: WriteProgress? = nil) throws -> Plan {
        let plan = try plan(drawing, format: format)
        let fm = FileManager.default
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        let total = plan.movies.reduce(0) { $0 + $1.frames.count }
        var before = 0
        var written: [URL] = []
        do {
            for movie in plan.movies {
                let url = folder.appendingPathComponent(movie.file)
                let told: WriteProgress? = progress.map { progress in { done, _ in progress(before + done, total) } }
                written.append(url)
                try writeMovie(drawing, to: url, format: format, frames: movie.frames, progress: told)
                before += movie.frames.count
            }
        } catch {
            for url in written { try? fm.removeItem(at: url) }
            throw error
        }
        return plan
    }
}
