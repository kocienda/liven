import CoreGraphics
import LivenEngine

extension Paint {
    /// What `fill` paints: `path` filled by `rule`, where the shape has a fill. A gradient spans the box `w` by `h`
    /// about the origin.
    func fillOps(_ path: CGPath, rule: CGPathFillRule = .winding, w: Double, h: Double) -> [PaintOp] {
        guard let fill else { return [] }
        return [.fill(path, rule: rule, ink: fill, box: CGSize(width: w, height: h))]
    }

    /// What `stroke` paints: the line down `path` as far as `drawn` has revealed it, then the core down the same
    /// part, each with this paint's cap, join and dash and measured in `lineSpace`. Nothing for no stroke, and for
    /// a width a formula has held to 0.
    func strokeOps(_ path: CGPath, w: Double, h: Double, drawn: Double = 1) -> [PaintOp] {
        guard let stroke, width > 0 else { return [] }
        var path = path
        if drawn < 1 {
            guard let part = PathMeasure(path).trimmed(to: drawn) else { return [] }
            path = part
        }
        let box = CGSize(width: w, height: h)
        var ops: [PaintOp] = [.stroke(path, StrokeStyle(width: width, cap: cap, join: join, dash: dash), ink: stroke, box: box, lineSpace: lineSpace)]
        if let core {
            ops.append(.stroke(path, StrokeStyle(width: coreWidth, cap: cap, join: join, dash: dash), ink: core, box: box, lineSpace: lineSpace))
        }
        return ops
    }

    /// An outlined shape's marks: its fill, then its stroke.
    func ops(_ path: CGPath, rule: CGPathFillRule = .winding, _ f: ShapeFrame) -> [PaintOp] {
        fillOps(path, rule: rule, w: f.w, h: f.h) + strokeOps(path, w: f.w, h: f.h, drawn: f.drawn)
    }
}
