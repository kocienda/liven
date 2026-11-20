// The canvas: one frame of the scene, fitted to the view at the scene's aspect, over a checkerboard where the frame
// is transparent, since frames carry alpha.

import AppKit

final class CanvasView: NSView {
    /// The frame shown.
    var image: CGImage? { didSet { needsDisplay = true } }
    /// The scene's size in pixels, which sets the aspect the frame is fitted at.
    var sceneSize = CGSize(width: 1920, height: 1080) { didSet { needsDisplay = true } }

    /// The side of one square of the checkerboard, in points.
    static let check: CGFloat = 8

    override var isOpaque: Bool { true }

    /// Where the frame goes: the largest rect of the scene's aspect inside the bounds, centred, on whole points.
    var frameRect: CGRect {
        guard sceneSize.width > 0, sceneSize.height > 0, bounds.width > 0, bounds.height > 0 else { return .zero }
        let scale = min(bounds.width / sceneSize.width, bounds.height / sceneSize.height)
        let w = (sceneSize.width * scale).rounded(), h = (sceneSize.height * scale).rounded()
        return CGRect(x: ((bounds.width - w) / 2).rounded(), y: ((bounds.height - h) / 2).rounded(), width: w, height: h)
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.setFillColor(NSColor.underPageBackgroundColor.cgColor)
        ctx.fill(bounds)
        let r = frameRect
        guard !r.isEmpty else { return }
        ctx.saveGState()
        ctx.clip(to: r)
        ctx.setFillColor(CGColor(gray: 0.86, alpha: 1))
        ctx.fill(r)
        ctx.setFillColor(CGColor(gray: 0.72, alpha: 1))
        let s = Self.check
        var y = r.minY, row = 0
        while y < r.maxY {
            var x = r.minX + (row % 2 == 0 ? 0 : s)
            while x < r.maxX {
                ctx.fill(CGRect(x: x, y: y, width: s, height: s))
                x += 2 * s
            }
            y += s
            row += 1
        }
        if let image {
            ctx.interpolationQuality = .high
            ctx.draw(image, in: r)
        }
        ctx.restoreGState()
    }
}
