import AppKit

/// One group of a still: the scene as it stands at `t`, scaled about the frame's centre line, with the height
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
    /// A fade of the whole drawing off the picture under it, which the composer applies: when, and for how long.
    var fadeOut: (at: Double, dur: Double)? { get }
    /// Lines for `liven check`: what is in the scene and when.
    var summary: [String] { get }
    func image(at t: Double, panels: [Panel]) throws -> CGImage
    func writeFrame(at t: Double, to url: URL) throws
}

public extension Drawing {
    var fadeOut: (at: Double, dur: Double)? { nil }
    var frames: Int { Int((until * env.fps).rounded(.up)) + 1 }
    /// The files it was drawn from: the scene, its style file, its props and pictures (`Env.sources`).
    var sources: [URL] { env.sources }
    func writeFrame(at t: Double, to url: URL) throws { try writePNG(try image(at: t, panels: []), to: url) }

    /// What a caller needs to lay the frames over a movie, as one line of JSON.
    var report: String {
        var d: [String: Any] = ["size": [Int(env.width), Int(env.height)], "fps": env.fps, "frames": frames, "until": until, "needs": env.needs.sorted()]
        if let f = fadeOut { d["fade"] = ["at": f.at, "dur": f.dur] }
        let data = try! JSONSerialization.data(withJSONObject: d, options: [.sortedKeys])
        return String(data: data, encoding: .utf8)!
    }
}

/// A scene file read into a drawing: its style resolved, its shapes built, its bindings checked. `props` is the
/// folder its props are in; with none, they are in `props/` beside the scene file.
public func loadDrawing(scene url: URL, style styleName: String? = nil, styles: URL? = nil, props: URL? = nil, bindings: Bindings = Bindings(), lenient: Bool = false) throws -> Drawing {
    let text = try String(contentsOf: url, encoding: .utf8)
    return try loadDrawing(text: text, at: url, style: styleName, styles: styles, props: props, bindings: bindings, lenient: lenient)
}

/// A scene's text read into a drawing as if it were the file at `url`: its props, pictures and `.json`-ness are
/// found from there. An editor draws an edit this way before it is saved.
public func loadDrawing(text: String, at url: URL, style styleName: String? = nil, styles: URL? = nil, props: URL? = nil, bindings: Bindings = Bindings(), lenient: Bool = false) throws -> Drawing {
    let values: [String: Any]
    if url.pathExtension == "json" {
        guard let d = try JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any] else { throw LivenError("\(url.path) is not a JSON object") }
        values = d
    } else {
        values = try TOML.parse(text)
    }
    let t = Table(values, path: "")
    let look = try t.table("style")
    let style = try Style.load(name: try styleName ?? look?.string("name") ?? "tug", dir: styles, overrides: look?.values ?? [:])
    let size = try t.numbers("size", count: [2]) ?? [1080, 1920]
    var bound = bindings
    if let cells = try t.table("cells") {
        for k in cells.values.keys where bound.cells[k] == nil {
            bound.cells[k] = try cells.require(k, try cells.numbers(k, count: [4]))
        }
    }
    let env = Env(width: size[0], height: size[1], fps: try t.number("fps", or: 30), style: style, bindings: bound, folder: url.deletingLastPathComponent(), lenient: lenient, props: props)
    env.sources = [url] + (style.file.map { [$0] } ?? [])
    switch try t.string("choreography") ?? "scene" {
    case "scene": return try Scene(t, env)
    case "pile": return try Pile(t, env)
    case let other: throw LivenError("no choreography `\(other)` (there are: scene, pile)")
    }
}
