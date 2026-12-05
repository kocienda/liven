import AppKit

/// Any outline, written as SVG path data in `d`. The data is written in the shape's `box`, a space with its origin
/// at the top left and y running down, as an SVG `viewBox` is; the box is scaled to fill the shape's `size`, so an
/// icon written once in a 24-unit box draws at any size. With no `box` the space is the shape's resting `size`, in
/// pixels. A path is painted by the shared paint keys: filled with `color` by `rule`, and stroked; one with no
/// `color` and no `stroke` is a line, stroked in the style's `ink`.
struct PathShape: Shape, Outlined {
    let data: PathData
    /// The space `d` is written in.
    let box: CGSize
    /// True where the scene gave the box, which then sets the shape's aspect when its `size` is one number.
    let boxGiven: Bool
    let rule: CGPathFillRule
    let paint: Paint
    /// How far each corner between two straight segments is rounded, in pixels (`Corners`); 0 is as written. A path
    /// built by `op` rounds the combined outline's, and a morphing one its outline in each frame.
    var radius: Double
    /// For a path built from other shapes in place of `d`: how their outlines combine, and their `id`s in order.
    let op: Op?
    let of: [String]
    /// For a path written through points in place of `d`: its points, how it passes each, and whether it closes.
    let through: Through?
    /// For a cast shade, built with `cast` and `onto` in place of `op` and `of`: how far, in px at the scale its
    /// group stands at, the caster's outline is moved away from the light before it is laid on the receiver's.
    let reach: Double?

    /// How a boolean path combines its operands' outlines, each with the next in turn.
    enum Op: String, CaseIterable {
        case union, subtract, intersect, exclude
    }

    init(_ t: Table, _ env: Env) throws {
        if !t.has("through") {
            for key in ["joins", "closed"] where t.has(key) {
                throw LivenError("\(t.here(key)) needs `through`: it says how a path written through points passes them")
            }
        }
        if t.has("cast") || t.has("onto") || t.has("reach") {
            // A cast shade: the caster moved away from the light, intersected with the receiver, in each frame.
            for key in ["d", "op", "of", "through"] where t.has(key) {
                throw LivenError("\(t.here(key)) beside `cast`: a cast shade is built from the shape it is cast by and the one it falls on, so it takes no `\(key)`")
            }
            let caster = try t.require("cast", try t.string("cast"))
            let receiver = try t.require("onto", try t.string("onto"))
            let r = try t.require("reach", try t.number("reach"))
            guard r > 0, r.isFinite else { throw LivenError("\(t.here("reach")) is how far the shade falls from its caster, in px, more than 0") }
            reach = r
            op = .intersect
            of = [caster, receiver]
            data = PathData(subpaths: [])
            through = nil
        } else if t.has("through") {
            for key in ["d", "op"] where t.has(key) {
                throw LivenError("\(t.here("through")) beside `\(key)`: a path is written with `d`, built with `op` and `of`, or written through points in `through`")
            }
            let written = try Through(t)
            reach = nil
            through = written
            op = nil
            of = []
            data = written.data(written.points)
        } else if let name = try t.string("op") {
            guard let op = Op(rawValue: name) else {
                throw LivenError("\(t.here("op")) is one of \(Op.allCases.map(\.rawValue).joined(separator: ", ")), not `\(name)`")
            }
            if t.has("d") { throw LivenError("\(t.here("op")) beside `d`: a path is written with `d` or built with `op` and `of`") }
            guard let names = t.values["of"] as? [Any], names.count >= 2, names.allSatisfy({ $0 is String }) else {
                throw LivenError("\(t.here("of")) is a list of two or more shapes' `id`s, combined in order")
            }
            self.op = op
            reach = nil
            of = names.map { $0 as! String }
            data = PathData(subpaths: [])
            through = nil
        } else {
            if t.has("of") { throw LivenError("\(t.here("of")) needs `op`: union, subtract, intersect or exclude") }
            op = nil
            reach = nil
            of = []
            through = nil
            let d = try t.require("d", try t.string("d"))
            do {
                data = try PathData(parsing: d)
            } catch let e as PathData.ParseError {
                throw LivenError("\(t.here("d")): \(e)")
            }
        }
        if let b = try t.numbers("box", count: [2]) {
            guard b[0] > 0, b[1] > 0 else { throw LivenError("\(t.here("box")) is a width and a height, both more than 0") }
            box = CGSize(width: b[0], height: b[1])
            boxGiven = true
        } else if let one = Table.double(t.values["size"]) {
            box = CGSize(width: one, height: one)
            boxGiven = false
        } else {
            let wh = try t.numbers("size", count: [2]) ?? [1, 1]
            box = CGSize(width: wh[0], height: wh[1])
            boxGiven = false
        }
        switch try t.string("rule") ?? "nonzero" {
        case "nonzero": rule = .winding
        case "evenodd": rule = .evenOdd
        case let other: throw LivenError("\(t.here("rule")) is nonzero or evenodd, not `\(other)`")
        }
        radius = try Corners.radius(t)
        paint = try Paint(t, env, color: nil)
    }

    var aspect: Double? { boxGiven ? box.height / box.width : nil }

    /// The outline about the shape's origin when it is `w` by `h`.
    func outline(w: Double, h: Double) -> CGPath { outline(data, w: w, h: h) }

    func outline(w: Double, h: Double, geometry: Double) -> CGPath { outline(data, w: w, h: h, geometry: geometry) }

    /// `data`, written in the box, about the shape's origin when it is `w` by `h`, its straight corners rounded by
    /// `radius` times `geometry` in the frame's pixels. A morph hands its blended data here, so the morph pairs the
    /// data as written and the rounding follows it.
    func outline(_ data: PathData, w: Double, h: Double, geometry: Double = 1) -> CGPath {
        guard box.width > 0, box.height > 0 else { return CGMutablePath() }
        let t = CGAffineTransform(translationX: -w / 2, y: -h / 2).scaledBy(x: w / box.width, y: h / box.height)
        return Corners.rounded(data.cgPath(t), radius: radius * geometry)
    }

    /// The outlines combined by `op`, each with the next in order: the first is what the rest are taken from, kept
    /// with, or crossed with. Each outline is filled by its own rule.
    static func combine(_ op: Op, _ outlines: [(path: CGPath, rule: CGPathFillRule)]) -> CGPath {
        guard var out = outlines.first?.path else { return CGMutablePath() }
        var rule = outlines.first!.rule
        for next in outlines.dropFirst() {
            // Each step's result is filled by the nonzero rule, as Core Graphics' operations make it.
            let a = out.normalized(using: rule)
            switch op {
            case .union: out = a.union(next.path, using: next.rule)
            case .subtract: out = a.subtracting(next.path, using: next.rule)
            case .intersect: out = a.intersection(next.path, using: next.rule)
            case .exclude: out = a.symmetricDifference(next.path, using: next.rule)
            }
            rule = .winding
        }
        return out
    }

    func extent(_ f: ShapeFrame, _ env: Env) -> CGRect? {
        let box = (f.path ?? outline(f.outline ?? data, w: f.w, h: f.h, geometry: f.geometry)).boundingBox
        guard !box.isNull, !box.isInfinite else { return nil }
        // A bent outline strays no farther than its amplitude from the outline as written.
        let reach = paint.at(f).reach + (f.wobble?.amplitude ?? 0)
        return box.insetBy(dx: -reach, dy: -reach)
    }

    func draw(_ ctx: CGContext, _ f: ShapeFrame, _ env: Env) throws {
        // The outline is in the frame's pixels before it is stroked, so the stroke's width is too, whatever the box.
        let base = f.path ?? outline(f.outline ?? data, w: f.w, h: f.h, geometry: f.geometry)
        let path = f.wobble.map { $0.displace(base) } ?? base
        let paint = self.paint.at(f)
        paint.fill(ctx, path, rule: rule, w: f.w, h: f.h)
        paint.stroke(ctx, path, w: f.w, h: f.h, drawn: f.drawn)
    }

    func ops(_ f: ShapeFrame, _ env: Env) throws -> [PaintOp] {
        let base = f.path ?? outline(f.outline ?? data, w: f.w, h: f.h, geometry: f.geometry)
        let path = f.wobble.map { $0.displace(base) } ?? base
        return paint.at(f).ops(path, rule: rule, f)
    }
}
