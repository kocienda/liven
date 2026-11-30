import CoreGraphics
import Foundation

/// An SVG drawing converted once into a cast member file of `path` shapes, which is then ordinary scene text: edited point
/// by point, restyled, drawn on and morphed. It is a conversion, not a picture format, so the engine keeps one
/// renderer.
///
/// The reader is Foundation's `XMLParser`. It takes the elements `svg`, `g`, `path`, `rect`, `circle`, `ellipse`,
/// `line`, `polyline`, `polygon`, `use`, `defs`, `linearGradient`, `radialGradient` and `clipPath`; the `transform`
/// attribute, flattened into each path's coordinates; and `fill`, `stroke`, `stroke-width`, `stroke-linecap`,
/// `stroke-linejoin`, `stroke-dasharray`, `fill-rule` and `opacity` (with `fill-opacity`, `stroke-opacity` and
/// `color`), as attributes or in an inline `style`, inherited as SVG inherits them.
///
/// The viewBox is the cast member's space, one unit to a pixel, its center the cast member's origin. Each element drawn is one
/// `path` whose `box` and `size` are its own bounds, so its `d` is written one unit to a pixel, a gradient spans the
/// element as SVG's default `objectBoundingBox` does, and the canvas selects it at its own outline. Colors come in as
/// hex literals, `#rrggbbaa` where an opacity is below 1; a gradient as an inline gradient, at the angle its ends
/// make; a `clipPath` as a hidden `path` with an `id`, named by the `clip` of each shape it clipped. No shape casts the
/// style's shadow, as nothing in an SVG does.
///
/// What it cannot carry is counted by element and reported: text, images, filters, masks, patterns, markers,
/// symbols, stylesheets, animation and anything else, each counted once where it stands in the file. Elements of
/// other namespaces (an editor's own) and `title`, `desc` and `metadata` draw nothing and are passed over.
public struct SVGImport {
    /// The cast member file's text.
    public let text: String
    /// Each shape's keys, in order, as the cast member writes them: what a scene's group of the drawing is made from.
    public let entries: [[(String, Any)]]
    /// How many shapes it holds, the clipping outlines among them.
    public let shapes: Int
    /// The viewBox's size: the cast member's size, in pixels.
    public let size: CGSize
    /// What could not be carried, by element (or by what of it), with how many, in order of name.
    public let skipped: [(what: String, count: Int)]

    /// The lines the import ends with: what was written and what was not carried.
    public var report: [String] {
        let made = "\(shapes) shape\(shapes == 1 ? "" : "s") in a box of \(SVGImport.number(size.width)) × \(SVGImport.number(size.height))"
        if skipped.isEmpty { return [made, "everything in the drawing was carried"] }
        return [made, "not carried: " + skipped.map { "\($0.what) ×\($0.count)" }.joined(separator: ", ")]
    }

    public init(contentsOf url: URL) throws {
        try self.init(data: try Data(contentsOf: url), named: url.lastPathComponent)
    }

    /// `name` is the drawing's file name, which the cast member's note gives.
    public init(data: Data, named name: String) throws {
        let tree = SVGTree()
        let parser = XMLParser(data: data)
        parser.shouldProcessNamespaces = true
        parser.shouldResolveExternalEntities = false
        parser.delegate = tree
        guard parser.parse(), let root = tree.root else {
            let why = parser.parserError.map { "\($0.localizedDescription)" } ?? "it holds no element"
            throw LivenError("\(name) is not an SVG drawing that can be read: \(why) (line \(parser.lineNumber))")
        }
        guard root.name == "svg" else { throw LivenError("\(name) is not an SVG drawing: its first element is <\(root.qualified)>, not <svg>") }
        var reader = Reader(root: root)
        reader.read()
        let box = reader.viewBox()
        size = box.size
        skipped = reader.skipped.keys.sorted().map { ($0, reader.skipped[$0]!) }

        var file = try SceneFile(text: "about = \(try SceneFile.write("Imported from \(name)"))\n")
        let center = CGPoint(x: box.midX, y: box.midY)
        entries = reader.pending.map { $0.keys(about: center) }
        for e in entries { try file.append(e, to: "shape") }
        text = file.text
        shapes = reader.pending.count
    }

    /// A number as the cast member writes it: to two places, a whole one as an integer.
    static func number(_ x: Double) -> String {
        let r = (x * 100).rounded() / 100
        if r == 0 { return "0" }
        if r == r.rounded(), abs(r) < 1e15 { return String(Int(r)) }
        return String(r)
    }

    /// A number as a value to write: to two places, a whole one as an integer.
    static func value(_ x: Double) -> Any {
        let r = (x * 100).rounded() / 100
        if r == r.rounded(), abs(r) < 1e15 { return Int(r) }
        return r
    }
}

/// An element of the drawing: its local name ("" for one of another namespace), its attributes and its children.
final class SVGNode {
    let name: String
    let qualified: String
    let attrs: [String: String]
    var children: [SVGNode] = []

    init(name: String, qualified: String, attrs: [String: String]) {
        self.name = name
        self.qualified = qualified
        self.attrs = attrs
    }

    /// An attribute by its local name, whatever prefix it was written with (`href` and `xlink:href`).
    func attr(_ local: String) -> String? {
        if let v = attrs[local] { return v }
        return attrs.first { $0.key.hasSuffix(":" + local) }?.value
    }
}

/// The parser's delegate, which builds the tree.
final class SVGTree: NSObject, XMLParserDelegate {
    static let namespace = "http://www.w3.org/2000/svg"
    var root: SVGNode?
    var stack: [SVGNode] = []

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName: String?, attributes: [String: String] = [:]) {
        let ours = namespaceURI == nil || namespaceURI == "" || namespaceURI == SVGTree.namespace
        let node = SVGNode(name: ours ? elementName : "", qualified: qualifiedName ?? elementName, attrs: attributes)
        if let parent = stack.last { parent.children.append(node) } else if root == nil { root = node }
        stack.append(node)
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName: String?) {
        stack.removeLast()
    }
}

/// A shape waiting to be written, its outline in the viewBox's units: once every element is read, the viewBox is
/// known (it may be the drawing's own bounds) and each shape is placed about its center.
struct SVGPending {
    var data: PathData
    /// The keys between `box` and `at`: its paint, its rule, its clip.
    var paint: [(String, Any)]
    var id: String?

    func keys(about center: CGPoint) -> [(String, Any)] {
        let b = data.cgPath().boundingBoxOfPath
        let w = (b.width * 100).rounded() / 100 < 0.01 ? 1 : (b.width * 100).rounded() / 100
        let h = (b.height * 100).rounded() / 100 < 0.01 ? 1 : (b.height * 100).rounded() / 100
        let at = [(b.midX - center.x) * 100, (b.midY - center.y) * 100].map { $0.rounded() / 100 }
        // The box's top left, where `d` starts counting.
        let shift = CGAffineTransform(translationX: -(at[0] + center.x - w / 2), y: -(at[1] + center.y - h / 2))
        var out: [(String, Any)] = [("kind", "path")]
        if let id { out.append(("id", id)) }
        out.append(("d", data.applying(shift).written))
        out.append(("box", [SVGImport.value(w), SVGImport.value(h)]))
        out += paint
        // An SVG casts no shadow, so none of its shapes casts the style's.
        if id == nil { out.append(("shadow", false)) }
        out.append(("at", at.map { SVGImport.value($0) }))
        out.append(("size", [SVGImport.value(w), SVGImport.value(h)]))
        return out
    }
}

/// Where an element is drawn from: its transform to the viewBox, the paint it inherits, its group's opacity and the
/// clip it is drawn inside.
struct SVGContext {
    var ctm = CGAffineTransform.identity
    var paint: [String: String] = [:]
    var opacity = 1.0
    var clip: String?
    var depth = 0
}

struct Reader {
    let root: SVGNode
    var ids: [String: SVGNode] = [:]
    var pending: [SVGPending] = []
    var skipped: [String: Int] = [:]
    /// Each clip's shape by the clipPath and the transform it was drawn in, so a clip used twice is written once.
    var clips: [String: String] = [:]
    /// The elements counted already, so one drawn twice through `use` is counted once.
    var counted = Set<ObjectIdentifier>()

    static let inherited: Set<String> = ["fill", "stroke", "stroke-width", "stroke-linecap", "stroke-linejoin", "stroke-dasharray", "fill-rule", "fill-opacity", "stroke-opacity", "color", "clip-rule"]
    static let presentation: Set<String> = inherited.union(["opacity", "clip-path", "stop-color", "stop-opacity", "mask", "filter"])
    /// Elements that draw nothing and carry nothing.
    static let silent: Set<String> = ["", "title", "desc", "metadata"]
    /// Elements drawn only where something names them.
    static let referenced: Set<String> = ["defs", "linearGradient", "radialGradient", "clipPath"]
    static let drawn: Set<String> = ["path", "rect", "circle", "ellipse", "line", "polyline", "polygon"]

    init(root: SVGNode) {
        self.root = root
        func index(_ n: SVGNode) {
            if let id = n.attrs["id"], ids[id] == nil { ids[id] = n }
            n.children.forEach(index)
        }
        index(root)
    }

    mutating func read() {
        var c = SVGContext()
        c.paint = inheritedPaint(of: root, into: [:])
        if let o = number(properties(root)["opacity"]) { c.opacity = min(max(o, 0), 1) }
        for child in root.children { walk(child, c) }
        // What the reader does not take, wherever it stands: defs hold filters and masks a drawing names.
        countUntaken(root)
    }

    mutating func skip(_ what: String) { skipped[what, default: 0] += 1 }

    /// Counts once each element the reader does not take, not looking inside it.
    mutating func countUntaken(_ n: SVGNode) {
        for child in n.children {
            if Reader.silent.contains(child.name) { continue }
            if child.name == "stop", ["linearGradient", "radialGradient"].contains(n.name) { continue }
            if Reader.drawn.contains(child.name) || Reader.referenced.contains(child.name) || ["svg", "g", "use"].contains(child.name) {
                countUntaken(child)
            } else {
                skip(child.name)
            }
        }
    }

    /// The element's presentation values: its attributes, then its inline `style`, which wins.
    func properties(_ n: SVGNode) -> [String: String] {
        var out: [String: String] = [:]
        for (k, v) in n.attrs where Reader.presentation.contains(k) { out[k] = v.trimmingCharacters(in: .whitespaces) }
        if let style = n.attrs["style"] {
            for decl in style.split(separator: ";") {
                let kv = decl.split(separator: ":", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                guard kv.count == 2, Reader.presentation.contains(kv[0]) else { continue }
                out[kv[0]] = kv[1].replacingOccurrences(of: "!important", with: "").trimmingCharacters(in: .whitespaces)
            }
        }
        return out
    }

    func inheritedPaint(of n: SVGNode, into paint: [String: String]) -> [String: String] {
        var p = paint
        for (k, v) in properties(n) where Reader.inherited.contains(k) && v != "inherit" { p[k] = v }
        return p
    }

    mutating func walk(_ n: SVGNode, _ outer: SVGContext) {
        guard !Reader.silent.contains(n.name), !Reader.referenced.contains(n.name) else { return }
        guard Reader.drawn.contains(n.name) || ["svg", "g", "use"].contains(n.name) else { return }
        guard outer.depth < 64 else { return }
        var c = outer
        c.depth += 1
        let own = properties(n)
        c.paint = inheritedPaint(of: n, into: outer.paint)
        if let o = number(own["opacity"]) { c.opacity *= min(max(o, 0), 1) }
        if let t = n.attrs["transform"] { c.ctm = Reader.transform(t).concatenating(c.ctm) }
        if let ref = Reader.url(own["clip-path"]) {
            if outer.clip != nil { skip("clip-path within a clip-path") }
            c.clip = clipShape(ref, ctm: c.ctm)
        }
        switch n.name {
        case "svg":
            // A drawing inside the drawing stands at its x and y; its own viewBox is not taken.
            c.ctm = CGAffineTransform(translationX: length(n.attrs["x"], .x), y: length(n.attrs["y"], .y)).concatenating(c.ctm)
            if n.attrs["viewBox"] != nil { skip("viewBox of an inner svg") }
            for child in n.children { walk(child, c) }
        case "g":
            for child in n.children { walk(child, c) }
        case "use":
            guard let id = Reader.fragment(n.attr("href")), let target = ids[id] else { skip("use of nothing"); return }
            c.ctm = CGAffineTransform(translationX: length(n.attrs["x"], .x), y: length(n.attrs["y"], .y)).concatenating(c.ctm)
            walk(target, c)
        default:
            guard let data = geometry(n), !data.subpaths.isEmpty else { return }
            emit(data.applying(c.ctm), c, n, filled: n.name != "line")
        }
    }

    /// The outline an element draws, in its own space.
    mutating func geometry(_ n: SVGNode) -> PathData? {
        func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }
        switch n.name {
        case "path":
            guard let d = n.attrs["d"] else { return nil }
            do { return try PathData(parsing: d) } catch {
                if !counted.contains(ObjectIdentifier(n)) { counted.insert(ObjectIdentifier(n)); skip("path whose d cannot be read") }
                return nil
            }
        case "rect":
            let x = length(n.attrs["x"], .x), y = length(n.attrs["y"], .y)
            let w = length(n.attrs["width"], .x), h = length(n.attrs["height"], .y)
            guard w > 0, h > 0 else { return nil }
            var rx = n.attrs["rx"].map { length($0, .x) }, ry = n.attrs["ry"].map { length($0, .y) }
            if rx == nil { rx = ry }
            if ry == nil { ry = rx }
            let a = min(max(rx ?? 0, 0), w / 2), b = min(max(ry ?? 0, 0), h / 2)
            guard a > 0, b > 0 else {
                return PathData(subpaths: [.init(start: p(x, y), segments: [.line(p(x + w, y)), .line(p(x + w, y + h)), .line(p(x, y + h))], closed: true)])
            }
            let k = 0.5522847498
            let segs: [PathData.Segment] = [
                .line(p(x + w - a, y)),
                .cubic(p(x + w - a + k * a, y), p(x + w, y + b - k * b), p(x + w, y + b)),
                .line(p(x + w, y + h - b)),
                .cubic(p(x + w, y + h - b + k * b), p(x + w - a + k * a, y + h), p(x + w - a, y + h)),
                .line(p(x + a, y + h)),
                .cubic(p(x + a - k * a, y + h), p(x, y + h - b + k * b), p(x, y + h - b)),
                .line(p(x, y + b)),
                .cubic(p(x, y + b - k * b), p(x + a - k * a, y), p(x + a, y)),
            ]
            return PathData(subpaths: [.init(start: p(x + a, y), segments: segs, closed: true)])
        case "circle", "ellipse":
            let cx = length(n.attrs["cx"], .x), cy = length(n.attrs["cy"], .y)
            let rx = n.name == "circle" ? length(n.attrs["r"], .diagonal) : length(n.attrs["rx"], .x)
            let ry = n.name == "circle" ? rx : length(n.attrs["ry"], .y)
            guard rx > 0, ry > 0 else { return nil }
            let k = 0.5522847498
            let segs: [PathData.Segment] = [
                .cubic(p(cx + rx, cy + k * ry), p(cx + k * rx, cy + ry), p(cx, cy + ry)),
                .cubic(p(cx - k * rx, cy + ry), p(cx - rx, cy + k * ry), p(cx - rx, cy)),
                .cubic(p(cx - rx, cy - k * ry), p(cx - k * rx, cy - ry), p(cx, cy - ry)),
                .cubic(p(cx + k * rx, cy - ry), p(cx + rx, cy - k * ry), p(cx + rx, cy)),
            ]
            return PathData(subpaths: [.init(start: p(cx + rx, cy), segments: segs, closed: true)])
        case "line":
            return PathData(subpaths: [.init(start: p(length(n.attrs["x1"], .x), length(n.attrs["y1"], .y)), segments: [.line(p(length(n.attrs["x2"], .x), length(n.attrs["y2"], .y)))])])
        case "polyline", "polygon":
            let v = Reader.numbers(n.attrs["points"] ?? "")
            guard v.count >= 4 else { return nil }
            let pts = stride(from: 0, to: v.count - 1, by: 2).map { p(v[$0], v[$0 + 1]) }
            return PathData(subpaths: [.init(start: pts[0], segments: pts.dropFirst().map { .line($0) }, closed: n.name == "polygon")])
        default:
            return nil
        }
    }

    /// Writes one element's outline as a shape with its paint, unless it would draw nothing.
    mutating func emit(_ data: PathData, _ c: SVGContext, _ n: SVGNode, filled: Bool) {
        let p = c.paint
        let bounds = data.cgPath().boundingBoxOfPath
        guard !bounds.isNull else { return }
        let fillOpacity = c.opacity * clamped(number(p["fill-opacity"]) ?? 1)
        let strokeOpacity = c.opacity * clamped(number(p["stroke-opacity"]) ?? 1)
        let fill = filled ? paint(p["fill"] ?? "black", opacity: fillOpacity, current: p["color"], bounds: bounds, ctm: c.ctm) : nil
        let scale = sqrt(abs(c.ctm.a * c.ctm.d - c.ctm.b * c.ctm.c))
        let width = (number(p["stroke-width"]) ?? 1) * scale
        let stroke = width > 0 ? paint(p["stroke"] ?? "none", opacity: strokeOpacity, current: p["color"], bounds: bounds, ctm: c.ctm) : nil
        guard fill != nil || stroke != nil else { return }
        var keys: [(String, Any)] = []
        if let fill { keys.append(("color", fill)) }
        if let stroke {
            keys.append(("stroke", stroke))
            keys.append(("stroke_width", SVGImport.value(width)))
            let cap = p["stroke-linecap"] ?? "butt"
            if ["butt", "square"].contains(cap) { keys.append(("cap", cap)) }
            let join = p["stroke-linejoin"] ?? "miter"
            if ["miter", "bevel"].contains(join) { keys.append(("join", join)) } else if join == "miter-clip" || join == "arcs" { keys.append(("join", "miter")) }
            if let dash = p["stroke-dasharray"], dash != "none" {
                var v = Reader.numbers(dash).map { max($0, 0) * scale }
                if v.count % 2 == 1 { v += v }
                if v.contains(where: { $0 > 0 }) { keys.append(("dash", v.map { SVGImport.value($0) })) }
            }
        }
        if filled, fill != nil, p["fill-rule"] == "evenodd" { keys.append(("rule", "evenodd")) }
        if let clip = c.clip { keys.append(("clip", clip)) }
        pending.append(SVGPending(data: data, paint: keys, id: nil))
    }

    /// The hidden outline a `clipPath` stands for, drawn in `ctm`, and its `id`; nil where there is nothing to clip to.
    mutating func clipShape(_ ref: String, ctm: CGAffineTransform) -> String? {
        let key = "\(ref) \(ctm.a) \(ctm.b) \(ctm.c) \(ctm.d) \(ctm.tx) \(ctm.ty)"
        if let name = clips[key] { return name }
        guard let node = ids[ref], node.name == "clipPath" else { skip("clip-path naming no clipPath"); return nil }
        if node.attrs["clipPathUnits"] == "objectBoundingBox" { skip("clipPath in objectBoundingBox units"); return nil }
        var base = ctm
        if let t = node.attrs["transform"] { base = Reader.transform(t).concatenating(base) }
        var subpaths: [PathData.Subpath] = []
        var evenOdd = false
        func gather(_ n: SVGNode, _ t: CGAffineTransform, _ depth: Int, _ reader: inout Reader) {
            guard depth < 16 else { return }
            var t = t
            if let own = n.attrs["transform"] { t = Reader.transform(own).concatenating(t) }
            if n.name == "use" {
                guard let id = Reader.fragment(n.attr("href")), let target = reader.ids[id] else { return }
                t = CGAffineTransform(translationX: reader.length(n.attrs["x"], .x), y: reader.length(n.attrs["y"], .y)).concatenating(t)
                gather(target, t, depth + 1, &reader)
            } else if Reader.drawn.contains(n.name), let d = reader.geometry(n) {
                subpaths += d.applying(t).subpaths
                if reader.properties(n)["clip-rule"] == "evenodd" { evenOdd = true }
            }
        }
        for child in node.children { gather(child, base, 0, &self) }
        guard !subpaths.isEmpty else { skip("empty clipPath"); return nil }
        let name = "clip-\(clips.count + 1)"
        clips[key] = name
        pending.append(SVGPending(data: PathData(subpaths: subpaths), paint: [("hide", true)] + (evenOdd ? [("rule", "evenodd")] : []), id: name))
        return name
    }

    /// A paint as the cast member writes it: a hex color, or an inline gradient's keys; nil for none.
    mutating func paint(_ value: String, opacity: Double, current: String?, bounds: CGRect, ctm: CGAffineTransform) -> Any? {
        let v = value.trimmingCharacters(in: .whitespaces)
        if v.hasPrefix("url(") {
            let close = v.firstIndex(of: ")") ?? v.endIndex
            let fallback = v[v.index(after: close == v.endIndex ? v.startIndex : close)...].trimmingCharacters(in: .whitespaces)
            if let id = Reader.url(v), let node = ids[id], ["linearGradient", "radialGradient"].contains(node.name) {
                return gradient(node, opacity: opacity, bounds: bounds, ctm: ctm)
            }
            if !fallback.isEmpty { return paint(fallback, opacity: opacity, current: current, bounds: bounds, ctm: ctm) }
            if let id = Reader.url(v), let node = ids[id] {
                if !counted.contains(ObjectIdentifier(node)) { counted.insert(ObjectIdentifier(node)); skip("paint of a \(node.name)") }
            }
            return nil
        }
        return color(v, opacity: opacity, current: current)
    }

    /// A color as `#rrggbb`, with its opacity as two more digits where it is below 1; nil for none.
    mutating func color(_ value: String, opacity: Double, current: String?) -> String? {
        let v = value.trimmingCharacters(in: .whitespaces).lowercased()
        if v == "none" || v == "transparent" { return nil }
        if v == "currentcolor" { return color(current ?? "black", opacity: opacity, current: nil) }
        guard let (r, g, b, a) = Reader.rgba(v) else {
            skip("color `\(value)`")
            return Reader.hex(0, 0, 0, opacity)
        }
        let alpha = a * opacity
        if alpha <= 0 { return nil }
        return Reader.hex(r, g, b, alpha)
    }

    static func hex(_ r: Double, _ g: Double, _ b: Double, _ a: Double) -> String {
        let c = [r, g, b].map { Int((min(max($0, 0), 1) * 255).rounded()) }
        let s = String(format: "#%02x%02x%02x", c[0], c[1], c[2])
        let alpha = Int((min(max(a, 0), 1) * 255).rounded())
        return alpha >= 255 ? s : s + String(format: "%02x", alpha)
    }

    /// An inline gradient: its stops, then its angle or that it is radial.
    mutating func gradient(_ node: SVGNode, opacity: Double, bounds: CGRect, ctm: CGAffineTransform) -> Any? {
        // A gradient takes the attributes and the stops of the one its `href` names that it does not give itself.
        var chain = [node]
        while chain.count < 8, let id = Reader.fragment(chain.last!.attr("href")), let next = ids[id], ["linearGradient", "radialGradient"].contains(next.name), !chain.contains(where: { $0 === next }) {
            chain.append(next)
        }
        func attr(_ k: String) -> String? { chain.lazy.compactMap { $0.attrs[k] }.first }
        let stopNodes = chain.first { $0.children.contains { $0.name == "stop" } }?.children.filter { $0.name == "stop" } ?? []
        var stops: [(Double, String)] = []
        var last = 0.0
        for s in stopNodes {
            let sp = properties(s)
            var at = Reader.fraction(s.attrs["offset"] ?? sp["offset"]) ?? 0
            at = max(min(max(at, 0), 1), last)
            last = at
            let o = clamped(number(sp["stop-opacity"]) ?? 1)
            let c = color(sp["stop-color"] ?? "black", opacity: 1, current: nil) ?? "#00000000"
            stops.append((at, withOpacity(c, opacity * o)))
        }
        guard !stops.isEmpty else { return nil }
        if stops.count == 1 { return stops[0].1 }
        var keys: [(String, Any)] = []
        if stops.count == 2, stops[0].0 == 0, stops[1].0 == 1 {
            keys = [("from", stops[0].1), ("to", stops[1].1)]
        } else {
            keys = [("stops", stops.map { [SVGImport.value($0.0), $0.1] as [Any] })]
        }
        if node.name == "radialGradient" {
            keys.append(("radial", true))
            return keys
        }
        let user = attr("gradientUnits") == "userSpaceOnUse"
        func end(_ k: String, _ fallback: Double) -> Double {
            guard let s = attr(k) else { return fallback }
            if user { return length(s, k.hasPrefix("x") ? .x : .y) }
            return Reader.fraction(s) ?? fallback
        }
        var v = CGPoint(x: end("x2", 1) - end("x1", 0), y: end("y2", 0) - end("y1", 0))
        if let t = attr("gradientTransform") {
            let m = Reader.transform(t)
            v = CGPoint(x: m.a * v.x + m.c * v.y, y: m.b * v.x + m.d * v.y)
        }
        if user {
            v = CGPoint(x: ctm.a * v.x + ctm.c * v.y, y: ctm.b * v.x + ctm.d * v.y)
        } else {
            v = CGPoint(x: v.x * bounds.width, y: v.y * bounds.height)
        }
        let angle = v.x == 0 && v.y == 0 ? 0 : atan2(v.y, v.x) * 180 / .pi
        keys.append(("angle", SVGImport.value(angle)))
        return keys
    }

    /// A hex color with its opacity multiplied by `o`.
    func withOpacity(_ hex: String, _ o: Double) -> String {
        let digits = hex.dropFirst()
        let v = UInt32(digits.prefix(6), radix: 16) ?? 0
        let a = digits.count == 8 ? Double(UInt32(digits.suffix(2), radix: 16) ?? 255) / 255 : 1
        return Reader.hex(Double((v >> 16) & 255) / 255, Double((v >> 8) & 255) / 255, Double(v & 255) / 255, a * o)
    }

    func clamped(_ x: Double) -> Double { min(max(x, 0), 1) }

    // MARK: The drawing's space

    /// The viewBox, else the drawing's `width` and `height` from 0, else the bounds of what was drawn.
    func viewBox() -> CGRect {
        let v = Reader.numbers(root.attrs["viewBox"] ?? "")
        if v.count == 4, v[2] > 0, v[3] > 0 { return CGRect(x: v[0], y: v[1], width: v[2], height: v[3]) }
        if let w = Reader.plain(root.attrs["width"]), let h = Reader.plain(root.attrs["height"]), w > 0, h > 0 { return CGRect(x: 0, y: 0, width: w, height: h) }
        let all = pending.map { $0.data.cgPath().boundingBoxOfPath }.reduce(CGRect.null) { $0.union($1) }
        return all.isNull ? CGRect(x: 0, y: 0, width: 100, height: 100) : all
    }

    var base: CGSize {
        let v = Reader.numbers(root.attrs["viewBox"] ?? "")
        if v.count == 4, v[2] > 0, v[3] > 0 { return CGSize(width: v[2], height: v[3]) }
        return CGSize(width: Reader.plain(root.attrs["width"]) ?? 100, height: Reader.plain(root.attrs["height"]) ?? 100)
    }

    enum Axis { case x, y, diagonal }

    /// A length in user units: a number, in `px` or none, or a share of the viewBox.
    func length(_ s: String?, _ axis: Axis) -> Double {
        guard let s = s?.trimmingCharacters(in: .whitespaces), !s.isEmpty else { return 0 }
        if s.hasSuffix("%"), let n = Double(s.dropLast()) {
            let b = base
            switch axis {
            case .x: return n / 100 * b.width
            case .y: return n / 100 * b.height
            case .diagonal: return n / 100 * hypot(b.width, b.height) / 2.0.squareRoot()
            }
        }
        return Reader.plain(s) ?? 0
    }

    func number(_ s: String?) -> Double? { Reader.plain(s) }

    /// A number with no unit or `px`.
    static func plain(_ s: String?) -> Double? {
        guard var t = s?.trimmingCharacters(in: .whitespaces) else { return nil }
        if t.hasSuffix("px") { t.removeLast(2) }
        return Double(t)
    }

    /// A place from 0 to 1, written as a number or a percentage.
    static func fraction(_ s: String?) -> Double? {
        guard let t = s?.trimmingCharacters(in: .whitespaces) else { return nil }
        if t.hasSuffix("%") { return Double(t.dropLast()).map { $0 / 100 } }
        return Double(t)
    }

    /// The numbers of a list, split at commas and spaces and before a sign, as SVG writes them.
    static func numbers(_ s: String) -> [Double] {
        var out: [Double] = []
        var word = ""
        func flush() {
            if let v = Double(word) { out.append(v) }
            word = ""
        }
        var previous: Character = " "
        for ch in s {
            if ch == "," || ch.isWhitespace {
                flush()
            } else if (ch == "-" || ch == "+"), !word.isEmpty, previous != "e", previous != "E" {
                flush()
                word.append(ch)
            } else if ch == ".", word.contains("."), !word.contains("e"), !word.contains("E") {
                flush()
                word.append(ch)
            } else {
                word.append(ch)
            }
            previous = ch
        }
        flush()
        return out
    }

    /// `url(#id)`'s id.
    static func url(_ s: String?) -> String? {
        guard let s = s?.trimmingCharacters(in: .whitespaces), s.hasPrefix("url("), let close = s.firstIndex(of: ")") else { return nil }
        var inner = s[s.index(s.startIndex, offsetBy: 4)..<close].trimmingCharacters(in: .whitespaces)
        inner = inner.trimmingCharacters(in: CharacterSet(charactersIn: "'\""))
        return fragment(inner)
    }

    /// `#id`'s id.
    static func fragment(_ s: String?) -> String? {
        guard let s = s?.trimmingCharacters(in: .whitespaces), s.hasPrefix("#"), s.count > 1 else { return nil }
        return String(s.dropFirst())
    }

    /// A `transform` list as one transform, its first item applied last, as SVG composes them.
    static func transform(_ s: String) -> CGAffineTransform {
        var out = CGAffineTransform.identity
        var rest = Substring(s)
        while let open = rest.firstIndex(of: "("), let close = rest[open...].firstIndex(of: ")") {
            let name = rest[..<open].trimmingCharacters(in: CharacterSet.whitespaces.union(CharacterSet(charactersIn: ",")))
            let v = numbers(String(rest[rest.index(after: open)..<close]))
            rest = rest[rest.index(after: close)...]
            var t = CGAffineTransform.identity
            switch name {
            case "matrix" where v.count == 6: t = CGAffineTransform(a: v[0], b: v[1], c: v[2], d: v[3], tx: v[4], ty: v[5])
            case "translate" where !v.isEmpty: t = CGAffineTransform(translationX: v[0], y: v.count > 1 ? v[1] : 0)
            case "scale" where !v.isEmpty: t = CGAffineTransform(scaleX: v[0], y: v.count > 1 ? v[1] : v[0])
            case "rotate" where !v.isEmpty:
                let r = v[0] * .pi / 180
                t = CGAffineTransform(rotationAngle: r)
                if v.count == 3 {
                    t = CGAffineTransform(translationX: -v[1], y: -v[2]).concatenating(t).concatenating(CGAffineTransform(translationX: v[1], y: v[2]))
                }
            case "skewX" where !v.isEmpty: t = CGAffineTransform(a: 1, b: 0, c: tan(v[0] * .pi / 180), d: 1, tx: 0, ty: 0)
            case "skewY" where !v.isEmpty: t = CGAffineTransform(a: 1, b: tan(v[0] * .pi / 180), c: 0, d: 1, tx: 0, ty: 0)
            default: break
            }
            // In `a b`, b is applied to a point first.
            out = t.concatenating(out)
        }
        return out
    }

    /// A CSS color as components from 0 to 1, with its alpha; nil where it is not one.
    static func rgba(_ v: String) -> (Double, Double, Double, Double)? {
        if v.hasPrefix("#") {
            let h = Array(v.dropFirst())
            guard h.allSatisfy({ $0.isHexDigit }) else { return nil }
            func pair(_ s: [Character]) -> Double { Double(UInt32(String(s), radix: 16) ?? 0) / 255 }
            switch h.count {
            case 3, 4:
                let c = h.map { pair([$0, $0]) }
                return (c[0], c[1], c[2], h.count == 4 ? c[3] : 1)
            case 6, 8:
                let c = stride(from: 0, to: h.count, by: 2).map { pair(Array(h[$0...$0 + 1])) }
                return (c[0], c[1], c[2], h.count == 8 ? c[3] : 1)
            default:
                return nil
            }
        }
        if v.hasPrefix("rgb"), let open = v.firstIndex(of: "("), let close = v.lastIndex(of: ")") {
            let parts = v[v.index(after: open)..<close].split(whereSeparator: { $0 == "," || $0 == " " || $0 == "/" }).map(String.init)
            guard parts.count >= 3 else { return nil }
            func channel(_ s: String) -> Double? { s.hasSuffix("%") ? Double(s.dropLast()).map { $0 / 100 } : Double(s).map { $0 / 255 } }
            guard let r = channel(parts[0]), let g = channel(parts[1]), let b = channel(parts[2]) else { return nil }
            let a = parts.count > 3 ? (fraction(parts[3]) ?? 1) : 1
            return (r, g, b, a)
        }
        guard let hex = named[v] else { return nil }
        return rgba(hex)
    }

    /// CSS's named colors.
    static let named: [String: String] = [
        "aliceblue": "#f0f8ff", "antiquewhite": "#faebd7", "aqua": "#00ffff", "aquamarine": "#7fffd4", "azure": "#f0ffff",
        "beige": "#f5f5dc", "bisque": "#ffe4c4", "black": "#000000", "blanchedalmond": "#ffebcd", "blue": "#0000ff",
        "blueviolet": "#8a2be2", "brown": "#a52a2a", "burlywood": "#deb887", "cadetblue": "#5f9ea0", "chartreuse": "#7fff00",
        "chocolate": "#d2691e", "coral": "#ff7f50", "cornflowerblue": "#6495ed", "cornsilk": "#fff8dc", "crimson": "#dc143c",
        "cyan": "#00ffff", "darkblue": "#00008b", "darkcyan": "#008b8b", "darkgoldenrod": "#b8860b", "darkgray": "#a9a9a9",
        "darkgreen": "#006400", "darkgrey": "#a9a9a9", "darkkhaki": "#bdb76b", "darkmagenta": "#8b008b", "darkolivegreen": "#556b2f",
        "darkorange": "#ff8c00", "darkorchid": "#9932cc", "darkred": "#8b0000", "darksalmon": "#e9967a", "darkseagreen": "#8fbc8f",
        "darkslateblue": "#483d8b", "darkslategray": "#2f4f4f", "darkslategrey": "#2f4f4f", "darkturquoise": "#00ced1", "darkviolet": "#9400d3",
        "deeppink": "#ff1493", "deepskyblue": "#00bfff", "dimgray": "#696969", "dimgrey": "#696969", "dodgerblue": "#1e90ff",
        "firebrick": "#b22222", "floralwhite": "#fffaf0", "forestgreen": "#228b22", "fuchsia": "#ff00ff", "gainsboro": "#dcdcdc",
        "ghostwhite": "#f8f8ff", "gold": "#ffd700", "goldenrod": "#daa520", "gray": "#808080", "green": "#008000",
        "greenyellow": "#adff2f", "grey": "#808080", "honeydew": "#f0fff0", "hotpink": "#ff69b4", "indianred": "#cd5c5c",
        "indigo": "#4b0082", "ivory": "#fffff0", "khaki": "#f0e68c", "lavender": "#e6e6fa", "lavenderblush": "#fff0f5",
        "lawngreen": "#7cfc00", "lemonchiffon": "#fffacd", "lightblue": "#add8e6", "lightcoral": "#f08080", "lightcyan": "#e0ffff",
        "lightgoldenrodyellow": "#fafad2", "lightgray": "#d3d3d3", "lightgreen": "#90ee90", "lightgrey": "#d3d3d3", "lightpink": "#ffb6c1",
        "lightsalmon": "#ffa07a", "lightseagreen": "#20b2aa", "lightskyblue": "#87cefa", "lightslategray": "#778899", "lightslategrey": "#778899",
        "lightsteelblue": "#b0c4de", "lightyellow": "#ffffe0", "lime": "#00ff00", "limegreen": "#32cd32", "linen": "#faf0e6",
        "magenta": "#ff00ff", "maroon": "#800000", "mediumaquamarine": "#66cdaa", "mediumblue": "#0000cd", "mediumorchid": "#ba55d3",
        "mediumpurple": "#9370db", "mediumseagreen": "#3cb371", "mediumslateblue": "#7b68ee", "mediumspringgreen": "#00fa9a", "mediumturquoise": "#48d1cc",
        "mediumvioletred": "#c71585", "midnightblue": "#191970", "mintcream": "#f5fffa", "mistyrose": "#ffe4e1", "moccasin": "#ffe4b5",
        "navajowhite": "#ffdead", "navy": "#000080", "oldlace": "#fdf5e6", "olive": "#808000", "olivedrab": "#6b8e23",
        "orange": "#ffa500", "orangered": "#ff4500", "orchid": "#da70d6", "palegoldenrod": "#eee8aa", "palegreen": "#98fb98",
        "paleturquoise": "#afeeee", "palevioletred": "#db7093", "papayawhip": "#ffefd5", "peachpuff": "#ffdab9", "peru": "#cd853f",
        "pink": "#ffc0cb", "plum": "#dda0dd", "powderblue": "#b0e0e6", "purple": "#800080", "rebeccapurple": "#663399",
        "red": "#ff0000", "rosybrown": "#bc8f8f", "royalblue": "#4169e1", "saddlebrown": "#8b4513", "salmon": "#fa8072",
        "sandybrown": "#f4a460", "seagreen": "#2e8b57", "seashell": "#fff5ee", "sienna": "#a0522d", "silver": "#c0c0c0",
        "skyblue": "#87ceeb", "slateblue": "#6a5acd", "slategray": "#708090", "slategrey": "#708090", "snow": "#fffafa",
        "springgreen": "#00ff7f", "steelblue": "#4682b4", "tan": "#d2b48c", "teal": "#008080", "thistle": "#d8bfd8",
        "tomato": "#ff6347", "turquoise": "#40e0d0", "violet": "#ee82ee", "wheat": "#f5deb3", "white": "#ffffff",
        "whitesmoke": "#f5f5f5", "yellow": "#ffff00", "yellowgreen": "#9acd32",
    ]
}

extension PathData {
    /// The outline with every point carried through `t`; a cubic's control points go with it, so the curve does too.
    func applying(_ t: CGAffineTransform) -> PathData {
        PathData(subpaths: subpaths.map { sub in
            PathData.Subpath(start: sub.start.applying(t), segments: sub.segments.map { s in
                switch s {
                case .line(let p): return .line(p.applying(t))
                case .quad(let c, let p): return .quad(c.applying(t), p.applying(t))
                case .cubic(let a, let b, let p): return .cubic(a.applying(t), b.applying(t), p.applying(t))
                }
            }, closed: sub.closed)
        })
    }

    /// The outline as `d` text, absolute, each number to two places.
    var written: String {
        var words: [String] = []
        func pt(_ p: CGPoint) -> String { "\(SVGImport.number(p.x)) \(SVGImport.number(p.y))" }
        for sub in subpaths {
            words.append("M \(pt(sub.start))")
            for s in sub.segments {
                switch s {
                case .line(let p): words.append("L \(pt(p))")
                case .quad(let c, let p): words.append("Q \(pt(c)) \(pt(p))")
                case .cubic(let a, let b, let p): words.append("C \(pt(a)) \(pt(b)) \(pt(p))")
                }
            }
            if sub.closed { words.append("Z") }
        }
        return words.joined(separator: " ")
    }
}
