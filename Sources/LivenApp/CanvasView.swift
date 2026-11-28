// The canvas: one frame of the scene, fitted to the view at the scene's aspect, over a checkerboard where the frame
// is transparent, since frames carry alpha. Over the frame it draws the selection's outlines and the rectangle being
// dragged out, the handles of a thing that can be sized and turned, and a path's points while they are edited, and it
// hands the mouse and the keys to the window, in the scene's own pixels (from the top left).

import AppKit
import LivenAppCore
import LivenKit

final class CanvasView: NSView {
    /// The frame shown.
    var image: CGImage? { didSet { needsDisplay = true } }
    /// The ink the selection was last drawn in, and the frame it was chosen against.
    private var ink: (image: CGImage?, dark: Bool, accent: SelectionInk.RGB, color: CGColor)?
    /// The scene's size in pixels, which sets the aspect the frame is fitted at.
    var sceneSize = CGSize(width: 1920, height: 1080) { didSet { needsDisplay = true } }
    /// What is selected, as it stands in the frame shown.
    var outlines: [SceneLayout.Outline] = [] { didSet { needsDisplay = true } }
    /// The rectangle being dragged out on empty canvas, in scene pixels.
    var marquee: CGRect? { didSet { needsDisplay = true } }
    /// The outline whose handles are drawn: a lone selected thing that stands still.
    var handles: SceneLayout.Outline? { didSet { needsDisplay = true } }
    /// Onion skin: the frame shown drawn without its ground, `top`, over its ghosts, nearest first on each side, also
    /// without the ground; all of it over the frame, so the ghosts are behind its things and in front of its ground.
    var onion: (top: CGImage, before: [CGImage], after: [CGImage], count: Int)? { didSet { needsDisplay = true } }
    /// The lines a drag has snapped to, drawn across the frame.
    var guides: [Snapping.Guide] = [] { didSet { needsDisplay = true } }
    /// A path in point editing: its anchors and handles where they stand in the frame, drawn as `--guides` draws
    /// them, and the anchors selected, filled.
    var points: (paths: [[Guides.Point]], selected: Set<PointEditing.Ref>)? { didSet { needsDisplay = true } }
    /// The path the pen is drawing, in scene pixels, drawn as a line in the guides' color.
    var sketch: CGPath? { didSet { needsDisplay = true } }
    /// A selected text written by hand: its pen path's strokes in scene pixels, drawn as `--guides` draws them.
    var penPath: [[CGPoint]]? { didSet { needsDisplay = true } }
    /// Where the selected thing goes over the scene, when a `frame` formula or a simulation moves it: one course for
    /// each copy, drawn as `--guides` draws it.
    var courses: [Guides.Course] = [] { didSet { if courses != oldValue { needsDisplay = true } } }
    /// Whether a state's picture is shown, not the scene in time: the frame then wears a border in the go markers'
    /// tint, so a thing is never dragged in the belief that it moved for the whole scene.
    var inState = false { didSet { if inState != oldValue { needsDisplay = true } } }
    /// Whether the chosen state holds a value for the thing whose handles are drawn: the handles are then filled in
    /// the go markers' tint, so it shows that a drag changes what the state already says of it.
    var handlesOverridden = false { didSet { if handlesOverridden != oldValue { needsDisplay = true } } }

    /// A press at a point of the scene: how many clicks it is, and the keys held (Shift adds, Option adds a point in
    /// point editing); and a drag, with the keys held (Shift keeps the aspect or steps the turn, Command stops
    /// snapping, Option breaks a smooth point's handles).
    var onDown: ((CGPoint, Int, NSEvent.ModifierFlags) -> Void)?
    var onDrag: ((CGPoint, NSEvent.ModifierFlags) -> Void)?
    var onUp: ((CGPoint) -> Void)?
    var onEscape: (() -> Void)?
    /// Return, which takes a selected path into point editing.
    var onReturn: (() -> Void)?
    /// An arrow key, as a step of one pixel in the scene (y down) and whether Shift is held; false when it nudged
    /// nothing, for the key to go on up the chain.
    var onArrow: ((Int, Int, Bool) -> Bool)?
    /// The Delete or Forward Delete key.
    var onDelete: (() -> Void)?

    /// The side of one square of the checkerboard, in points.
    static let check: CGFloat = 8
    /// The side of a sizing handle, and how far the tilt handle stands above the top edge, in points.
    static let handleSide: CGFloat = 7
    static let tiltLift: CGFloat = 22
    /// How near a line a dragged edge or center comes before it snaps onto it, in points.
    static let snapReach: CGFloat = 5

    override var isOpaque: Bool { true }

    /// Where the frame goes: the largest rect of the scene's aspect inside the bounds, centered, on whole points.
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
        // The checks behind a clear frame: light grays, or dark ones in the dark appearance.
        let dark = effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        ctx.setFillColor(CGColor(gray: dark ? 0.30 : 0.86, alpha: 1))
        ctx.fill(r)
        ctx.setFillColor(CGColor(gray: dark ? 0.22 : 0.72, alpha: 1))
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
            if let onion { drawOnion(onion, in: r, ctx) }
        }
        ctx.restoreGState()
        if inState {
            ctx.setStrokeColor(TimelineRulerView.goTint.cgColor)
            ctx.setLineWidth(3)
            ctx.stroke(r.insetBy(dx: -1.5, dy: -1.5))
        }
        drawSelection(ctx)
    }

    // MARK: the selection's ink

    /// The selection's ink: the accent, or whatever stands out from the ground the frame shows (`SelectionInk`),
    /// chosen again whenever the frame, the appearance or the accent changes.
    private func selectionInk() -> CGColor {
        let dark = effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        let accent = Self.rgb(NSColor.controlAccentColor) ?? SelectionInk.RGB(0, 0.48, 1)
        if let ink, ink.image === image, ink.dark == dark, ink.accent == accent { return ink.color }
        // The checks' two grays, averaged: what a clear edge shows.
        let checks = dark ? 0.26 : 0.79
        let ground = image.map { Self.edgeGround(of: $0, behind: SelectionInk.RGB(checks, checks, checks)) }
            ?? SelectionInk.RGB(checks, checks, checks)
        let c = SelectionInk.ink(over: ground, accent: accent)
        let color = CGColor(srgbRed: c.r, green: c.g, blue: c.b, alpha: 1)
        ink = (image, dark, accent, color)
        return color
    }

    private static func rgb(_ color: NSColor) -> SelectionInk.RGB? {
        guard let c = color.usingColorSpace(.sRGB) else { return nil }
        return SelectionInk.RGB(Double(c.redComponent), Double(c.greenComponent), Double(c.blueComponent))
    }

    /// The frame drawn small, 32 by 32, and its ground read from that picture's edge.
    private static func edgeGround(of image: CGImage, behind: SelectionInk.RGB) -> SelectionInk.RGB {
        let side = 32
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        let drawn: Bool = pixels.withUnsafeMutableBytes { buffer in
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let small = CGContext(data: buffer.baseAddress, width: side, height: side, bitsPerComponent: 8,
                                        bytesPerRow: side * 4, space: space,
                                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            small.interpolationQuality = .low
            small.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
            return true
        }
        return drawn ? SelectionInk.ground(edgeOf: pixels, width: side, height: side, behind: behind) : behind
    }

    // MARK: onion skin

    /// The ghosts before the frame, tinted red, and after it, tinted blue, the farthest first and faintest, under the
    /// frame's own things.
    private func drawOnion(_ onion: (top: CGImage, before: [CGImage], after: [CGImage], count: Int), in r: CGRect, _ ctx: CGContext) {
        let sides: [([CGImage], NSColor)] = [(onion.before, .systemRed), (onion.after, .systemBlue)]
        for distance in stride(from: max(onion.before.count, onion.after.count), through: 1, by: -1) {
            for (ghosts, tint) in sides where distance <= ghosts.count {
                ctx.saveGState()
                ctx.setAlpha(CGFloat(OnionSkin.alpha(distance, of: onion.count)))
                ctx.beginTransparencyLayer(in: r, auxiliaryInfo: nil)
                ctx.draw(ghosts[distance - 1], in: r)
                ctx.setBlendMode(.sourceAtop)
                ctx.setFillColor(tint.withAlphaComponent(0.55).cgColor)
                ctx.fill(r)
                ctx.endTransparencyLayer()
                ctx.restoreGState()
            }
        }
        ctx.draw(onion.top, in: r)
    }

    // MARK: the selection

    /// The scale from scene pixels to points in the view.
    private var scale: CGFloat { sceneSize.width > 0 && frameRect.width > 0 ? frameRect.width / sceneSize.width : 1 }

    /// How many scene pixels one point of the view is: what a handle's reach and lift are measured in.
    var pixelsPerPoint: Double { Double(1 / scale) }

    /// A point of the scene, from its top left, where it is in the view (whose origin is at the bottom left).
    func viewPoint(_ x: Double, _ y: Double) -> CGPoint {
        let r = frameRect
        return CGPoint(x: r.minX + CGFloat(x) * scale, y: r.maxY - CGFloat(y) * scale)
    }

    /// A point of the view, in the scene's pixels from its top left.
    func scenePoint(_ p: CGPoint) -> CGPoint {
        let r = frameRect, s = scale
        return CGPoint(x: (p.x - r.minX) / s, y: (r.maxY - p.y) / s)
    }

    private func drawSelection(_ ctx: CGContext) {
        guard !outlines.isEmpty || marquee != nil || handles != nil || !guides.isEmpty || points != nil || sketch != nil else { return }
        ctx.saveGState()
        if !guides.isEmpty {
            let r = frameRect
            ctx.setLineWidth(1)
            ctx.setStrokeColor(NSColor.systemYellow.cgColor)
            for g in guides {
                let p = viewPoint(g.at, g.at)
                switch g.axis {
                case .x:
                    ctx.move(to: CGPoint(x: p.x.rounded() + 0.5, y: r.minY))
                    ctx.addLine(to: CGPoint(x: p.x.rounded() + 0.5, y: r.maxY))
                case .y:
                    ctx.move(to: CGPoint(x: r.minX, y: p.y.rounded() + 0.5))
                    ctx.addLine(to: CGPoint(x: r.maxX, y: p.y.rounded() + 0.5))
                }
            }
            ctx.strokePath()
        }
        let ink = selectionInk()
        ctx.setLineWidth(1.5)
        ctx.setStrokeColor(ink)
        for o in outlines {
            let corners = o.corners.map { viewPoint($0.x, $0.y) }
            ctx.addLines(between: corners)
            ctx.closePath()
        }
        if !outlines.isEmpty { ctx.strokePath() }
        if let m = marquee {
            let a = viewPoint(Double(m.minX), Double(m.minY)), b = viewPoint(Double(m.maxX), Double(m.maxY))
            let box = CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(b.x - a.x), height: abs(b.y - a.y))
            ctx.setFillColor(ink.copy(alpha: 0.12) ?? ink)
            ctx.fill(box)
            ctx.setLineWidth(1)
            ctx.setLineDash(phase: 0, lengths: [4, 3])
            ctx.stroke(box.insetBy(dx: 0.5, dy: 0.5))
        }
        if let o = handles { drawHandles(o, ctx) }
        if let sketch {
            let r = frameRect, s = scale
            var toView = CGAffineTransform(a: s, b: 0, c: 0, d: -s, tx: r.minX, ty: r.maxY)
            if let path = sketch.copy(using: &toView) {
                ctx.setLineDash(phase: 0, lengths: [])
                ctx.setLineWidth(1.5)
                ctx.setStrokeColor(Guides.color)
                ctx.addPath(path)
                ctx.strokePath()
            }
        }
        if let points { drawPoints(points, ctx) }
        if let penPath { drawPen(penPath, ctx) }
        for course in courses { Guides.draw(course, ctx, pixel: 1) { viewPoint(Double($0.x), Double($0.y)) } }
        ctx.restoreGState()
    }

    /// A pen path: each stroke a hairline, a dot where the pen touches down and a ring where it lifts.
    private func drawPen(_ strokes: [[CGPoint]], _ ctx: CGContext) {
        ctx.setLineDash(phase: 0, lengths: [])
        ctx.setLineWidth(1)
        ctx.setStrokeColor(Guides.color)
        ctx.setFillColor(Guides.color)
        for stroke in strokes where !stroke.isEmpty {
            let v = stroke.map { viewPoint($0.x, $0.y) }
            if v.count > 1 {
                ctx.addLines(between: v)
                ctx.strokePath()
            }
            ctx.fillEllipse(in: CGRect(x: v[0].x - 3, y: v[0].y - 3, width: 6, height: 6))
            let end = v[v.count - 1]
            ctx.strokeEllipse(in: CGRect(x: end.x - 3, y: end.y - 3, width: 6, height: 6))
        }
    }

    /// White squares at the corners and the middles of the edges, a round knob on a stalk off the top edge to turn the
    /// thing, and a diamond beside it to skew it.
    private func drawHandles(_ o: SceneLayout.Outline, _ ctx: CGContext) {
        let lift = Double(Self.tiltLift) * pixelsPerPoint
        let top = Handle.top.point(on: o, lift: lift), knob = Handle.tilt.point(on: o, lift: lift)
        ctx.setLineDash(phase: 0, lengths: [])
        ctx.setLineWidth(1)
        ctx.setStrokeColor(selectionInk())
        ctx.move(to: viewPoint(top.x, top.y))
        ctx.addLine(to: viewPoint(knob.x, knob.y))
        let skew = Handle.skew.point(on: o, lift: lift)
        ctx.move(to: viewPoint(knob.x, knob.y))
        ctx.addLine(to: viewPoint(skew.x, skew.y))
        ctx.strokePath()
        ctx.setFillColor(handlesOverridden ? TimelineRulerView.goTint.cgColor : NSColor.white.cgColor)
        let side = Self.handleSide
        for h in Handle.allCases {
            let p = h.point(on: o, lift: lift), v = viewPoint(p.x, p.y)
            let box = CGRect(x: (v.x - side / 2).rounded() + 0.5, y: (v.y - side / 2).rounded() + 0.5, width: side, height: side)
            switch h {
            case .tilt: ctx.addEllipse(in: box.insetBy(dx: -1, dy: -1))
            case .skew: ctx.addLines(between: [CGPoint(x: box.midX, y: box.minY - 1), CGPoint(x: box.maxX + 1, y: box.midY),
                                                CGPoint(x: box.midX, y: box.maxY + 1), CGPoint(x: box.minX - 1, y: box.midY)])
                        ctx.closePath()
            default: ctx.addRect(box)
            }
            ctx.drawPath(using: .fillStroke)
        }
    }

    /// A path's handles as hairlines to dots, and its anchors as squares over them: white, or filled where selected.
    private func drawPoints(_ points: (paths: [[Guides.Point]], selected: Set<PointEditing.Ref>), _ ctx: CGContext) {
        ctx.setLineDash(phase: 0, lengths: [])
        ctx.setLineWidth(1)
        ctx.setStrokeColor(Guides.color)
        ctx.setFillColor(Guides.color)
        for sub in points.paths {
            for p in sub {
                for c in [p.incoming, p.outgoing].compactMap({ $0 }) {
                    let a = viewPoint(Double(p.anchor.x), Double(p.anchor.y)), b = viewPoint(Double(c.x), Double(c.y))
                    ctx.move(to: a)
                    ctx.addLine(to: b)
                    ctx.strokePath()
                    ctx.fillEllipse(in: CGRect(x: b.x - 2.5, y: b.y - 2.5, width: 5, height: 5))
                }
            }
        }
        let side: CGFloat = 7
        for (s, sub) in points.paths.enumerated() {
            for (i, p) in sub.enumerated() {
                let v = viewPoint(Double(p.anchor.x), Double(p.anchor.y))
                let box = CGRect(x: (v.x - side / 2).rounded() + 0.5, y: (v.y - side / 2).rounded() + 0.5, width: side - 1, height: side - 1)
                ctx.setFillColor(points.selected.contains(PointEditing.Ref(s, i)) ? Guides.color : NSColor.white.cgColor)
                ctx.addRect(box)
                ctx.drawPath(using: .fillStroke)
            }
        }
    }

    // MARK: the mouse and the keys

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        onDown?(scenePoint(convert(event.locationInWindow, from: nil)), event.clickCount, event.modifierFlags)
    }

    override func mouseDragged(with event: NSEvent) {
        onDrag?(scenePoint(convert(event.locationInWindow, from: nil)), event.modifierFlags)
    }

    override func mouseUp(with event: NSEvent) {
        onUp?(scenePoint(convert(event.locationInWindow, from: nil)))
    }

    /// Escape steps out of the selection, Return goes into a path's points, the arrows nudge and Delete removes;
    /// every other key goes on up the chain, as an arrow does with nothing selected.
    override func keyDown(with event: NSEvent) {
        let shift = event.modifierFlags.contains(.shift)
        switch event.keyCode {
        case 53 where onEscape != nil: onEscape?()
        case 36, 76: onReturn?()
        case 51, 117: onDelete?()
        case 123 where onArrow?(-1, 0, shift) == true: break
        case 124 where onArrow?(1, 0, shift) == true: break
        case 125 where onArrow?(0, 1, shift) == true: break
        case 126 where onArrow?(0, -1, shift) == true: break
        default: super.keyDown(with: event)
        }
    }
}
