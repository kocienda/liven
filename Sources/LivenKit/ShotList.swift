import Foundation

/// A breakdown's shot list, for the editor and for whatever reads it later: one row a shot, camera shots included,
/// with its number, kind, name, note, its in, out and length, the name of its movie and the lines spoken in it. Every
/// time is a frame of the video, written as timecode and as seconds, on two timelines: the video's own, and the
/// animatic's, where a slate of `slateFrames` frames stands before every shot, so shot number `n` starts `n` slates
/// later. An in is a shot's first frame and an out the frame after its last, so a shot's out is the next one's in.
/// Timecode is non-drop frame, counted at the rate rounded to whole frames.
public struct ShotList: Equatable, Sendable, Codable {
    /// A frame of a timeline, with its timecode and its time in seconds as a movie at the rate stamps it
    /// (`MovieTimebase`), so a fractional rate's frame is at its exact time: frame 75 at 29.97 is 2.5025 s.
    public struct Time: Equatable, Sendable, Codable {
        public var frame: Int
        public var timecode: String
        public var seconds: Double

        init(_ frame: Int, fps: Double, nominal: Int) {
            self.frame = frame
            timecode = ShotList.timecode(frame, nominal: nominal)
            seconds = MovieTimebase(fps: fps).seconds(ofFrame: frame)
        }
    }

    /// Where a shot stands on one timeline.
    public struct Stretch: Equatable, Sendable, Codable {
        public var `in`: Time
        public var out: Time
        public var length: Time
    }

    public struct Row: Equatable, Sendable, Codable {
        public var number: Int
        public var kind: String
        public var name: String
        public var note: String?
        /// The name of the scene it is in; nil where the breakdown has no scenes or the shot comes before the first.
        public var scene: String?
        /// Its movie's file name; nil for a camera or a footage shot, a shot left out, or an export that writes no
        /// movies.
        public var movie: String?
        /// Why it has no movie, where it is a drawn shot that has none.
        public var omitted: String?
        public var video: Stretch
        public var animatic: Stretch
        /// Where its slate starts in the animatic.
        public var slate: Time
        /// The narration spoken in it, as lines; for a camera shot, what is said to camera.
        public var lines: [String]
        /// A pip's window, where the editor lays the speaker over its movie; nil for a shot of another kind.
        public var window: Window?
    }

    /// A pip's window in the frame's pixels, its origin at the top left, and its form: `rect`, a rectangle with
    /// rounded corners, or `disc`, a circle.
    public struct Window: Equatable, Sendable, Codable {
        public var x: Double
        public var y: Double
        public var width: Double
        public var height: Double
        public var corner: String
        public var form: String

        /// As the readable list writes it: its corner and form, then its box.
        var readable: String {
            func n(_ v: Double) -> String { v == v.rounded() ? String(Int(v)) : String(format: "%.1f", v) }
            return "\(corner), \(form == "disc" ? "a circle" : "a rounded rectangle"), \(n(width)) × \(n(height)) px at x \(n(x)), y \(n(y)) from the top left"
        }
    }

    public var fps: Double
    /// The rate the timecode counts at: `fps` rounded to whole frames.
    public var nominal: Int
    /// The frames of a slate in the animatic, a second's worth.
    public var slateFrames: Int
    /// Whether the narration's times are estimated from a speaking rate rather than heard in a take.
    public var estimated: Bool
    /// The whole video and the whole animatic.
    public var video: Time
    public var animatic: Time
    public var rows: [Row]
    /// The breakdown's scenes in shot order, each with the numbers of its first and last shot; nil where it has none,
    /// so a list with no scenes writes the bytes it always did.
    public var scenes: [Scene]?

    /// A scene of the breakdown, as an editor's bin: its name, its note and the shots it runs over.
    public struct Scene: Equatable, Sendable, Codable {
        public var name: String
        public var note: String?
        public var first: Int
        public var last: Int
    }

    /// A slate's frames at `fps`: a second, rounded to whole frames. The one count the list and the animatic share.
    public static func slateFrames(fps: Double) -> Int { max(1, Int(fps.rounded())) }

    /// Frame `f` as non-drop frame timecode `HH:MM:SS:FF` counted at `nominal` frames a second.
    public static func timecode(_ f: Int, nominal: Int) -> String {
        let n = max(1, nominal)
        let frames = f % n, seconds = f / n
        return String(format: "%02d:%02d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60, frames)
    }

    /// The list of a breakdown drawn with the cards off or on. `movies` is the format the shots' movies are written
    /// in, which names each, or nil where none are written. Refused for a drawing that is not a breakdown.
    public init(_ drawing: Drawing, movies format: MovieFormat?) throws {
        guard let breakdown = drawing.breakdown, let ranges = drawing.shotFrames else {
            throw LivenError("the movie is not a breakdown: it has no `[shot.<name>]` tables, so it has no shot list")
        }
        let fps = drawing.env.fps, nominal = max(1, Int(fps.rounded())), slateFrames = ShotList.slateFrames(fps: fps)
        self.fps = fps
        self.nominal = nominal
        self.slateFrames = slateFrames
        estimated = breakdown.estimated
        let plan = ShotExport.movies(breakdown, ranges: ranges, format: format ?? .prores)
        let narration = drawing.env.narration
        let total = ranges.last?.upperBound ?? 0
        video = Time(total, fps: fps, nominal: nominal)
        animatic = Time(total + slateFrames * breakdown.shots.count, fps: fps, nominal: nominal)
        rows = breakdown.shots.enumerated().map { i, shot in
            let r = ranges[i]
            func stretch(_ first: Int) -> Stretch {
                Stretch(in: Time(first, fps: fps, nominal: nominal), out: Time(first + r.count, fps: fps, nominal: nominal),
                        length: Time(r.count, fps: fps, nominal: nominal))
            }
            let movie = format == nil ? nil : plan.movies.first { $0.shot == i }?.file
            let omission = plan.omitted.first { $0.shot == i }
            var lines: [String] = []
            if let narration, let words = shot.words {
                lines = NarrationWords(words: Array(narration.words[words])).lines().map(\.text)
            }
            let box = Breakdown.window(of: shot, width: drawing.env.width, height: drawing.env.height)
            let window = box.map { b in
                Window(x: Double(b.minX), y: Double(b.minY), width: Double(b.width), height: Double(b.height),
                       corner: shot.pip?.corner.rawValue ?? "", form: shot.pip?.window.rawValue ?? "")
            }
            return Row(number: shot.number, kind: shot.kind.rawValue, name: shot.name, note: shot.note,
                       scene: shot.scene.map { breakdown.scenes[$0].name }, movie: movie,
                       omitted: omission?.why, video: stretch(r.lowerBound), animatic: stretch(r.lowerBound + slateFrames * (i + 1)),
                       slate: Time(r.lowerBound + slateFrames * i, fps: fps, nominal: nominal), lines: lines, window: window)
        }
        scenes = breakdown.scenes.isEmpty ? nil : breakdown.scenes.map { s in
            Scene(name: s.name, note: s.note, first: breakdown.shots[s.shots.lowerBound].number,
                  last: breakdown.shots[s.shots.upperBound - 1].number)
        }
    }

    /// The list as JSON, its keys sorted so the same list writes the same bytes.
    public func json() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(self)
    }

    /// A time as the readable list writes it: timecode and seconds.
    static func readable(_ t: Time) -> String { "\(t.timecode) (\(String(format: "%.2f", t.seconds)) s)" }

    /// The list as Markdown under `title`: a head saying the rate, the slates and the estimate, a table of the shots
    /// on both timelines, then each shot with its note and its lines.
    public func markdown(title: String) -> String {
        var out = ["# Shot list: \(title)", ""]
        let rate = fps == fps.rounded() ? "\(Int(fps))" : String(format: "%.3f", fps).replacingOccurrences(of: #"0+$"#, with: "", options: .regularExpression)
        out.append("\(rows.count) shot\(rows.count == 1 ? "" : "s") at \(rate) fps: the video runs \(ShotList.readable(video)). The animatic puts a \(slateFrames)-frame slate before every shot and runs \(ShotList.readable(animatic)).")
        out.append("")
        out.append("An in is a shot's first frame and an out the frame after its last. Timecode is non-drop frame" + (Double(nominal) == fps ? "." : ", counted at \(nominal) frames a second for a movie that runs at \(rate)."))
        if estimated {
            out.append("")
            out.append("**The times are estimated from a speaking rate, not heard in a take.** They move when a take is transcribed.")
        }
        out.append("")
        if let scenes {
            out.append("\(scenes.count) scene\(scenes.count == 1 ? "" : "s"):")
            out.append("")
            for s in scenes {
                let shots = s.first == s.last ? "shot \(s.first)" : "shots \(s.first)–\(s.last)"
                out.append("- **\(s.name)**, \(shots)" + (s.note.map { ": \($0)" } ?? ""))
            }
            out.append("")
        }
        let scened = scenes != nil
        out.append("| # |" + (scened ? " Scene |" : "") + " Kind | Name | Movie | In | Out | Length | Animatic in | Animatic out |")
        out.append("|---|" + (scened ? "---|" : "") + "---|---|---|---|---|---|---|---|")
        for row in rows {
            let movie = row.movie.map { "`\($0)`" } ?? "—"
            let scene = scened ? " \(row.scene ?? "—") |" : ""
            out.append("| \(row.number) |\(scene) \(row.kind) | \(row.name) | \(movie) | \(row.video.in.timecode) | \(row.video.out.timecode) | \(row.video.length.timecode) | \(row.animatic.in.timecode) | \(row.animatic.out.timecode) |")
        }
        for row in rows {
            out.append("")
            out.append("## \(row.number) · \(row.name) (\(row.kind))")
            out.append("")
            if let scene = row.scene { out.append("Scene: \(scene)"); out.append("") }
            if let note = row.note { out.append(note); out.append("") }
            if let movie = row.movie {
                out.append("Movie: `\(movie)`")
            } else if row.kind == "camera" {
                out.append("Movie: none, the camera's")
            } else if row.kind == "footage" {
                out.append("Movie: none, footage from elsewhere")
            } else if let why = row.omitted {
                out.append("Movie: none, it \(why)")
            } else {
                out.append("Movie: none written")
            }
            if let window = row.window { out.append(""); out.append("Window for the speaker: \(window.readable)") }
            out.append("")
            out.append("- Video: \(ShotList.readable(row.video.in)) to \(ShotList.readable(row.video.out)), \(String(format: "%.2f", row.video.length.seconds)) s")
            out.append("- Animatic: slate at \(row.slate.timecode), shot \(ShotList.readable(row.animatic.in)) to \(ShotList.readable(row.animatic.out))")
            if !row.lines.isEmpty {
                out.append("")
                for line in row.lines { out.append("> \(line)") }
            }
        }
        return out.joined(separator: "\n") + "\n"
    }

    /// The two files a list is written as in an export's folder.
    public static let markdownFile = "shots.md"
    public static let jsonFile = "shots.json"

    /// Writes `shots.md` and `shots.json` into `folder`, made if it is not there, and answers the two files.
    @discardableResult
    public func write(into folder: URL, title: String) throws -> [URL] {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let md = folder.appendingPathComponent(ShotList.markdownFile), data = folder.appendingPathComponent(ShotList.jsonFile)
        try markdown(title: title).write(to: md, atomically: true, encoding: .utf8)
        try json().write(to: data, options: .atomic)
        return [md, data]
    }
}
