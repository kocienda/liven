import AppKit
import ImageIO

/// Where the shapes of a scene end, and what they are cut from: the rects of the real picture a Short's composer
/// measured, by name. A standalone scene has none, or writes its own under `[cells]`.
public struct Bindings {
    /// Rects in frame pixels, top left origin: where a shape tucks to.
    public var cells: [String: [Double]] = [:]
    /// Rects in captured pixels: what a `crop` shape is cut from.
    public var crops: [String: [Double]] = [:]
    /// The capture's frames, a printf pattern with one integer, frame 0 at the capture's t = 0.
    public var source: String?
    /// Captured pixels per point of the app's window.
    public var point = 1.0

    public init() {}

    public init(json url: URL) throws {
        let data = try Data(contentsOf: url)
        guard let d = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw LivenError("\(url.path) is not a JSON object") }
        func rects(_ key: String) throws -> [String: [Double]] {
            guard let t = d[key] as? [String: Any] else { return [:] }
            return try t.mapValues { v in
                let r = (v as? [Any] ?? []).compactMap { Table.double($0) }
                guard r.count == 4 else { throw LivenError("`\(key)` in \(url.path): each rect is four numbers, [x, y, w, h]") }
                return r
            }
        }
        cells = try rects("cells")
        crops = try rects("crops")
        source = d["source"] as? String
        point = Table.double(d["point"]) ?? 1
    }
}

/// What one render needs beside the scene: the frame, the look, and the bindings.
public final class Env {
    public let width: Double, height: Double
    public let fps: Double
    /// The look. `Scene.init` swaps it for a far thing's pulled style while it reads that thing (`reading(in:_:)`).
    public internal(set) var style: Style
    public var bindings: Bindings
    /// `body` worked out with `style` as the look, which is put back after. For `Scene.init`'s serial reading of a
    /// far thing's shapes and acts alone: frames drawn on several threads read the style and never swap it.
    func reading<T>(in style: Style, _ body: () throws -> T) rethrows -> T {
        let kept = self.style
        self.style = style
        defer { self.style = kept }
        return try body()
    }
    /// The movie's own light, where it states one: every thing outside a shot with a light of its own is a scene's.
    /// Nil is a panel.
    public internal(set) var light: SceneLight?
    /// Each shot's light by its index among the movie's shots, where the shot or the movie states one.
    var shotLights: [Int: SceneLight] = [:]
    /// The light a thing in the shot at `shot` stands under, or outside every shot (nil) the movie's.
    func light(ofShot shot: Int?) -> SceneLight? {
        guard let shot else { return light }
        return shotLights[shot]
    }
    /// Where the scene file is: a `picture` shape's path is relative to it.
    public let folder: URL
    /// Where cast members are, when the caller says; else `props/` beside the scene file.
    public let props: URL?
    /// The styles folder the movie's style was looked for in, where a face set a cast member names is looked for too.
    var styles: URL?
    /// The library's moves folder, when the caller says: moves are looked for in `moves/` beside the scene first,
    /// then here, then among the built-ins.
    public let moves: URL?
    /// The folder whose `moves/` and `fonts/` are beside the scene: the scene's own, and for a cast member drawn alone, the
    /// scene it is in.
    var movesBeside: URL?
    /// The moves this scene may name, each folder's read as it is first asked for.
    public private(set) lazy var catalog = MotionCatalog(folders: [(movesBeside ?? folder).appendingPathComponent("moves", isDirectory: true)] + referred("moves") + (moves.map { [$0] } ?? []))
    /// The library's fonts folder, when the caller says: fonts are looked for in `fonts/` beside the scene first,
    /// then here, then among the Mac's.
    public let fonts: URL?
    /// The fonts this scene may name. Making it registers the two folders' font files for the process, so it is
    /// made before a frame is drawn.
    public private(set) lazy var fontCatalog = FontCatalog(beside: (movesBeside ?? folder).appendingPathComponent("fonts", isDirectory: true), also: referred("fonts"), library: fonts)
    /// The library's `behaviors/` folder, when the caller says: behaviors are looked for in `behaviors/` beside the
    /// scene first, then here, then among the built-ins.
    public let behaviors: URL?
    /// The behaviors this scene may name, each folder's read as it is first asked for.
    public private(set) lazy var behaviorCatalog = BehaviorCatalog(folders: [(movesBeside ?? folder).appendingPathComponent("behaviors", isDirectory: true)] + referred("behaviors") + (behaviors.map { [$0] } ?? []))
    /// The library's `bingo/` folder, when the caller says: shared `let` and `fn` lines are read from `bingo/`
    /// beside the scene first, then here.
    public let bingo: URL?
    /// The shared `let`s and `fn`s every file under this scene gets below its own, each folder read once.
    public private(set) lazy var shared = SharedBingo(blocks: referral?.blocks ?? [], folders: [(movesBeside ?? folder).appendingPathComponent("bingo", isDirectory: true)] + referred("bingo") + (bingo.map { [$0] } ?? []))
    private var sharedListed = false
    /// The shared program, its files added to `sources` the first time it is asked for, so a viewer redraws when
    /// one of them changes.
    func sharedProgram() throws -> Bingo.Program {
        let program = try shared.program()
        listShared()
        return program
    }
    /// The shared program's files added to `sources`, the first time they are; on the thread that owns `sources`.
    func listShared() {
        if !sharedListed {
            sharedListed = true
            sources += shared.files
        }
    }
    /// The style's face at a size, which may be a font file the scene or the library carries; the built-in Plex Sans
    /// Bold where nothing has it.
    func type(_ size: Double) -> NSFont { fontCatalog.styleFont(style, size) ?? FontCatalog.fallback(size) }
    /// True for `liven check`: a cell the bindings do not have is noted, not refused.
    public let lenient: Bool
    public var needs: Set<String> = []
    /// The files the drawing was made from, in the order they were read: the scene file, the style file it resolved
    /// (none for the built-in look), then each cast member file and picture. A viewer watches these to redraw on a change.
    public internal(set) var sources: [URL] = []
    /// Where the scene's shared values came from, when it names other scene files with `refer`; nil when it names none.
    public internal(set) var referral: Referral?
    /// The folders of the files the scene refers to, looked in after the scene's own for the files it names.
    var referredFolders: [URL] = []
    /// The folder `name` beside each file the scene refers to, nearer first.
    func referred(_ name: String) -> [URL] {
        referredFolders.map { $0.appendingPathComponent(name, isDirectory: true) }
    }
    /// The scene's data: its `[data]`, the `<scene>.data.json` beside it and what was handed in, read once by
    /// `loadDrawing` before the scene is.
    public internal(set) var data = SceneData()
    /// The scene's narration, where a beat quotes it: the words file beside the scene or the one handed in, read by
    /// `loadDrawing` before the scene is. Nil for a scene with no beat that quotes.
    public internal(set) var narration: NarrationWords?
    /// The beats that quoted the narration, by name, each worked out to its word's time.
    public internal(set) var cuedBeats: [String] = []
    /// The scene's shot list, where it is written as a movie with shots (`[shot.<name>]` tables); nil for any other scene.
    public internal(set) var shots: Shots?
    /// The movie's own expressions, `[expression.<name>]`, by name: each a face table, checked against a sprite's
    /// face set where the sprite names it.
    var expressions: [String: Table] = [:]
    /// Whether a movie's camera shots are drawn as placeholder cards, its number, name, first words and length,
    /// where the camera's picture will go: on where the video is watched, off where a shot's movie is written.
    public internal(set) var cards = false
    /// Set for a cast member drawn alone (`loadDrawing(castMember:)`): the cast member's name, and its text, which is read in the
    /// place of the file of that name. Its shapes then take the cast member file's own addresses, and a time that names
    /// a beat nothing supplies reads as 0 and is noted in `missingBeats`.
    var alone: (name: String, text: String)?
    /// The memory a load was handed (`loadDrawing(…, memory:)`), whose work its cast members' expansion may take.
    var memory: LoadMemory?
    /// The expansion's work, handed to `memory` once the whole load has succeeded.
    var pendingMemory: PendingMemory?
    /// For a cast member drawn alone, the beats its times name that nothing supplied, each read as 0.
    public var missingBeats: Set<String> {
        lock.lock()
        defer { lock.unlock() }
        return missed
    }
    private var missed: Set<String> = []
    private var captures: [Int: CGImage] = [:]
    /// Held around `missed` and `captures`, the two things a frame being drawn may write: frames are drawn on
    /// several threads at once.
    private let lock = NSLock()

    /// Notes a beat a cast member drawn alone names that nothing supplied.
    func miss(_ name: String) {
        lock.lock()
        missed.insert(name)
        lock.unlock()
    }

    public init(width: Double, height: Double, fps: Double, style: Style, bindings: Bindings, folder: URL, lenient: Bool, props: URL? = nil, moves: URL? = nil, fonts: URL? = nil, behaviors: URL? = nil, bingo: URL? = nil) {
        self.width = width; self.height = height; self.fps = fps
        self.style = style; self.bindings = bindings; self.folder = folder; self.lenient = lenient; self.props = props; self.moves = moves; self.fonts = fonts; self.behaviors = behaviors; self.bingo = bingo
    }

    /// A rect a scene named: four numbers written out, or a name the bindings resolve.
    func rect(_ any: Any?, in space: KeyPath<Bindings, [String: [Double]]>, what: String) throws -> [Double] {
        if let a = any as? [Any] {
            let r = a.compactMap { Table.double($0) }
            guard r.count == 4 else { throw LivenError("\(what) is [x, y, w, h] or a name") }
            return r
        }
        guard let name = any as? String else { throw LivenError("\(what) is [x, y, w, h] or a name") }
        if let r = bindings[keyPath: space][name] { return r }
        needs.insert(name)
        if lenient { return [0, 0, 100, 100] }
        let have = bindings[keyPath: space].keys.sorted()
        throw LivenError("\(what) names `\(name)`, which the bindings do not have (they have: \(have.isEmpty ? "nothing" : have.joined(separator: ", ")))")
    }

    /// The frame of the capture at second `t`, decoded once per file.
    func capture(_ t: Double) throws -> CGImage {
        guard let source = bindings.source else { throw LivenError("a `crop` shape needs the capture's frames: the bindings have no `source`") }
        let index = max(0, Int((t * fps).rounded()))
        lock.lock()
        let hit = captures[index]
        lock.unlock()
        if let hit { return hit }
        let path = String(format: source, index)
        guard let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil), let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
            throw LivenError("no capture frame for t = \(t) (\(path))")
        }
        lock.lock()
        defer { lock.unlock() }
        if captures.count > 8 { captures.removeAll() }
        captures[index] = img
        return img
    }
}

/// Who may draw at once, when frames are drawn on several threads. Core Graphics now and then draws a shadow wrongly
/// while another thread, in a context of its own, fills translucent shapes under a clip: nothing of Liven's is shared
/// between the two, and a frame drawn alone is always right (`ExtentTests` holds frames drawn at once to the frames
/// drawn alone). So whatever casts a shadow is drawn `alone`, and everything else `beside` whatever else is.
enum ShadowGate {
    private static let lock: UnsafeMutablePointer<pthread_rwlock_t> = {
        let lock = UnsafeMutablePointer<pthread_rwlock_t>.allocate(capacity: 1)
        pthread_rwlock_init(lock, nil)
        return lock
    }()

    /// Waits until nothing else is being drawn, and holds everything else off until `leave`.
    static func enterAlone() { pthread_rwlock_wrlock(lock) }
    /// Waits until nothing that casts a shadow is being drawn.
    static func enterBeside() { pthread_rwlock_rdlock(lock) }
    static func leave() { pthread_rwlock_unlock(lock) }

    static func alone<T>(_ body: () throws -> T) rethrows -> T {
        enterAlone()
        defer { leave() }
        return try body()
    }

    static func beside<T>(_ body: () throws -> T) rethrows -> T {
        enterBeside()
        defer { leave() }
        return try body()
    }
}

/// A frame to draw in: sRGB with alpha, top left origin, the scene's pixels. With `pixels`, the same frame on that
/// many pixels: the space is still `width` by `height`, scaled to fill them.
public func makeCanvas(_ width: Double, _ height: Double, pixels: (width: Int, height: Int)? = nil) throws -> CGContext {
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    let px = pixels ?? (Int(width), Int(height))
    guard let ctx = CGContext(data: nil, width: px.width, height: px.height, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
        throw LivenError("could not make a \(px.width) × \(px.height) canvas")
    }
    if pixels == nil {
        ctx.translateBy(x: 0, y: height)
        ctx.scaleBy(x: 1, y: -1)
    } else {
        ctx.translateBy(x: 0, y: Double(px.height))
        ctx.scaleBy(x: Double(px.width) / width, y: -Double(px.height) / height)
    }
    ctx.interpolationQuality = .high
    return ctx
}

public func writePNG(_ image: CGImage, to url: URL) throws {
    guard let dest = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil) else { throw LivenError("cannot write \(url.path)") }
    CGImageDestinationAddImage(dest, image, nil)
    guard CGImageDestinationFinalize(dest) else { throw LivenError("cannot write \(url.path)") }
}

/// The ground: the style's color and pattern over the whole frame, at `alpha`.
/// The ground drawn into `rect` alone, as the whole frame's would be there: a movie's split draws it on its half.
public func drawGround(_ ctx: CGContext, _ env: Env, _ alpha: Double, in rect: CGRect) {
    ctx.saveGState()
    defer { ctx.restoreGState() }
    ctx.clip(to: rect)
    drawGround(ctx, env, alpha)
}

public func drawGround(_ ctx: CGContext, _ env: Env, _ alpha: Double) {
    let g = env.style.ground
    if alpha <= 0 || g.pattern == "none" { return }
    let W = env.width, H = env.height
    if let to = g.to {
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        if let gradient = CGGradient(colorsSpace: space, colors: [rgb(g.color, alpha), rgb(to, alpha)] as CFArray, locations: [0, 1]) {
            ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: H), options: [])
        }
    } else {
        ctx.setFillColor(rgb(g.color, alpha))
        ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))
    }
    switch g.pattern {
    case "grid":
        ctx.setStrokeColor(rgb(g.line, alpha * g.lineAlpha))
        ctx.setLineWidth(g.lineWidth)
        var x = g.pitch / 2
        while x < W { ctx.move(to: CGPoint(x: x, y: 0)); ctx.addLine(to: CGPoint(x: x, y: H)); x += g.pitch }
        var y = g.pitch / 2
        while y < H { ctx.move(to: CGPoint(x: 0, y: y)); ctx.addLine(to: CGPoint(x: W, y: y)); y += g.pitch }
        ctx.strokePath()
    case "dots":
        ctx.setFillColor(rgb(g.line, alpha * g.lineAlpha))
        let r = max(g.lineWidth, 1) * 1.5
        var y = g.pitch / 2
        while y < H {
            var x = g.pitch / 2
            while x < W { ctx.fillEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)); x += g.pitch }
            y += g.pitch
        }
    default:
        break
    }
}
