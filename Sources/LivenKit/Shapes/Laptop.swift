import AppKit

/// An open laptop seen from in front and a little above: the lid facing the viewer, and under it the keyboard deck
/// as a trapezoid that widens toward the front edge. `tip` is the share of the box's height the deck takes, so a
/// larger one tips the laptop further toward the viewer. The lid is `Laptop.lid` of the box wide and its screen is
/// inset `Laptop.bezel` of the box's width; the screen is the part `screen`, which is how a scene places a window
/// on it.
struct Laptop: Shape {
    static let lid = 0.8
    static let bezel = 0.03

    let body: CGColor
    let screen: CGColor
    let tip: Double

    init(_ t: Table, _ env: Env) throws {
        body = try env.style.color(try t.string("color") ?? "gray")
        screen = try env.style.color(try t.string("screen") ?? "ink")
        tip = try t.number("tip", or: 0.24)
        guard tip >= 0, tip <= 0.6 else { throw LivenError("a laptop's `tip` is from 0 to 0.6") }
    }

    /// The lid's lines for a laptop `w` by `h` about the origin: its top, the hinge, half its width, the bezel.
    /// `draw` and `parts` both read them here, so the screen a scene anchors on is the screen that is drawn.
    private func lidLines(w: Double, h: Double) -> (top: Double, hinge: Double, lidHalf: Double, b: Double) {
        let top = -h / 2, bottom = h / 2
        let hinge = bottom - h * tip
        let lidHalf = w * Laptop.lid / 2
        let b = w * Laptop.bezel
        return (top, hinge, lidHalf, b)
    }

    private func screenRect(w: Double, h: Double) -> CGRect {
        let (top, hinge, lidHalf, b) = lidLines(w: w, h: h)
        return CGRect(x: -lidHalf + b, y: top + b, width: 2 * (lidHalf - b), height: hinge - top - 2 * b)
    }

    func parts(w: Double, h: Double) -> [String: CGRect] { ["screen": screenRect(w: w, h: h)] }

    func draw(_ ctx: CGContext, _ f: ShapeFrame, _ env: Env) throws {
        let w = f.w, h = f.h
        let (top, hinge, lidHalf, _) = lidLines(w: w, h: h)
        let bottom = h / 2
        let lip = w * 0.02
        let front = bottom - lip
        let r = w * 0.03
        let body = f.tint?.color?.flat ?? self.body

        // The lid, run on under the deck so its lower corners are covered.
        ctx.setFillColor(body)
        ctx.addPath(CGPath(roundedRect: CGRect(x: -lidHalf, y: top, width: 2 * lidHalf, height: hinge - top + r), cornerWidth: r, cornerHeight: r, transform: nil))
        ctx.fillPath()
        ctx.setFillColor(screen)
        ctx.addPath(CGPath(roundedRect: screenRect(w: w, h: h), cornerWidth: r * 0.3, cornerHeight: r * 0.3, transform: nil))
        ctx.fillPath()
        guard tip > 0 else { return }

        // A piece of the deck: `u` is across it (−1 to 1), `v` from the hinge (0) to the front edge (1).
        func half(_ v: Double) -> Double { lidHalf + (w / 2 - lidHalf) * v }
        func y(_ v: Double) -> Double { hinge + (front - hinge) * v }
        func piece(_ u: Double, _ v0: Double, _ v1: Double, _ color: CGColor) {
            ctx.move(to: CGPoint(x: -u * half(v0), y: y(v0)))
            ctx.addLine(to: CGPoint(x: u * half(v0), y: y(v0)))
            ctx.addLine(to: CGPoint(x: u * half(v1), y: y(v1)))
            ctx.addLine(to: CGPoint(x: -u * half(v1), y: y(v1)))
            ctx.closePath()
            ctx.setFillColor(color)
            ctx.fillPath()
        }
        piece(1, 0, 1, body)
        piece(1, 0, 1, CGColor(gray: 0, alpha: 0.10))       // the deck is another plane than the lid
        piece(0.88, 0.10, 0.58, CGColor(gray: 0, alpha: 0.45))   // the keyboard
        piece(0.22, 0.68, 0.92, CGColor(gray: 0, alpha: 0.20))   // the trackpad

        // The front edge.
        let edge = CGPath(roundedRect: CGRect(x: -w / 2, y: front - lip * 0.2, width: w, height: lip * 1.2), cornerWidth: lip * 0.6, cornerHeight: lip * 0.6, transform: nil)
        ctx.setFillColor(body)
        ctx.addPath(edge)
        ctx.fillPath()
        ctx.setFillColor(CGColor(gray: 0, alpha: 0.28))
        ctx.addPath(edge)
        ctx.fillPath()
    }

    func ops(_ f: ShapeFrame, _ env: Env) throws -> [PaintOp] {
        let w = f.w, h = f.h
        let box = CGSize(width: w, height: h)
        let (top, hinge, lidHalf, _) = lidLines(w: w, h: h)
        let bottom = h / 2
        let lip = w * 0.02
        let front = bottom - lip
        let r = w * 0.03
        let body = f.tint?.color?.flat ?? self.body
        func fill(_ path: CGPath, _ color: CGColor) -> PaintOp { .fill(path, rule: .winding, ink: .color(color), box: box) }
        var ops = [
            fill(CGPath(roundedRect: CGRect(x: -lidHalf, y: top, width: 2 * lidHalf, height: hinge - top + r), cornerWidth: r, cornerHeight: r, transform: nil), body),
            fill(CGPath(roundedRect: screenRect(w: w, h: h), cornerWidth: r * 0.3, cornerHeight: r * 0.3, transform: nil), screen),
        ]
        guard tip > 0 else { return ops }
        func half(_ v: Double) -> Double { lidHalf + (w / 2 - lidHalf) * v }
        func y(_ v: Double) -> Double { hinge + (front - hinge) * v }
        func piece(_ u: Double, _ v0: Double, _ v1: Double, _ color: CGColor) -> PaintOp {
            let p = CGMutablePath()
            p.addLines(between: [CGPoint(x: -u * half(v0), y: y(v0)), CGPoint(x: u * half(v0), y: y(v0)), CGPoint(x: u * half(v1), y: y(v1)), CGPoint(x: -u * half(v1), y: y(v1))])
            p.closeSubpath()
            return fill(p, color)
        }
        ops.append(piece(1, 0, 1, body))
        ops.append(piece(1, 0, 1, CGColor(gray: 0, alpha: 0.10)))
        ops.append(piece(0.88, 0.10, 0.58, CGColor(gray: 0, alpha: 0.45)))
        ops.append(piece(0.22, 0.68, 0.92, CGColor(gray: 0, alpha: 0.20)))
        let edge = CGPath(roundedRect: CGRect(x: -w / 2, y: front - lip * 0.2, width: w, height: lip * 1.2), cornerWidth: lip * 0.6, cornerHeight: lip * 0.6, transform: nil)
        ops.append(fill(edge, body))
        ops.append(fill(edge, CGColor(gray: 0, alpha: 0.28)))
        return ops
    }
}
