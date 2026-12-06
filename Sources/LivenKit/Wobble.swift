import CoreGraphics
import Foundation

/// One shape's hand in one frame: how far its outline strays, which shape it is, and which redraw the frame is in.
///
/// A style with a `[drawing] wobble` draws an outline true at rest and redrawn by a hand while its thing moves, as Tooled did (`Presets/tooled/docs/tooled.md`, "Wobble").
/// The bend is a smooth field of position in the shape's own space, seeded by the shape and the redraw, so every
/// path made from one outline (its body, its light edge, a clip that names it, a text whole or glyph by glyph) is
/// bent the same, and the bend is held while the thing travels within a redraw. Nothing here reads the clock, the
/// machine or a frame drawn before: the same `Wobble` gives the same path on every run.
struct Wobble: Equatable {
    /// How far a point may stray, in pixels of the shape's own space.
    var amplitude: Double
    /// A number of the shape's own (`Scene.wobbleSeed`), so each outline of a thing bends its own way.
    var seed: Double
    /// The redraw this frame is in.
    var step: Double

    /// Redraws a second, about: a whole number of frames is held between two.
    static let rate = 8.0
    /// Pixels between the field's lattice points: the scale at which the bend changes along an outline.
    static let cell = 32.0
    /// The longest piece of an outline bent as one, in pixels: a longer line or curve is cut into equal pieces no
    /// longer than this before it is bent, so a long straight side bends along its length as a hand's would and
    /// does not only move at its ends.
    static let piece = cell / 2
    /// The motion at which the bend reaches the style's whole value: a speed in px a second, a turn in degrees a
    /// second, and a change of size as the rate of its log a second. The ramp is linear below each.
    static let brisk = (speed: 240.0, turn: 120.0, scale: 0.6)

    /// The frames one redraw is held for at `fps`: 4 at 30, 3 at 24, 8 at 60, never less than 1.
    static func hold(fps: Double) -> Int {
        max(1, Int((fps / rate).rounded()))
    }

    /// The redraw the time `t` falls in at `fps`, a function of `t` and `fps` alone.
    static func step(at t: Double, fps: Double) -> Int {
        Int((t * fps / Double(hold(fps: fps)) + 1e-9).rounded(.down))
    }

    /// The time the redraw `step` begins at.
    static func start(of step: Int, fps: Double) -> Double {
        Double(step * hold(fps: fps)) / fps
    }

    /// How far the point `p` strays: each component bilinear value noise over the lattice, eased by the smoothstep
    /// cubic, scaled by the amplitude and never longer than it.
    func offset(_ p: CGPoint) -> CGVector {
        let x = Double(p.x) / Wobble.cell, y = Double(p.y) / Wobble.cell
        let i = x.rounded(.down), j = y.rounded(.down)
        let fx = Bingo.smoothstep(0, 1, x - i), fy = Bingo.smoothstep(0, 1, y - j)
        func component(_ c: Double) -> Double {
            func corner(_ di: Double, _ dj: Double) -> Double { Bingo.rand([seed, step, i + di, j + dj, c]) * 2 - 1 }
            let low = corner(0, 0) + (corner(1, 0) - corner(0, 0)) * fx
            let high = corner(0, 1) + (corner(1, 1) - corner(0, 1)) * fx
            return low + (high - low) * fy
        }
        var dx = component(0) * amplitude, dy = component(1) * amplitude
        let length = (dx * dx + dy * dy).squareRoot()
        if length > amplitude, length > 0 {
            dx *= amplitude / length
            dy *= amplitude / length
        }
        return CGVector(dx: dx, dy: dy)
    }

    /// `path` with every line and curve longer than `piece` cut into equal pieces no longer than it: the same
    /// outline, with an anchor wherever the bend may change. A curve is cut by de Casteljau, so each piece's handles
    /// lie along the curve and a cut is a smooth join; a cut line becomes curves lying along it, for the same
    /// reason; a subpath's closing side is cut as a line is.
    static func split(_ path: CGPath) -> CGPath {
        let out = CGMutablePath()
        var current = CGPoint.zero, start = CGPoint.zero
        func between(_ a: CGPoint, _ b: CGPoint, _ t: CGFloat) -> CGPoint { CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t) }
        func far(_ a: CGPoint, _ b: CGPoint) -> Double { Double(hypot(b.x - a.x, b.y - a.y)) }
        func pieces(_ length: Double) -> Int { length.isFinite ? min(4096, max(1, Int((length / piece).rounded(.up)))) : 1 }
        func line(to p: CGPoint) {
            let n = pieces(far(current, p))
            // A line left whole stays a line. One that is cut is cut into curves that lie along it, each with its
            // handles a third of the way in, so once bent the pieces join smoothly and no cut shows as a corner.
            guard n > 1 else { return out.addLine(to: p) }
            for k in 1...n {
                let a = CGFloat(k - 1) / CGFloat(n), b = CGFloat(k) / CGFloat(n)
                out.addCurve(to: between(current, p, b), control1: between(current, p, a + (b - a) / 3), control2: between(current, p, b - (b - a) / 3))
            }
        }
        path.applyWithBlock { element in
            let e = element.pointee
            switch e.type {
            case .moveToPoint:
                out.move(to: e.points[0])
                current = e.points[0]; start = current
            case .addLineToPoint:
                line(to: e.points[0])
                current = e.points[0]
            case .addQuadCurveToPoint:
                var a = current, c = e.points[0]
                let p = e.points[1]
                let n = pieces(far(a, c) + far(c, p))
                for k in 0..<(n - 1) {
                    // Cut the first of the pieces left off the front of what remains.
                    let t = 1 / CGFloat(n - k)
                    let ac = between(a, c, t), cp = between(c, p, t), mid = between(ac, cp, t)
                    out.addQuadCurve(to: mid, control: ac)
                    a = mid; c = cp
                }
                out.addQuadCurve(to: p, control: c)
                current = p
            case .addCurveToPoint:
                var a = current, c1 = e.points[0], c2 = e.points[1]
                let p = e.points[2]
                let n = pieces(far(a, c1) + far(c1, c2) + far(c2, p))
                for k in 0..<(n - 1) {
                    let t = 1 / CGFloat(n - k)
                    let ab = between(a, c1, t), bc = between(c1, c2, t), cd = between(c2, p, t)
                    let abc = between(ab, bc, t), bcd = between(bc, cd, t), mid = between(abc, bcd, t)
                    out.addCurve(to: mid, control1: ab, control2: abc)
                    a = mid; c1 = bcd; c2 = cd
                }
                out.addCurve(to: p, control1: c1, control2: c2)
                current = p
            case .closeSubpath:
                if far(current, start) > piece { line(to: start) }
                out.closeSubpath()
                current = start
            @unknown default:
                break
            }
        }
        return out
    }

    /// `path` bent by the field, once its long lines and curves are cut into pieces (`split`). Each anchor moves by
    /// the offset at its own place; a cubic's first handle moves with
    /// the anchor it leaves and its second with the anchor it reaches, a quadratic's handle by the mean of the two,
    /// so a corner stays a corner and a smooth join stays smooth. An amplitude of 0 gives `path` itself.
    func displace(_ path: CGPath) -> CGPath {
        guard amplitude > 0 else { return path }
        let out = CGMutablePath()
        var current = CGPoint.zero, start = CGPoint.zero
        func moved(_ p: CGPoint, by v: CGVector) -> CGPoint { CGPoint(x: p.x + v.dx, y: p.y + v.dy) }
        Wobble.split(path).applyWithBlock { element in
            let e = element.pointee
            switch e.type {
            case .moveToPoint:
                let p = e.points[0]
                out.move(to: moved(p, by: offset(p)))
                current = p; start = p
            case .addLineToPoint:
                let p = e.points[0]
                out.addLine(to: moved(p, by: offset(p)))
                current = p
            case .addQuadCurveToPoint:
                let c = e.points[0], p = e.points[1]
                let a = offset(current), b = offset(p)
                out.addQuadCurve(to: moved(p, by: b), control: moved(c, by: CGVector(dx: (a.dx + b.dx) / 2, dy: (a.dy + b.dy) / 2)))
                current = p
            case .addCurveToPoint:
                let c1 = e.points[0], c2 = e.points[1], p = e.points[2]
                let b = offset(p)
                out.addCurve(to: moved(p, by: b), control1: moved(c1, by: offset(current)), control2: moved(c2, by: b))
                current = p
            case .closeSubpath:
                out.closeSubpath()
                current = start
            @unknown default:
                break
            }
        }
        return out
    }
}
