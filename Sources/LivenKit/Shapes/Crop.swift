import AppKit

/// A piece of the recorded capture (a popup, a panel), cut to a round rect and still live: from its landing it
/// plays the capture's `span`, slowed to last until it leaves, so its figures go on moving while it stands.
/// It draws its own shadow and hairline, both scaled with the piece, so the engine does not composite it.
struct Crop: Shape {
    let crop: [Double]
    let span: [Double]
    let radius: Double

    init(_ t: Table, _ env: Env) throws {
        var r = try env.rect(t.values["crop"], in: \.crops, what: "\(t.path): `crop`")
        // A popup grows upward from where it was measured: `grow_up` is in points of the app's window.
        let up = try t.number("grow_up", or: 0) * env.bindings.point
        r[1] -= up
        r[3] += up
        crop = r
        span = try t.require("span", try t.numbers("span", count: [2]))
        radius = try t.number("radius", or: 16)
    }

    var composited: Bool { false }
    var aspect: Double? { crop[3] / crop[2] }
    var moves: Bool { true }

    func draw(_ ctx: CGContext, _ f: ShapeFrame, _ env: Env) throws {
        let w = f.w, h = f.h
        let need = max(f.gone - f.land, 0.001)
        let rate = min(1, (span[1] - span[0]) / need)
        let st = min(span[0] + max(f.t - f.land, 0) * rate, span[1])
        guard let piece = try env.capture(st).cropping(to: CGRect(x: crop[0], y: crop[1], width: crop[2], height: crop[3])) else {
            throw LivenError("the crop \(crop) is outside the capture's frame")
        }
        let rect = CGRect(x: -w / 2, y: -h / 2, width: w, height: h)
        let r = radius * w / f.restW
        let path = CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil)
        ctx.saveGState()
        ctx.setAlpha(f.alpha)
        // A shadow under the card, drawn by a filled shape the picture then covers.
        ctx.saveGState()
        let cast = w / f.restW * f.scale
        ctx.setShadow(offset: CGSize(width: 0, height: -14 * cast), blur: 44 * cast, color: CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.6))
        ctx.setFillColor(rgb(env.style.ground.color))
        ctx.addPath(path)
        ctx.fillPath()
        ctx.restoreGState()
        ctx.addPath(path)
        ctx.clip()
        // Images draw bottom-up; turn this one the right way in the top-down space.
        ctx.translateBy(x: rect.minX, y: rect.maxY)
        ctx.scaleBy(x: 1, y: -1)
        ctx.draw(piece, in: CGRect(x: 0, y: 0, width: w, height: h))
        ctx.restoreGState()
        // A hairline edge, so a dark panel reads against a dark ground.
        ctx.setStrokeColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.28 * f.alpha))
        ctx.setLineWidth(2)
        ctx.addPath(path)
        ctx.strokePath()
    }

    /// `draw`'s marks: the ground's color in the card's outline over the card's own shadow, the capture's piece
    /// inside the outline, and the hairline, each at the piece's alpha as `draw` sets it.
    func ops(_ f: ShapeFrame, _ env: Env) throws -> [PaintOp] {
        let w = f.w, h = f.h
        let need = max(f.gone - f.land, 0.001)
        let rate = min(1, (span[1] - span[0]) / need)
        let st = min(span[0] + max(f.t - f.land, 0) * rate, span[1])
        guard let piece = try env.capture(st).cropping(to: CGRect(x: crop[0], y: crop[1], width: crop[2], height: crop[3])) else {
            throw LivenError("the crop \(crop) is outside the capture's frame")
        }
        let rect = CGRect(x: -w / 2, y: -h / 2, width: w, height: h)
        let r = radius * w / f.restW
        let path = CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil)
        let box = rect.size
        // Core Graphics counts a shadow's offset up the picture; the picture's pixels count down.
        let cast = w / f.restW * f.scale
        let shadow = PaintShadow(dx: 0, dy: 14 * cast, blur: 44 * cast, color: SIMD4(0, 0, 0, 0.6))
        return [
            .beginLayer(opacity: f.alpha, shadow: shadow),
            .fill(path, rule: .winding, ink: .color(rgb(env.style.ground.color)), box: box),
            .endLayer,
            .beginClip(path, rule: .winding),
            .image(piece, in: rect.standardized, tint: nil, opacity: f.alpha),
            .endClip,
            .stroke(path, StrokeStyle(width: 2), ink: .color(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.28 * f.alpha)), box: box, lineSpace: nil),
        ]
    }
}
