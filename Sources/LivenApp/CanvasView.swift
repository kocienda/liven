// The canvas: one frame of the scene, fitted to the view at the scene's aspect or at the zoom chosen (`StageZoom`),
// panned by scrolling and zoomed by a pinch, over a checkerboard where the frame
// is transparent, since frames carry alpha. Over the frame it draws the selection's outlines and the rectangle being
// dragged out, the handles of a thing that can be sized and turned, and a path's points while they are edited, and it
// hands the mouse and the keys to the window, in the scene's own pixels (from the top left).

import AppKit
import IOSurface
import LivenAppCore
import LivenKit

final class CanvasView: NSView {
    /// The frame shown.
    var image: CGImage? {
        didSet {
            // The frame is a layer's contents, scaled by the window server: a played frame draws nothing here.
            frameView.image = image
            if hasOver { redrawOver() }
        }
    }
    /// The ink the selection was last drawn in, and the frame it was chosen against.
    private var ink: (image: CGImage?, dark: Bool, accent: SelectionInk.RGB, color: CGColor)?
    /// The scene's size in pixels, which sets the aspect the frame is fitted at.
    var sceneSize = CGSize(width: 1920, height: 1080) {
        didSet {
            if sceneSize != oldValue { center = nil }
            needsDisplay = true
            place()
            redrawOver()
        }
    }
    /// What is selected, as it stands in the frame shown.
    var outlines: [SceneLayout.Outline] = [] { didSet { redrawOver() } }
    /// The rectangle being dragged out on empty canvas, in scene pixels.
    var marquee: CGRect? { didSet { redrawOver() } }
    /// The outline whose handles are drawn: a lone selected thing that stands still.
    var handles: SceneLayout.Outline? { didSet { redrawOver() } }
    /// Onion skin: the frame shown drawn without its ground, `top`, over its ghosts, nearest first on each side, also
    /// without the ground; all of it over the frame, so the ghosts are behind its things and in front of its ground.
    var onion: (top: CGImage, before: [CGImage], after: [CGImage], count: Int)? { didSet { redrawOver() } }
    /// The lines a drag has snapped to, drawn across the frame.
    var guides: [Snapping.Guide] = [] { didSet { redrawOver() } }
    /// A path in point editing: its anchors and handles where they stand in the frame, drawn as `--guides` draws
    /// them, and the anchors selected, filled.
    var points: (paths: [[Guides.Point]], selected: Set<PointEditing.Ref>)? { didSet { redrawOver() } }
    /// The path the pen is drawing, in scene pixels, drawn as a line in the guides' color.
    var sketch: CGPath? { didSet { redrawOver() } }
    /// A selected text written by hand: its pen path's strokes in scene pixels, drawn as `--guides` draws them.
    var penPath: [[CGPoint]]? { didSet { redrawOver() } }
    /// Where the selected thing goes over the scene, when a `frame` formula or a simulation moves it: one course for
    /// each copy, drawn as `--guides` draws it.
    var courses: [Guides.Course] = [] { didSet { if courses != oldValue { redrawOver() } } }
    /// Whether a state's picture is shown, not the scene in time: the frame then wears a border in the go markers'
    /// tint, so a thing is never dragged in the belief that it moved for the whole scene.
    var inState = false { didSet { if inState != oldValue { redrawOver() } } }
    /// Whether the chosen state holds a value for the thing whose handles are drawn: the handles are then filled in
    /// the go markers' tint, so it shows that a drag changes what the state already says of it.
    var handlesOverridden = false { didSet { if handlesOverridden != oldValue { redrawOver() } } }

    /// How large the frame is shown: fitted to the Stage, or at a percentage.
    var zoom: StageZoom = .fit {
        didSet {
            guard zoom != oldValue else { return }
            if zoom == .fit { center = nil }
            replace()
        }
    }
    /// The scene point at the Stage's middle while zoomed, from the scene's top left; nil for the scene's middle.
    private(set) var center: CGPoint?
    /// The zoom chosen and the percentage shown, told whenever either changes: at Fit, the percentage changes with
    /// the Stage's size.
    var onZoom: ((StageZoom, Double) -> Void)?
    private var toldZoom: (StageZoom, Double)?

    /// The scale shown, points per scene pixel.
    var shownScale: Double {
        zoom.scale(fitting: StageZoom.fitting(scene: sceneSize, in: bounds.size))
    }

    /// The frame placed again, after the zoom or the center changed.
    private func replace() {
        needsDisplay = true
        place()
        redrawOver()
    }

    /// The zoom set to `zoom`, keeping the scene point under `at` (in the view) where it is; the Stage's middle when nil.
    func zoom(to new: StageZoom, keeping at: CGPoint? = nil) {
        guard new != zoom else { return }
        guard new != .fit, sceneSize.width > 0, bounds.width > 0 else {
            zoom = new
            return
        }
        let mid = CGPoint(x: bounds.midX, y: bounds.midY), p = at ?? mid
        let held = scenePoint(p)
        let s = CGFloat(new.scale(fitting: 1))
        // The point under `p` stays there: the middle is as far from it, in scene pixels at the new scale.
        center = CGPoint(x: held.x - (p.x - mid.x) / s, y: held.y + (p.y - mid.y) / s)
        zoom = new
        center = StageZoom.place(scene: sceneSize, in: bounds.size, scale: shownScale, center: center).center
        replace()
    }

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

    /// The frame, a layer of its own over the checks, and over it whatever is drawn on the frame: onion skin's
    /// ghosts, a state's border, the selection. The canvas itself draws only what is behind the frame, so showing
    /// the next frame of a playing scene is one layer's contents changed and nothing drawn.
    private let frameView = FrameView()
    private let over = OverView()

    override init(frame: NSRect) {
        super.init(frame: frame)
        // The frame zoomed past the Stage is cut to it, never drawn over the header or the Score.
        clipsToBounds = true
        over.draw = { [unowned self] ctx in self.drawOver(ctx) }
        addSubview(frameView)
        addSubview(over)
        place()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    private func redrawOver() { over.needsDisplay = true }

    /// Whether anything is drawn over the frame, which a new frame would have to be drawn over again.
    private var hasOver: Bool {
        onion != nil || !outlines.isEmpty || marquee != nil || handles != nil || !guides.isEmpty || points != nil || sketch != nil
    }

    /// The frame's layer on the frame's rect, and the layer over it on the whole canvas.
    private func place() {
        if frameView.frame != frameRect { frameView.frame = frameRect }
        if over.frame != bounds {
            over.frame = bounds
            redrawOver()
        }
        let told = (zoom, (shownScale * 1000).rounded() / 10)
        if toldZoom.map({ $0.0 != told.0 || $0.1 != told.1 }) ?? true {
            toldZoom = told
            onZoom?(told.0, told.1)
        }
    }

    override func layout() {
        super.layout()
        place()
    }

    override func setFrameSize(_ size: NSSize) {
        super.setFrameSize(size)
        place()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
        redrawOver()
    }

    override var isOpaque: Bool { true }

    /// Where the frame goes: at Fit the largest rect of the scene's aspect inside the bounds, centered; zoomed, at the
    /// zoom's size about `center`; on whole points.
    var frameRect: CGRect {
        StageZoom.place(scene: sceneSize, in: bounds.size, scale: shownScale, center: center).frame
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
        // Only the squares that show: a frame zoomed far past the Stage has hundreds of thousands.
        let seen = r.intersection(bounds).intersection(dirtyRect)
        guard !seen.isEmpty else { return ctx.restoreGState() }
        let firstRow = Int(((seen.minY - r.minY) / s).rounded(.down)), firstColumn = Int(((seen.minX - r.minX) / s).rounded(.down))
        var y = r.minY + CGFloat(firstRow) * s, row = firstRow
        while y < seen.maxY {
            // A row's squares stand at the columns whose sum with the row is even, as from the frame's corner.
            let column = firstColumn - (firstColumn + row) % 2
            var x = r.minX + CGFloat(column) * s
            while x < seen.maxX {
                ctx.fill(CGRect(x: x, y: y, width: s, height: s))
                x += 2 * s
            }
            y += s
            row += 1
        }
        ctx.restoreGState()
    }

    /// What stands over the frame: onion skin's ghosts, a state's border and the selection.
    private func drawOver(_ ctx: CGContext) {
        let r = frameRect
        guard !r.isEmpty else { return }
        if image != nil, let onion {
            ctx.saveGState()
            ctx.clip(to: r)
            ctx.interpolationQuality = .high
            drawOnion(onion, in: r, ctx)
            ctx.restoreGState()
        }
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
        // Each handle stands on the outline's own plane, and is drawn where the picture shows it.
        func shown(_ h: Handle) -> (x: Double, y: Double) {
            let p = h.point(on: o, lift: lift)
            return o.onPicture(x: p.x, y: p.y)
        }
        let top = shown(.top), knob = shown(.tilt)
        ctx.setLineDash(phase: 0, lengths: [])
        ctx.setLineWidth(1)
        ctx.setStrokeColor(selectionInk())
        ctx.move(to: viewPoint(top.x, top.y))
        ctx.addLine(to: viewPoint(knob.x, knob.y))
        let skew = shown(.skew)
        ctx.move(to: viewPoint(knob.x, knob.y))
        ctx.addLine(to: viewPoint(skew.x, skew.y))
        ctx.strokePath()
        ctx.setFillColor(handlesOverridden ? TimelineRulerView.goTint.cgColor : NSColor.white.cgColor)
        let side = Self.handleSide
        for h in Handle.allCases {
            let p = shown(h), v = viewPoint(p.x, p.y)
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

    /// Scrolling pans a frame zoomed past the Stage; at Fit, or along a side the frame does not overflow, it does
    /// nothing.
    override func scrollWheel(with event: NSEvent) {
        guard zoom != .fit else { return super.scrollWheel(with: event) }
        // A wheel's lines are ten points each, as a scroll view takes them.
        let step: CGFloat = event.hasPreciseScrollingDeltas ? 1 : 10
        let s = CGFloat(shownScale), c = center ?? CGPoint(x: sceneSize.width / 2, y: sceneSize.height / 2)
        let moved = CGPoint(x: c.x - event.scrollingDeltaX * step / s, y: c.y - event.scrollingDeltaY * step / s)
        center = StageZoom.place(scene: sceneSize, in: bounds.size, scale: shownScale, center: moved).center
        replace()
    }

    /// A pinch zooms about the point under the pointer.
    override func magnify(with event: NSEvent) {
        zoom(to: StageZoom.pinched(from: shownScale, by: Double(event.magnification)),
             keeping: convert(event.locationInWindow, from: nil))
    }

    /// Escape steps out of the selection, Return goes into a path's points, the arrows nudge and Delete removes;
    /// every other key goes on up the chain, as an arrow does with nothing selected.
    override func keyDown(with event: NSEvent) {
        let shift = event.modifierFlags.contains(.shift)
        switch event.keyCode {
        // Shift-Z fits the frame to the Stage, as in Final Cut Pro.
        case _ where event.charactersIgnoringModifiers?.lowercased() == "z"
            && event.modifierFlags.intersection([.command, .option, .control, .shift]) == .shift: zoom = .fit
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

/// The frame shown, as its layer's contents: the window server scales it to the view, so a new frame costs the main
/// thread nothing to draw.
private final class FrameView: NSView {
    var image: CGImage? { didSet { needsDisplay = true } }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layerContentsRedrawPolicy = .onSetNeedsDisplay
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        guard let layer else { return }
        layer.contentsGravity = .resize
        layer.minificationFilter = .trilinear
        layer.magnificationFilter = .linear
        // A frame that has a surface is shown by it, which the window server reads as it is; any other image is
        // converted for the display here, on the main thread, as it is committed.
        layer.contents = image.flatMap(FrameSurface.surface(of:)) ?? image
    }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

/// A drawn frame on an `IOSurface`. A layer whose contents are a `CGImage` has the image converted for the display
/// when it is committed, on the main thread: 30 ms for a 1080 by 1080 frame, which is all of a played frame's time.
/// A surface is read by the window server as it is, so a frame drawn ahead is copied onto one where it was drawn,
/// off the main thread, and the image kept for it is an image of that same memory with the surface attached.
enum FrameSurface {
    private static var key = 0

    /// `image` on a surface: the same picture, its pixels the surface's. Nil where no surface can be made, and the
    /// frame is then shown as the image it is.
    static func surfaced(_ image: CGImage) -> CGImage? {
        let width = image.width, height = image.height
        guard width > 0, height > 0, let space = CGColorSpace(name: CGColorSpace.sRGB),
              let surface = IOSurface(properties: [.width: width, .height: height, .bytesPerElement: 4, .pixelFormat: kCVPixelFormatType_32BGRA]) else { return nil }
        let info = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        surface.lock(options: [], seed: nil)
        let ctx = CGContext(data: surface.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: surface.bytesPerRow, space: space, bitmapInfo: info)
        ctx?.setBlendMode(.copy)
        ctx?.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        surface.unlock(options: [], seed: nil)
        guard ctx != nil else { return nil }
        if let name = space.copyPropertyList() { surface.setAttachment(name, forKey: kIOSurfaceColorSpace as String) }
        return Self.image(on: surface)
    }

    /// An image of a surface already painted, BGRA and premultiplied: its pixels are the surface's, which is
    /// attached to it.
    static func image(on surface: IOSurface) -> CGImage? {
        let width = surface.width, height = surface.height
        guard width > 0, height > 0, let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        let info = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        // The image reads the surface's own memory, which stays where it is while the surface lives and is not
        // written again; the provider holds the surface for as long as the image does.
        let held = Unmanaged.passRetained(surface)
        guard let provider = CGDataProvider(dataInfo: held.toOpaque(), data: surface.baseAddress, size: surface.bytesPerRow * height,
                                            releaseData: { info, _, _ in info.map { Unmanaged<IOSurface>.fromOpaque($0).release() } }) else {
            held.release()
            return nil
        }
        guard let over = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: surface.bytesPerRow, space: space,
                                 bitmapInfo: CGBitmapInfo(rawValue: info), provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent) else { return nil }
        objc_setAssociatedObject(over, &key, surface, .OBJC_ASSOCIATION_RETAIN)
        return over
    }

    /// The surface `image` was made on, if it was.
    static func surface(of image: CGImage) -> IOSurface? {
        objc_getAssociatedObject(image, &key) as? IOSurface
    }
}

/// What the canvas draws over the frame, clear elsewhere; the mouse goes through it to the canvas.
private final class OverView: NSView {
    var draw: ((CGContext) -> Void)?

    override var isOpaque: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        draw?(ctx)
    }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}
