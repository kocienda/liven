import AppKit

/// A page with a folded corner and no text. As `morph` runs from 0 to 1 it becomes a rounded row with a small white
/// page at its left end and a bar where a name would be.
struct Page: Shape {
    let fill: CGColor
    let dark: CGColor

    init(_ t: Table, _ env: Env) throws {
        let role = try t.string("color") ?? "blue"
        fill = try env.style.color(role)
        dark = rgb(try env.style.dark(role))
    }

    func draw(_ ctx: CGContext, _ f: ShapeFrame, _ env: Env) throws {
        let w = f.w, h = f.h, row = f.morph
        let radius = lerp(22, h * 0.24, row)
        let fold = min(w, h) * 0.26 * (1 - row)
        let l = -w / 2, r = w / 2, t = -h / 2, b = h / 2
        // The outline, clockwise from the top left, its top right corner cut for the fold.
        let path = CGMutablePath()
        path.move(to: CGPoint(x: l + radius, y: t))
        if fold > 1 {
            path.addLine(to: CGPoint(x: r - fold, y: t))
            path.addLine(to: CGPoint(x: r, y: t + fold))
        } else {
            path.addArc(tangent1End: CGPoint(x: r, y: t), tangent2End: CGPoint(x: r, y: b), radius: radius)
        }
        path.addArc(tangent1End: CGPoint(x: r, y: b), tangent2End: CGPoint(x: l, y: b), radius: radius)
        path.addArc(tangent1End: CGPoint(x: l, y: b), tangent2End: CGPoint(x: l, y: t), radius: radius)
        path.addArc(tangent1End: CGPoint(x: l, y: t), tangent2End: CGPoint(x: r, y: t), radius: radius)
        path.closeSubpath()
        ctx.setFillColor(f.tint?.color?.flat ?? fill)
        ctx.addPath(path)
        ctx.fillPath()
        if fold > 1 {
            // The folded corner: the cut's triangle, turned down, in the darker tone.
            ctx.setFillColor(f.tint?.dark ?? dark)
            ctx.move(to: CGPoint(x: r - fold, y: t))
            ctx.addLine(to: CGPoint(x: r - fold, y: t + fold))
            ctx.addLine(to: CGPoint(x: r, y: t + fold))
            ctx.closePath()
            ctx.fillPath()
        }
        if row > 0.5 {
            // The row's own marks, arriving as it settles: a small white page at the left, and a bar where a name would be.
            let a = clamp((row - 0.5) / 0.5)
            let white = CGColor(srgbRed: 1, green: 1, blue: 1, alpha: a)
            let ih = h * 0.56, iw = ih * 0.78, ix = l + h * 0.34, iy = -ih / 2, cut = iw * 0.34
            ctx.setFillColor(white)
            ctx.move(to: CGPoint(x: ix, y: iy))
            ctx.addLine(to: CGPoint(x: ix + iw - cut, y: iy))
            ctx.addLine(to: CGPoint(x: ix + iw, y: iy + cut))
            ctx.addLine(to: CGPoint(x: ix + iw, y: iy + ih))
            ctx.addLine(to: CGPoint(x: ix, y: iy + ih))
            ctx.closePath()
            ctx.fillPath()
            let bh = h * 0.16, bx = ix + iw + h * 0.3
            ctx.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: a * 0.9))
            ctx.addPath(CGPath(roundedRect: CGRect(x: bx, y: -bh / 2, width: (r - h * 0.5 - bx) * 0.62, height: bh), cornerWidth: bh / 2, cornerHeight: bh / 2, transform: nil))
            ctx.fillPath()
        }
    }

    func ops(_ f: ShapeFrame, _ env: Env) throws -> [PaintOp] {
        let w = f.w, h = f.h, row = f.morph
        let box = CGSize(width: w, height: h)
        let radius = lerp(22, h * 0.24, row)
        let fold = min(w, h) * 0.26 * (1 - row)
        let l = -w / 2, r = w / 2, t = -h / 2, b = h / 2
        let path = CGMutablePath()
        path.move(to: CGPoint(x: l + radius, y: t))
        if fold > 1 {
            path.addLine(to: CGPoint(x: r - fold, y: t))
            path.addLine(to: CGPoint(x: r, y: t + fold))
        } else {
            path.addArc(tangent1End: CGPoint(x: r, y: t), tangent2End: CGPoint(x: r, y: b), radius: radius)
        }
        path.addArc(tangent1End: CGPoint(x: r, y: b), tangent2End: CGPoint(x: l, y: b), radius: radius)
        path.addArc(tangent1End: CGPoint(x: l, y: b), tangent2End: CGPoint(x: l, y: t), radius: radius)
        path.addArc(tangent1End: CGPoint(x: l, y: t), tangent2End: CGPoint(x: r, y: t), radius: radius)
        path.closeSubpath()
        var ops: [PaintOp] = [.fill(path, rule: .winding, ink: .color(f.tint?.color?.flat ?? fill), box: box)]
        func closed(_ points: [CGPoint]) -> CGPath {
            let p = CGMutablePath()
            p.addLines(between: points)
            p.closeSubpath()
            return p
        }
        if fold > 1 {
            ops.append(.fill(closed([CGPoint(x: r - fold, y: t), CGPoint(x: r - fold, y: t + fold), CGPoint(x: r, y: t + fold)]), rule: .winding, ink: .color(f.tint?.dark ?? dark), box: box))
        }
        if row > 0.5 {
            let a = clamp((row - 0.5) / 0.5)
            let ih = h * 0.56, iw = ih * 0.78, ix = l + h * 0.34, iy = -ih / 2, cut = iw * 0.34
            let page = closed([CGPoint(x: ix, y: iy), CGPoint(x: ix + iw - cut, y: iy), CGPoint(x: ix + iw, y: iy + cut), CGPoint(x: ix + iw, y: iy + ih), CGPoint(x: ix, y: iy + ih)])
            ops.append(.fill(page, rule: .winding, ink: .color(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: a)), box: box))
            let bh = h * 0.16, bx = ix + iw + h * 0.3
            let bar = CGPath(roundedRect: CGRect(x: bx, y: -bh / 2, width: (r - h * 0.5 - bx) * 0.62, height: bh), cornerWidth: bh / 2, cornerHeight: bh / 2, transform: nil)
            ops.append(.fill(bar, rule: .winding, ink: .color(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: a * 0.9)), box: box))
        }
        return ops
    }
}
