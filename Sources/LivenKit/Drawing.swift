import AppKit
import IOSurface

/// One group of a still: the scene as it stands at `t`, scaled about the frame's center line, with the height
/// `from` of the scene set at the height `to` of the still. Several panels make a before-and-after poster.
public struct Panel {
    public var t: Double, scale: Double, from: Double, to: Double
    public init(t: Double, scale: Double, from: Double, to: Double) {
        self.t = t; self.scale = scale; self.from = from; self.to = to
    }
}

/// Something that can draw any frame of a graphic. `Scene` is the one a scene file declares; a choreography too
/// particular to declare (`Pile`) is another.
public protocol Drawing {
    var env: Env { get }
    /// The second the last frame is drawn for.
    var until: Double { get }
    /// True for a drawing in which nothing ever moves: a scene with no acts and no shape that moves while it
    /// stands. A choreography is never one.
    var isStill: Bool { get }
    /// A fade of the whole drawing off the picture under it, which the composer applies: when, and for how long.
    var fadeOut: (at: Double, dur: Double)? { get }
    /// The moment an exported movie shows as its poster frame, the movie's `poster`; nil for none.
    var poster: Double? { get }
    /// Lines for `liven check`: what is in the scene and when.
    var summary: [String] { get }
    func image(at t: Double, panels: [Panel]) throws -> CGImage
    /// The frame at `t` drawn `scale` times its size, as vectors, with every shadow multiplied to match, so a 2×
    /// image is the 1× image with twice the pixels a side. With `ground` false the ground is left out and the
    /// frame is transparent wherever nothing stands. At scale 1 with the ground it is `image(at:panels:)` with no
    /// panels.
    func image(at t: Double, scale: Double, ground: Bool) throws -> CGImage
    /// The frame at `t` as `image(at:panels:)` with no panels gives it, painted onto a surface the window server
    /// reads as it is: BGRA, 8 bits, premultiplied, with the sRGB color space attached. Nil for a drawing that
    /// makes no surface, and the caller asks for the image.
    func surface(at t: Double) throws -> IOSurface?
    func writeFrame(at t: Double, to url: URL) throws
    /// What `--guides` draws over the frame at `t`: each path's points and each move's track. None for a drawing
    /// with no paths of its own.
    func guides(at t: Double) -> Guides
    /// True while the drawing simulates something not yet worked out to its end; false for one with no simulation.
    var needsBake: Bool { get }
    /// Works its simulation out to `through` (its end where nil), telling `progress` the share done, which stops it
    /// by answering false (`BakeCanceled`). Nothing for a drawing with no simulation.
    func bake(through: Double?, progress: ((Double) -> Bool)?) throws
    /// Simulated things times steps to its end: how big the whole bake is; 0 with no simulation.
    var bakeSize: Int { get }
    /// What there is to show of a thing's values (`Runs.swift`); nil for a drawing with no such thing.
    func runKeys(of thing: RunThing) -> RunKeys?
    /// A thing's value at every frame (`Runs.swift`); nil for a drawing with no such thing or key.
    func run(of thing: RunThing, key: String) -> ValueRun?
    /// The value of the param `name` that the sprite whose group is named `use` moves in time, at `t`: one number, or
    /// two for a point; nil for a param that does not move, a sprite there is none of, and any other drawing.
    func paramReading(_ name: String, of use: String, at t: Double) -> [Double]?
    /// The movie's own top-level `jaunt` (nil where it writes none) and its style's (`Jaunt.swift`); for any other
    /// drawing, none of its own and its style's.
    var movieJaunt: (own: Double?, style: Double) { get }
    /// The `jaunt` the thing at `address` writes and the one it takes (`Jaunt.swift`); nil for no such thing, and for
    /// any drawing that is not a movie.
    func jauntReading(at address: SceneFile.Address) -> (own: Double?, taken: Double)?
    /// The shot list of a scene written as a movie with shots; nil for any other drawing.
    var shots: Shots? { get }
    /// A movie with shots seen as boards, one a shot (`Storyboard.swift`); nil for any other drawing.
    var storyboard: Storyboard? { get }
    /// Each sprite's face, for a sprite whose cast member has one (`Faces.swift`); none for any other drawing.
    var faces: [FaceListing] { get }
    /// For each frame `0 ..< frames`, the first frame of the quiet span it is in, where every frame shows the same
    /// picture; itself for a frame that shares its picture with no other (`ChangeSpans`). Every frame its own for a
    /// drawing that cannot say.
    var frameKeys: [Int] { get }
    /// The movie's `shutter`, which every written picture honors (`exposure(at:scale:ground:)`); nil for one instant a
    /// frame, and for any drawing that is not a movie.
    var shutter: Shutter? { get }
    /// Whether every time from `lo` to `hi` shows one picture: both in the same quiet span (`ChangeSpans`). False for
    /// a drawing that cannot say.
    func holdsPicture(from lo: Double, to hi: Double) -> Bool
}

public extension Drawing {
    var fadeOut: (at: Double, dur: Double)? { nil }
    var poster: Double? { nil }
    var isStill: Bool { false }
    func surface(at t: Double) throws -> IOSurface? { nil }
    func guides(at t: Double) -> Guides { Guides() }
    var needsBake: Bool { false }
    func bake(through: Double?, progress: ((Double) -> Bool)?) throws {}
    var bakeSize: Int { 0 }
    func runKeys(of thing: RunThing) -> RunKeys? { nil }
    func run(of thing: RunThing, key: String) -> ValueRun? { nil }
    func paramReading(_ name: String, of use: String, at t: Double) -> [Double]? { nil }
    var shots: Shots? { nil }
    var movieJaunt: (own: Double?, style: Double) { (nil, env.style.motion.jaunt) }
    func jauntReading(at address: SceneFile.Address) -> (own: Double?, taken: Double)? { nil }
    var storyboard: Storyboard? { nil }
    var faces: [FaceListing] { [] }
    var frameKeys: [Int] { Array(0..<frames) }
    var shutter: Shutter? { nil }
    func holdsPicture(from lo: Double, to hi: Double) -> Bool { false }
    var frames: Int { Int((until * env.fps).rounded(.up)) + 1 }
    /// The frame numbers a writer draws: `frames` clamped to the drawing's, or every frame where nil.
    func stretch(_ frames: Range<Int>?) -> Range<Int> {
        guard let frames else { return 0..<self.frames }
        return frames.clamped(to: 0..<self.frames)
    }
    /// The frames of each shot of a movie with shots, in the shots' order (`Shots.frames(fps:count:)`); nil for a
    /// drawing that is not one.
    var shotFrames: [Range<Int>]? { shots?.frames(fps: env.fps, count: frames) }
    /// The files it was drawn from: the scene, its style file, its cast members and pictures (`Env.sources`).
    var sources: [URL] { env.sources }
    func writeFrame(at t: Double, to url: URL) throws { try writePNG(try exposure(at: t), to: url) }

    /// The pixels of an image drawn at `scale`: the frame's size times it, to the nearest pixel.
    func pixels(scale: Double) throws -> (width: Int, height: Int) {
        guard scale.isFinite, scale > 0 else { throw LivenError("a still's scale is a number above 0, not \(scale)") }
        return (max(1, Int((env.width * scale).rounded())), max(1, Int((env.height * scale).rounded())))
    }

    /// One frame as a PNG at a scale, with or without the ground. At scale 1 with the ground it is the file
    /// `writeFrame(at:to:)` writes, byte for byte.
    func writeFrame(at t: Double, scale: Double, ground: Bool, to url: URL) throws {
        if scale == 1 && ground { return try writeFrame(at: t, to: url) }
        try writePNG(try exposure(at: t, scale: scale, ground: ground), to: url)
    }

    /// What a caller needs to lay the frames over a movie, as one line of JSON.
    var report: String {
        var d: [String: Any] = ["size": [Int(env.width), Int(env.height)], "fps": env.fps, "frames": frames, "until": until, "needs": env.needs.sorted()]
        if let f = fadeOut { d["fade"] = ["at": f.at, "dur": f.dur] }
        let data = try! JSONSerialization.data(withJSONObject: d, options: [.sortedKeys])
        return String(data: data, encoding: .utf8)!
    }
}

/// A scene file read into a drawing: its style resolved, its shapes built, its bindings checked. `props` is the
/// folder its cast members are in; with none, they are in `props/` beside the scene file. `moves` is a library's moves
/// folder, looked in after `moves/` beside the scene file and before the built-ins, and `fonts` a library's fonts
/// folder, looked in after `fonts/` beside the scene file and before the Mac's faces. `bingo` is a library's
/// `bingo/` folder, whose shared `let` and `fn` lines are read after those of `bingo/` beside the scene file, and
/// `behaviors` a library's behaviors folder, looked in after `behaviors/` beside the scene file and before the built-ins.
public func loadDrawing(scene url: URL, style styleName: String? = nil, styles: URL? = nil, props: URL? = nil, moves: URL? = nil, fonts: URL? = nil, behaviors: URL? = nil, bingo: URL? = nil, bindings: Bindings = Bindings(), data: GivenData = GivenData(), words: URL? = nil, lenient: Bool = false, picture: String? = nil, bake: BakeExtent = .whole, cards: Bool = false, memory: LoadMemory? = nil, stop: LoadStop? = nil) throws -> Drawing {
    let text = try String(contentsOf: url, encoding: .utf8)
    return try loadDrawing(text: text, at: url, style: styleName, styles: styles, props: props, moves: moves, fonts: fonts, behaviors: behaviors, bingo: bingo, bindings: bindings, data: data, words: words, lenient: lenient, picture: picture, bake: bake, cards: cards, memory: memory, stop: stop)
}

/// A scene's text read into a drawing as if it were the file at `url`: its cast members, pictures and `.json`-ness are
/// found from there. An editor draws an edit this way before it is saved.
/// With a `picture`, a scene is drawn as it stands in that state, or as written for `rest`, with no acts: one frame.
/// `bake` is how far a simulation is worked out before it returns: all of it by default. `data` stands in for the
/// scene's own `[data]` and the `<scene>.data.json` beside it, name by name. `words` is a words file that stands in
/// for the `<scene>.words.json` beside the scene; either is read only where a beat quotes the narration. `cards`
/// draws a movie's camera shots as placeholder cards where the camera's picture will go. `memory` is the caller's
/// memory of its last load: a load whose context is the same takes the cast member work that load made, and a load that
/// succeeds leaves its own work there in its place (`LoadMemory`). `stop` is the load's stop (`LoadStop`), installed
/// for its length, which another thread may stop; with none, the stop installed on this thread, if any, stands. A
/// stopped load throws `LoadStopped` and never a drawing, whatever reader on the way swallowed the stop.
///
/// The load runs on a stack of `Cores.stackSize` (`Cores.deep`), whatever thread asks, as a cast member's does.
public func loadDrawing(text: String, at url: URL, style styleName: String? = nil, styles: URL? = nil, props: URL? = nil, moves: URL? = nil, fonts: URL? = nil, behaviors: URL? = nil, bingo: URL? = nil, bindings: Bindings = Bindings(), data: GivenData = GivenData(), words: URL? = nil, lenient: Bool = false, picture: String? = nil, bake: BakeExtent = .whole, cards: Bool = false, memory: LoadMemory? = nil, stop: LoadStop? = nil) throws -> Drawing {
    try LoadStop.stoppable(stop) {
        try Cores.deep {
            try sceneDrawing(text: text, at: url, style: styleName, styles: styles, props: props, moves: moves, fonts: fonts, behaviors: behaviors, bingo: bingo, bindings: bindings, data: data, words: words, lenient: lenient, picture: picture, bake: bake, cards: cards, memory: memory)
        }
    }
}

/// `loadDrawing(text:at:)` worked out, on the stack it was given.
private func sceneDrawing(text: String, at url: URL, style styleName: String?, styles: URL?, props: URL?, moves: URL?, fonts: URL?, behaviors: URL?, bingo: URL?, bindings: Bindings, data: GivenData, words: URL?, lenient: Bool, picture: String?, bake: BakeExtent, cards: Bool, memory: LoadMemory?) throws -> Drawing {
    let referred = try Refer.resolve(try sceneValues(text, at: url), text: text, at: url)
    var values = referred.values
    // A movie's shots are read first, so their cues land on the words with the beats', and every time is then
    // moved into the video's time before anything else reads a marker.
    var shots = try Shots.read(values, text: text, at: url)
    let cues = try Cues.resolve(&values, shots: shots, words: sceneWords(handed: words, scene: url))
    try shots?.time(&values, words: cues.words, cued: cues.cued, lenient: lenient)
    var t = Table(values, path: "")
    let style = try sceneStyle(t, at: url, style: styleName, styles: styles)
    let size = try t.numbers("size", count: [2]) ?? [1080, 1920]
    // The camera is read as the light is, and for the same reasons.
    let cameras = try SceneCamera.read(values, shots: shots, frame: (size[0], size[1]))
    var bound = bindings
    if let cells = try t.table("cells") {
        for k in cells.values.keys where bound.cells[k] == nil {
            bound.cells[k] = try cells.require(k, try cells.numbers(k, count: [4]))
        }
    }
    let env = Env(width: size[0], height: size[1], fps: try t.number("fps", or: 30), style: style, bindings: bound, folder: url.deletingLastPathComponent(), lenient: lenient, props: props, moves: moves, fonts: fonts, behaviors: behaviors, bingo: bingo)
    env.styles = styles
    env.camera = cameras.movie
    env.shotCameras = cameras.shots
    env.memory = memory
    env.sources = [url] + (referred.referral?.files ?? []) + (style.file.map { [$0] } ?? []) + (cues.words?.file.map { [$0] } ?? [])
    env.referral = referred.referral
    env.referredFolders = referred.referral?.folders ?? []
    // The light is read before the shots are lifted, which drops their tables, and before any formula. The set the
    // movie's camera sees it through gives the keys its own `[light]` leaves out, so that set's file is found here,
    // where the cast's expansion will find it.
    let setMember: (String) throws -> [String: Any]? = { name in
        guard let found = CastMembers.text(of: name, env: env, cast: StyleCast(style: style)) else { return nil }
        return try? Upgrade.values(try TOML.parse(found.text))
    }
    let setLight = try SceneLight.ofSet(values, style: style, member: setMember)
    var shotSetLights: [String: [String: Any]] = [:]
    for shot in shots?.shots ?? [] {
        shotSetLights[shot.name] = try SceneLight.ofSet(values, shot: shot.name, style: style, member: setMember)
    }
    let lights = try SceneLight.read(values, shots: shots, style: style, frame: (size[0], size[1]), under: setLight, shotUnder: shotSetLights)
    env.light = lights.movie
    env.shotLights = lights.shots
    env.narration = cues.words
    env.cuedBeats = cues.cued
    if var shots {
        try shots.resolveScrims(style)
        // A shot's things are the scene's own from here on, each at its place in the file; the split needs the
        // frame's size to place its half.
        try shots.lift(&values, width: size[0], height: size[1])
        t = Table(values, path: "")
        env.shots = shots
        env.cards = cards
    }
    env.data = try SceneData.read(values["data"], order: dataOrder(values, text: text, at: url).merging(referred.dataOrder) { own, _ in own }, folder: env.folder, beside: FolderExport.dataFile(for: url), given: data, sources: &env.sources)
    // A font file carried beside the scene or in the library is registered before anything is drawn, so a style's
    // face may be one of them.
    _ = env.fontCatalog
    let drawing: Drawing
    switch try t.string("choreography") ?? "movie" {
    case "movie": drawing = try Scene(t, env, picture: picture, bake: bake)
    case "pile":
        if picture != nil { throw LivenError("a pile has no states: it is drawn at a time, not in a state") }
        drawing = try Pile(t, env)
    case let other: throw LivenError("no choreography `\(other)` (there are: movie, pile)")
    }
    // The load succeeded: its cast members' work becomes the memory's.
    if let pending = env.pendingMemory {
        pending.memory.keep(pending.work)
        env.pendingMemory = nil
    }
    return drawing
}

/// How a scene's words are read, where a beat asks for them: the file handed in, which must read, or else the
/// `<scene>.words.json` beside the scene, where there is one.
func sceneWords(handed: URL?, scene url: URL) -> () throws -> NarrationWords? {
    {
        if let handed { return try NarrationWords.read(handed) }
        let beside = FolderExport.wordsFile(for: url)
        return FileManager.default.fileExists(atPath: beside.path) ? try NarrationWords.read(beside) : nil
    }
}

/// The choreographies a scene file can name with `choreography`, and which of them a preset brings: the engine
/// draws every one, and an app offers a preset's only while a preset that names it is installed.
public enum Choreographies {
    public static let all = ["movie", "pile"]
    public static let presets: Set<String> = ["pile"]
}

/// The fields of each of a scene's inline rows in their written order, read from its text: the engine's values are
/// dictionaries, which keep none. Empty for a scene with no `data` key.
func dataOrder(_ values: [String: Any], text: String, at url: URL) -> [String: [String]] {
    guard let written = values["data"] as? [String: Any] else { return [:] }
    var order: [String: [String]] = [:]
    let file = url.pathExtension == "json" ? nil : try? SceneFile(text: text)
    for name in written.keys {
        if let file { order[name] = file.keys(at: SceneFile.Address([.key("data"), .key(name), .index(0)])) }
        else { order[name] = JSONOrder.firstRowKeys(in: text, path: ["data", name]) }
    }
    return order
}
