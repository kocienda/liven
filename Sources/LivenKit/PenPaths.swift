import CoreGraphics
import CoreText
import Foundation

/// A text written by hand (`pen = "hand"`), with its pen path written out into the scene as a `path` it can be
/// corrected in: a hidden `path` holding the line the pen travels, one subpath a stroke in the order it is written,
/// with the text's `draw` moved onto it; and on the text, a `trace` naming that path, `trace_width` wide enough to
/// show every part of every letter once the line is drawn. The text keeps its font and its letters; what is written
/// is a line worked out from its outlines, so a font whose file restricts it is refused, as Convert to Paths is
/// (`FontEmbedding`). Writing by hand as it is draws frames and writes nothing of the font, and is not gated.
///
/// A letter the rules wipe on is written as a line that runs up and down its box from left to right, which the
/// trace reveals as the wipe does. The path takes the text's place and motion: its `at` or `corner`, its box as its
/// `size`, its `tilt`, `skew`, `pivot`, `in`, `on` and `index`, and its moves, so its line stays over the letters.
public struct PenPaths {
    /// The path's `id`.
    public let id: String
    /// How many strokes it holds.
    public let strokes: Int
    /// How many letters are wiped on rather than written.
    public let wiped: Int
    /// The text's address; the path is written just before it, so the text's own address is one on once written.
    public let text: SceneFile.Address

    let entry: Int
    let words: String
    let path: [(String, Any)]
    /// The text's keys to take away, and those to set.
    let removed: [String]
    let traced: [(String, Any)]
    let source: String?

    /// The name of the conversion.
    public static let name = "Convert to Pen Path"

    /// The line that says what was made.
    public var report: String {
        "Wrote the pen path of `\(words)` as the hidden path `\(id)`: \(strokes) stroke\(strokes == 1 ? "" : "s")"
            + (wiped == 0 ? "" : ", \(wiped) letter\(wiped == 1 ? "" : "s") wiped on") + "; the text now traces it."
    }

    /// The text at `address` of `file`, as `drawing`, the scene read from that file, sets it.
    public init(_ address: SceneFile.Address, in file: SceneFile, drawing: Drawing) throws {
        try self.init(address, in: file, drawing: drawing, embedding: { FontEmbedding(font: $0) })
    }

    init(_ address: SceneFile.Address, in file: SceneFile, drawing: Drawing, embedding: (CTFont) -> FontEmbedding) throws {
        let doing = PenPaths.name
        guard address.steps.count == 2, case .key("shape") = address.steps[0], case .index(let n) = address.steps[1],
              let scene = drawing as? Scene, let actor = scene.actors.first(where: { $0.address == address }),
              let raw = file.value(at: address) as? [String: Any] else {
            throw LivenError("\(doing) takes a `text` among the scene's own `[[shape]]` entries, and `\(address)` is not one")
        }
        guard let word = actor.shape as? Word else {
            throw LivenError("`\(address)` is a `\(actor.kind)`: \(doing) takes a `text`")
        }
        if let why = Scene.framedTextRefusal(actor, address: address, doing: doing) { throw LivenError(why) }
        guard !actor.draws.isEmpty, actor.draws.allSatisfy(\.hand) else {
            throw LivenError("`\(address)` is not written by hand: \(doing) takes a `text` whose `draw` has `pen = \"hand\"`, or `enter = \"handwrite\"`")
        }
        // The keys that make its draw, which leave the text for the path: they must be the entry's own.
        let drawKeys = ["draw", "enter", "leave"].filter { key in
            key == "draw" ? raw["draw"] != nil : actor.draws.contains { $0.named?.key == key }
        }
        guard drawKeys.allSatisfy({ raw[$0] != nil }) else {
            throw LivenError("`\(address)` takes its `draw` from its template: \(doing) moves the draw onto the path, so write it on the text itself first")
        }
        guard raw["trace"] == nil else {
            throw LivenError("`\(address)` already traces `\(raw["trace"]!)`: a text traces one line, and \(doing) would give it its pen path's")
        }
        // The license first: nothing of a restricted font's outlines is read.
        try TextPaths.gate(word, h: actor.h, doing: doing, embedding: embedding)
        let letters = word.handLetters(h: actor.h)
        guard !letters.isEmpty else {
            throw LivenError("`\(address)` has no letters to write: none of the characters of its `text` has contours")
        }

        // The pen's width: wide enough at its widest that every letter is whole once its line is drawn.
        let widest = letters.flatMap { $0.pen.strokes.flatMap(\.radii) }.max() ?? actor.h * 0.05
        let width = (2 * widest * Word.handReach * 100).rounded(.up) / 100
        // The text's box, with the pen's line in its space: its top left is where `d` starts counting.
        let w = actor.w, h = actor.h
        func local(_ p: CGPoint) -> CGPoint {
            CGPoint(x: ((p.x + w / 2) * 100).rounded() / 100, y: ((p.y + h / 2) * 100).rounded() / 100)
        }
        let line = CGMutablePath()
        var count = 0, wiped = 0
        for letter in letters {
            if letter.pen.wipe {
                // Up and down the box from its left, a little closer than the pen is wide.
                let box = letter.outline.boundingBoxOfPath
                let step = max(width * 0.8, 1)
                var x = box.minX, down = true
                line.move(to: local(CGPoint(x: x, y: box.minY)))
                while true {
                    line.addLine(to: local(CGPoint(x: x, y: down ? box.maxY : box.minY)))
                    down.toggle()
                    guard x < box.maxX else { break }
                    x = min(x + step, box.maxX)
                    line.addLine(to: local(CGPoint(x: x, y: down ? box.minY : box.maxY)))
                }
                count += 1
                wiped += 1
                continue
            }
            for s in letter.pen.strokes where !s.points.isEmpty {
                line.move(to: local(s.points[0]))
                // A dot is one point: it is written as a line its own width long.
                if s.points.count == 1 { line.addLine(to: local(CGPoint(x: s.points[0].x + 0.01, y: s.points[0].y))) }
                for p in s.points.dropFirst() { line.addLine(to: local(p)) }
                count += 1
            }
        }

        // The keys as the engine read them: a template's under the shape's own.
        var base: [String: Any] = [:]
        if let like = raw["like"] as? String, let templates = drawing.env.referral?.templates ?? file.value(at: "template") as? [String: Any],
           let t = try? Templates.resolve(like, in: Table(templates, path: "template"), missing: { LivenError("") }) { base = t }
        let values = deepMerge(base, raw)

        let ids = Set(((file.value(at: "shape") as? [[String: Any]]) ?? []).compactMap { $0["id"] as? String })
        let groups = Set(((file.value(at: "group") as? [String: Any]) ?? [:]).keys)
        let stem = (values["id"] as? String).map { "\($0)-pen" } ?? TextPaths.name(for: word.asWritten + " pen", taken: [])
        var name = stem, k = 2
        while ids.contains(name) || groups.contains(name) {
            name = "\(stem)-\(k)"
            k += 1
        }

        var e: [(String, Any)] = [("kind", "path"), ("id", name), ("hide", true), ("fill", false), ("d", PathData(line).written),
                                  ("box", [SVGImport.value(w), SVGImport.value(h)])]
        if let corner = values["corner"] { e.append(("corner", corner)) } else if let at = values["at"] { e.append(("at", at)) }
        e.append(("size", [SVGImport.value(w), SVGImport.value(h)]))
        for key in ["tilt", "skew", "pivot", "in", "on", "index", "fly", "appear", "move", "accent", "exit"] {
            if let v = values[key] { e.append((key, v)) }
        }
        for key in ["enter", "leave"] where !drawKeys.contains(key) {
            if let v = values[key] { e.append((key, v)) }
        }
        // The draw, as the engine read it, its times worked out.
        let draws: [[String: Any]] = actor.draws.map { d in
            var t: [String: Any] = ["at": SVGImport.value(d.at), "dur": SVGImport.value(d.dur)]
            if d.from != 0 { t["from"] = SVGImport.value(d.from) }
            if d.to != 1 { t["to"] = SVGImport.value(d.to) }
            if d.stagger != 0 { t["stagger"] = SVGImport.value(d.stagger) }
            t["ease"] = d.ease?.written ?? "in-out-cubic"
            return t
        }
        e.append(("draw", draws.count == 1 ? draws[0] : draws))

        id = name
        strokes = count
        self.wiped = wiped
        text = SceneFile.Address([.key("shape"), .index(n + 1)])
        entry = n
        words = word.asWritten
        path = e
        removed = drawKeys
        traced = [("trace", name), ("trace_width", SVGImport.value(width))]
        source = file.written(at: address)
    }

    /// Writes it: the path just before the text among the shapes, the draw taken off the text, and the trace on it.
    public func apply(to file: inout SceneFile) throws {
        let at = SceneFile.Address([.key("shape"), .index(entry)])
        guard let count = (file.value(at: "shape") as? [Any])?.count, entry < count, file.written(at: at) == source else {
            throw LivenError("`\(at)` is no longer the text `\(words)`")
        }
        for key in removed { try file.remove(at: SceneFile.Address(at.steps + [.key(key)])) }
        for (key, value) in traced { try file.set(value, at: SceneFile.Address(at.steps + [.key(key)])) }
        try file.append(path, to: "shape")
        try file.move(SceneFile.Address([.key("shape"), .index(count)]), to: entry)
    }
}
