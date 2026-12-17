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
    /// The capture's frames as a shoot films them, each file with its time in seconds, sorted by time: a frame is kept
    /// only when the window changed, so the times are uneven and the frame at a time is the latest at or before it.
    /// Read in place of `source` where the bindings have them.
    public var frames: [(path: String, time: Double)] = []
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

    /// Whether `url` is a shoot bundle: a folder holding `shoot.json`.
    public static func isShootBundle(_ url: URL) -> Bool {
        var folder: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &folder), folder.boolValue else { return false }
        return FileManager.default.fileExists(atPath: url.appendingPathComponent("shoot.json").path)
    }

    /// The bindings a shoot bundle gives, read from its `shoot.json`. With `s` the pictures' own scale where the bundle
    /// holds pictures and else the window's, `(fw, fh)` its frame's size and `o` the pictures' origin or `[0, 0]`, each
    /// anchor `[x, y, w, h]` (window points) is cut from `[o.x + x·s, o.y + y·s, w·s, h·s]` and `point` is `s`. The
    /// frames are the pictures' `frames` in their `folder`, each at its time in perform seconds. The bundle does not
    /// know where the window is drawn in a movie's frame, so the caller gives that as `view`, `[vx, vy, vw, vh]` in
    /// frame pixels, and each anchor's cell is `[vx + x·vw/fw, vy + y·vh/fh, w·vw/fw, h·vh/fh]`; with no view there
    /// are no cells. Read here with no knowledge of the shoot module, which writes it.
    public init(shoot folder: URL, view: [Double]?) throws {
        let url = folder.appendingPathComponent("shoot.json")
        let where_ = "the shoot bundle \(folder.path)"
        let data: Data
        do { data = try Data(contentsOf: url) } catch { throw LivenError("\(where_) has no readable shoot.json") }
        guard let d = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { throw LivenError("\(where_): shoot.json is not a JSON object") }
        guard let version = Table.double(d["shoot"]) else { throw LivenError("\(where_): `shoot` is missing; it gives the bundle's version") }
        guard version == 1 else { throw LivenError("\(where_): `shoot` is \(version == version.rounded() ? String(Int(version)) : String(version)); this Liven reads version 1") }
        func numbers(_ any: Any?, count: Int, _ field: String) throws -> [Double] {
            let list = any as? [Any] ?? []
            let r = list.compactMap { Table.double($0) }
            guard r.count == count, list.count == count else { throw LivenError("\(where_): `\(field)` is \(count) numbers") }
            return r
        }
        guard let window = d["window"] as? [String: Any] else { throw LivenError("\(where_): `window` is missing") }
        guard let s = Table.double(window["scale"]), s > 0 else { throw LivenError("\(where_): `window.scale` is a positive number") }
        let frame = try numbers(window["frame"], count: 4, "window.frame")
        let (fw, fh) = (frame[2], frame[3])
        var origin = [0.0, 0.0]
        var scale = s
        source = nil
        frames = []
        if let pictures = d["pictures"], !(pictures is NSNull) {
            guard let p = pictures as? [String: Any] else { throw LivenError("\(where_): `pictures` is an object or null") }
            if let o = p["origin"] { origin = try numbers(o, count: 2, "pictures.origin") }
            if let given = p["scale"] {
                guard let ps = Table.double(given), ps > 0 else { throw LivenError("\(where_): `pictures.scale` is a positive number") }
                scale = ps
            }
            if let pattern = p["source"] {
                guard let text = pattern as? String, !text.isEmpty else { throw LivenError("\(where_): `pictures.source` is a non-empty string") }
                source = text.hasPrefix("/") ? text : folder.appendingPathComponent(text).path
            }
            if let list = p["frames"] {
                guard let entries = list as? [[String: Any]] else { throw LivenError("\(where_): `pictures.frames` is a list of {file, time}") }
                let base = folder.appendingPathComponent(p["folder"] as? String ?? "")
                frames = try entries.map { entry in
                    guard let file = entry["file"] as? String, !file.isEmpty, let time = Table.double(entry["time"]) else {
                        throw LivenError("\(where_): each of `pictures.frames` is {file, time}")
                    }
                    return (base.appendingPathComponent(file).path, time)
                }.sorted { $0.1 < $1.1 }
            }
        }
        let anchors = d["anchors"] as? [String: Any] ?? [:]
        if d["anchors"] != nil, !(d["anchors"] is [String: Any]) { throw LivenError("\(where_): `anchors` is an object") }
        var rects: [String: [Double]] = [:]
        for (name, value) in anchors {
            guard let a = value as? [String: Any] else { throw LivenError("\(where_): `anchors.\(name)` is an object") }
            rects[name] = try numbers(a["rect"], count: 4, "anchors.\(name).rect")
        }
        if let view {
            guard view.count == 4, view[2] > 0, view[3] > 0 else { throw LivenError("a shoot view is four numbers, x,y,w,h, with w and h positive") }
            guard fw > 0, fh > 0 else { throw LivenError("\(where_): `window.frame` has no size, so no view can be mapped from it") }
        }
        point = scale
        crops = rects.mapValues { r in [origin[0] + r[0] * scale, origin[1] + r[1] * scale, r[2] * scale, r[3] * scale] }
        cells = view.map { v in
            rects.mapValues { r in [v[0] + r[0] * v[2] / fw, v[1] + r[1] * v[3] / fh, r[2] * v[2] / fw, r[3] * v[3] / fh] }
        } ?? [:]
    }
}

/// What one render needs beside the scene: the frame, the look, and the bindings.
public final class Env {
    public let width: Double, height: Double
    public let fps: Double
    /// The look. `Scene.init` swaps it for a far thing's pulled style while it reads that thing (`reading(in:_:)`).
    public internal(set) var style: Style
    public var bindings: Bindings
    /// Whether a cast member's formulas are worked out on the flat program where the movie is read
    /// (`BingoCompiling`), read on the loading thread when the render is made, since the expansion runs on workers.
    let compiles = BingoCompiling.isOn
    /// Whether a cast member's kept `let`s are shared between uses whose inputs to each are the same (`KeptSharing`),
    /// read on the loading thread when the render is made, as `compiles` is.
    let sharesKept = KeptSharing.isOn
    /// The workers a cast member's kept `let`s are worked out on in waves (`Bingo.Scope.keptTable`): the load's
    /// `Cores.workers`, read on the loading thread when the render is made, since a worker never reads it.
    let keptWorkers = Cores.workers
    /// The carriage the movie's style gives a thing a named move moves (`Scene.standingCarriage`), set as the movie
    /// is read and before anything of it is expanded.
    var standing: [Any] = []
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
    /// The movie's own camera, where it states one. Nil is a flat movie, unless a shot states its own.
    var camera: SceneCamera?
    /// Each shot's camera by its index among the movie's shots, where the shot or the movie states one and the
    /// shot is one Liven draws.
    var shotCameras: [Int: SceneCamera] = [:]
    /// The camera written for the shot at `shot`, or outside every shot (nil) the movie's.
    func camera(ofShot shot: Int?) -> SceneCamera? {
        guard let shot else { return camera }
        return shotCameras[shot]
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
        let index: Int
        let path: String
        if !bindings.frames.isEmpty {
            // The latest frame at or before `t`, the first before every frame's time.
            let frames = bindings.frames
            var low = 0, high = frames.count
            while low < high {
                let mid = (low + high) / 2
                if frames[mid].time <= t { low = mid + 1 } else { high = mid }
            }
            index = max(0, low - 1)
            path = frames[index].path
        } else {
            guard let source = bindings.source else { throw LivenError("a `crop` shape needs the capture's frames: the bindings have no `source` or `frames`") }
            index = max(0, Int((t * fps).rounded()))
            path = String(format: source, index)
        }
        lock.lock()
        let hit = captures[index]
        lock.unlock()
        if let hit { return hit }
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
