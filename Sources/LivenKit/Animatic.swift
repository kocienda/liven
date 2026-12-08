import AppKit

/// A movie with shots as the guide an editor lays on a track: the whole video as one H.264 movie with the camera's cards
/// on, and a slate of `ShotList.slateFrames` frames before every shot saying which shot follows. A camera shot is its
/// card, a split shows the card on the camera's half, an overlay its scrim and content over the card, a pip its
/// scene with the card in its window, a footage shot its card saying Footage, and a drawn shot that holds nothing
/// yet is a card with its note. Its frames are the cards-on drawing's own frames of each
/// shot's stretch, so they stand where the shot list's animatic timeline says.
///
/// A slate is a small scene the engine writes and loads beside the shots, at its size and rate and in its own
/// style, overrides and all: the cast's `clapperboard` in the scene's manner on the style's ground, playing its
/// `clap` once, with the shot's scene, number and kind, its name and its note set under it in the style's face and the
/// label's color as text shapes of the slate's own, each line made smaller where it is wider than the frame allows,
/// so a slate is painted whole by the one painter.
///
/// Where `[narration]` names a take and the words were heard from it (`Shots.heard`), the take is the
/// animatic's sound: cut at each shot's bounds and at each stretch a `length` shot adds (`Shots.gaps`), and laid
/// at the animatic's times, so it is silent under every slate and under added time and takes up where it left off.
/// With no take, or words that are an estimate, the animatic is silent, and `silence` says why.
public struct Animatic {
    /// How a scene's text is made a drawing: the shots', with the cards on, and each slate's, with them off. A
    /// caller hands in its own to load both with its styles, cast members, fonts and library.
    public typealias Loader = (_ text: String, _ url: URL, _ cards: Bool) throws -> Drawing
    public static let plainLoader: Loader = { try loadDrawing(text: $0, at: $1, cards: $2) }

    /// Where a frame of the animatic comes from.
    public enum Part: Equatable, Sendable {
        /// Frame `frame` of the slate before shot `shot`.
        case slate(shot: Int, frame: Int)
        /// Frame `frame` of the video, in shot `shot`.
        case shot(shot: Int, frame: Int)
    }

    /// The shots drawn with the cards on.
    public let drawing: Drawing
    /// The video's frames of each shot.
    public let ranges: [Range<Int>]
    public let slateFrames: Int
    let scene: Scene
    let shots: [Shots.Shot]
    let scenes: [Shots.Scene]
    /// The card standing for each drawn shot that holds nothing yet, by its index.
    let cards: [Int: CGImage]
    /// How the slates are loaded, the file they are read as beside the movie and the style they carry.
    let load: Loader
    let slateURL: URL
    let slateStyle: Any?
    /// Each shot's slate, loaded the first time one of its frames is drawn.
    let slates = Slates()

    /// The slates loaded so far, by shot.
    final class Slates: @unchecked Sendable {
        private let lock = NSLock()
        private var kept: [Int: Drawing] = [:]

        func slate(_ shot: Int, _ make: () throws -> Drawing) rethrows -> Drawing {
            lock.lock()
            defer { lock.unlock() }
            if let slate = kept[shot] { return slate }
            let slate = try make()
            kept[shot] = slate
            return slate
        }
    }

    /// The take laid under the animatic: which file, and its pieces at the animatic's times.
    public struct Sound: Equatable, Sendable {
        public var take: URL
        public var pieces: [MovieSound.Piece]

        /// The take's time heard at time `t` of the animatic, or nil where it is silent there.
        public func takeTime(animatic t: Double) -> Double? {
            pieces.first { $0.at <= t && t < $0.at + $0.length }.map { $0.take + t - $0.at }
        }
    }

    /// The animatic's sound, or nil where it is silent.
    public let sound: Sound?
    /// Why the animatic is silent, where it is, as a clause after "silent: ".
    public let silence: String?

    /// The animatic of the shots scene file at `url`, loaded by `load`. Refused for a scene that has no shots.
    public init(scene url: URL, load: @escaping Loader = Animatic.plainLoader) throws {
        try self.init(text: try String(contentsOf: url, encoding: .utf8), at: url, load: load)
    }

    /// The animatic of a movie with shots, from its text as if it were the file at `url`, as an editor draws an unsaved edit:
    /// the shots and its slates' style are both read from `text`.
    public init(text: String, at url: URL, load: @escaping Loader = Animatic.plainLoader) throws {
        drawing = try load(text, url, true)
        guard let scene = drawing as? Scene, let shots = drawing.shots, let ranges = drawing.shotFrames else {
            throw LivenError("the movie has no shots: it has no `[shot.<name>]` tables, so it has no animatic")
        }
        self.scene = scene
        self.ranges = ranges
        self.shots = shots.shots
        scenes = shots.scenes
        let env = drawing.env
        slateFrames = ShotList.slateFrames(fps: env.fps)
        let values = try Refer.resolve(try sceneValues(text, at: url), text: text, at: url).values
        self.load = load
        slateStyle = values["style"]
        slateURL = url.deletingLastPathComponent().appendingPathComponent(url.deletingPathExtension().lastPathComponent + ".slate.json")
        var cards: [Int: CGImage] = [:]
        for (i, shot) in shots.shots.enumerated() where Shots.isEmpty(shot) {
            cards[i] = try scene.cardImage(shot)
        }
        self.cards = cards
        let fps = env.fps, slates = slateFrames
        if let audio = try NarrationSettings.read(values)?.audio {
            let take = url.deletingLastPathComponent().appendingPathComponent(audio)
            if !shots.heard {
                sound = nil
                silence = shots.estimated
                    ? "its words are estimated from a speaking rate, not heard from its take `\(audio)`"
                    : "its take `\(audio)` has no words heard from it yet: `liven transcribe` makes them"
            } else if !FileManager.default.fileExists(atPath: take.path) {
                sound = nil
                silence = "its take `\(audio)` is not there"
            } else {
                sound = Sound(take: take, pieces: Animatic.pieces(shots, ranges: ranges, fps: fps, slateFrames: slates))
                silence = nil
            }
        } else {
            sound = nil
            silence = "the movie's `[narration]` names no take"
        }
    }

    /// The take's pieces under an animatic: each shot's stretch of the video, less the gaps a `length` shot adds,
    /// laid as many slates later as there are slates up to and including its own, from the take's time there.
    static func pieces(_ shots: Shots, ranges: [Range<Int>], fps: Double, slateFrames: Int) -> [MovieSound.Piece] {
        let timebase = MovieTimebase(fps: fps)
        var pieces: [MovieSound.Piece] = []
        for (i, r) in ranges.enumerated() where !r.isEmpty {
            let from = timebase.seconds(ofFrame: r.lowerBound), to = timebase.seconds(ofFrame: r.upperBound)
            let later = timebase.seconds(ofFrame: r.lowerBound + slateFrames * (i + 1)) - from
            var cuts = [from, to]
            for gap in shots.gaps {
                for x in [gap.start, gap.start + gap.length] where x > from && x < to { cuts.append(x) }
            }
            cuts.sort()
            for (a, b) in zip(cuts, cuts.dropFirst()) where b > a {
                guard let mid = shots.takeTime(video: (a + b) / 2) else { continue }
                pieces.append(MovieSound.Piece(at: a + later, take: mid - (b - a) / 2, length: b - a))
            }
        }
        return pieces
    }

    /// A slate's line as a movie's value that reads as written: the line itself, but that one starting with `=`
    /// would be read as a formula, so it is written as a formula that gives it, each `'` in it joined in from a
    /// `"…"` literal, since a quoted literal has no escapes.
    static func literal(_ line: String) -> String {
        guard line.hasPrefix("=") else { return line }
        let parts = line.components(separatedBy: "'")
        if parts.count == 1 { return "= '\(line)'" }
        return "= join(" + parts.map { "'\($0)'" }.joined(separator: ", \"'\", ") + ")"
    }

    /// The slate's scene as JSON: the frame and rate, as long as a slate, the shots' own `style` table where it
    /// writes one, and the clapperboard a little above the middle, its height two fifths of the frame's short side,
    /// clapping a quarter of a second in, then `lines`, the shapes that set the shot's words under it.
    static func slateScene(width: Double, height: Double, fps: Double, frames: Int, style: Any?, lines: [[String: Any]] = []) throws -> String {
        let m = min(width, height)
        var scene: [String: Any] = [
            "size": [width, height],
            "fps": fps,
            "end": Double(frames) / fps,
            "shape": [[
                "cast-member": "clapperboard",
                "id": "clapperboard",
                "at": [width / 2, height / 2 - m * 0.16],
                "size": m * 0.4,
                "play": ["gesture": "clap", "at": 0.25],
            ] as [String: Any]] + lines,
        ]
        if let style, JSONSerialization.isValidJSONObject(["style": style]) { scene["style"] = style }
        let data = try JSONSerialization.data(withJSONObject: scene, options: [.sortedKeys])
        return String(decoding: data, as: UTF8.self)
    }

    /// Frames in all: the video's and a slate's before each shot.
    public var frames: Int { (ranges.last?.upperBound ?? 0) + slateFrames * shots.count }

    /// Where frame `n` of the animatic comes from: shot `i`'s slate starts at its first frame of the video plus the
    /// `i` slates before it, and the shot follows its slate.
    public func part(_ n: Int) -> Part {
        for (i, r) in ranges.enumerated() {
            let start = r.lowerBound + slateFrames * i
            if n < start + slateFrames { return .slate(shot: i, frame: n - start) }
            if n < start + slateFrames + r.count { return .shot(shot: i, frame: r.lowerBound + n - start - slateFrames) }
        }
        let last = max(0, shots.count - 1)
        return .shot(shot: last, frame: ranges.last.map { max($0.lowerBound, $0.upperBound - 1) } ?? 0)
    }

    /// The picture of frame `n`.
    public func image(_ n: Int) throws -> CGImage {
        switch part(n) {
        case .slate(let shot, let frame): return try slateImage(shot: shot, frame: frame)
        case .shot(let shot, let frame):
            if let card = cards[shot] { return card }
            return try drawing.exposure(at: Double(frame) / drawing.env.fps)
        }
    }

    /// The first line of a shot's slate: its scene where it is in one, its number and its kind.
    static func slateHead(_ shot: Shots.Shot, scenes: [Shots.Scene]) -> String {
        let scene = shot.scene.map { "SCENE \(scenes[$0].name.uppercased()) · " } ?? ""
        return scene + "SHOT \(shot.number) · \(shot.kind.rawValue.uppercased())"
    }

    /// Frame `k` of the slate before shot `shot`: the clapperboard at the slate's time `k / fps`, and the shot's
    /// lines set under it.
    public func slateImage(shot index: Int, frame k: Int) throws -> CGImage {
        try slate(index).image(at: Double(k) / drawing.env.fps, panels: [])
    }

    /// The slate before shot `shot`: the clapperboard, and the shot's lines under it as text shapes, each set
    /// where a card's line is set (`Scene.laidLines`) and made smaller to fit as a card's is.
    public func slate(_ index: Int) throws -> Drawing {
        try slates.slate(index) {
            let env = drawing.env
            let shot = shots[index]
            let m = CGFloat(min(env.width, env.height))
            var lines: [(String, CGFloat)] = [(Animatic.slateHead(shot, scenes: scenes), m / 22), (shot.name, m / 11)]
            if let note = shot.note, !note.isEmpty { lines.append((note, m / 26)) }
            let ink = (try? env.style.hex(env.style.label.color)) ?? "#ffffff"
            let middle = env.height / 2 + m * 0.24
            let laid = scene.laidLines(lines, ink: ink, centeredIn: CGRect(x: 0, y: middle - 1, width: env.width, height: 2), room: env.width - m / 6, gap: m / 40)
            let shapes: [[String: Any]] = zip(lines, laid).map { line, set in
                // A text's place is its line's middle, its baseline below it by half the face's x-height and a fiftieth.
                let h = Double(line.1) * set.fit
                let below = Double(env.type(h).xHeight) / 2 + h * 0.02
                return ["kind": "text", "text": Animatic.literal(line.0), "color": ink, "shadow": false, "at": [Double(env.width) / 2, set.baseline - below], "size": [Double(env.width), h]]
            }
            let text = try Animatic.slateScene(width: env.width, height: env.height, fps: env.fps, frames: slateFrames, style: slateStyle, lines: shapes)
            // A slate is first asked for by whatever thread writes the animatic, which may have a small stack.
            return try Cores.deep { try load(text, slateURL, false) }
        }
    }

    /// The animatic's sound as a movie's, as long as its picture; nil where it is silent.
    public func laidSound() throws -> MovieSound? {
        guard let sound else { return nil }
        return MovieSound.laid(try MovieSound.read(sound.take), pieces: sound.pieces, seconds: MovieTimebase(fps: drawing.env.fps).seconds(ofFrame: frames))
    }

    /// Writes the animatic to `url` as H.264, on the style's ground wherever a frame is clear, with its sound where
    /// it has one. `progress` is `writeMovie`'s.
    public func write(to url: URL, progress: WriteProgress? = nil) throws {
        let env = drawing.env
        let sound = try laidSound()
        try writeMovie(width: Int(env.width), height: Int(env.height), fps: env.fps, ground: env.style.ground.color, frames: frames, to: url, format: .h264, progress: progress, sound: sound) { n in
            (try image(n), 1)
        }
    }
}
