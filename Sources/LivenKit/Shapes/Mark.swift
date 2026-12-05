import AppKit

/// Tug's session dot in one of its six states, drawn big.
///
/// The marks are the real glyph (tug-progress-pulsing-dot.css in the Tug checkout), which has two forms and never
/// both at once:
///
///   settled (done, idle, error)   a dot inside a standing ring; nothing moves.
///   live (working, awaiting,      one filled figure and the pulse it sheds, and NO standing ring. One 2 s period:
///         background)             the figure breathes between 0.35 and 1 of its size, up over the first 30% and
///                                 down over the rest, each leg a sine ease; at 27% a pulse of the same figure is
///                                 born on the mark's edge and travels to the box's edge on an ease-out cubic, its
///                                 opacity falling from 0.95 to nothing.
///
/// The diamond's mark is blue and its pulse is the idle ink, white here: that is the "white ring" the diamond has.
/// Two cuts got this wrong and the user rejected both (2026-11-18): the first shed a ring that jumped each period
/// and breathed nothing; the second stood a static ring round the pulsing amber dot and round the diamond. No live
/// mark has a static ring.
///
/// The pulse never cuts: it starts on the frame a mark lands, at the pulse's birth, and runs on through the trip to
/// the real dot. In flight a live mark is drawn at its full size with no pulse.
struct Mark: Shape {
    enum State: String, CaseIterable { case working, awaiting, done, background, idle, error }

    static let period = 2.0     // the real dot's period
    static let peak = 0.30      // where in the period the breath peaks
    static let birth = 0.27     // where in the period the pulse is born
    static let trough = 0.35    // the breath's low, as a share of the mark's size
    static let liveBox = 1.3    // a live glyph's box, in settled marks' boxes

    let state: State
    let ink: String
    let pulse: String

    init(_ t: Table, _ env: Env) throws {
        let name = try t.require("state", try t.string("state"))
        guard let s = State(rawValue: name) else {
            throw LivenError("a mark's `state` is one of \(State.allCases.map(\.rawValue).joined(separator: ", "))")
        }
        state = s
        let role: String
        switch s {
        case .working, .background: role = "blue"
        case .awaiting: role = "amber"
        case .done: role = "green"
        case .idle: role = "gray"
        case .error: role = "red"
        }
        ink = try env.style.hex(role)
        // A round mark's pulse is its own color; the diamond's is the idle ink.
        pulse = s == .background ? try env.style.hex("white") : ink
    }

    static func live(_ state: State) -> Bool { state == .working || state == .awaiting || state == .background }
    var live: Bool { Mark.live(state) }
    var moves: Bool { live }

    /// A live glyph's box is the real dot's own box; a settled mark's ring is about three quarters of one.
    var inkShare: Double { live ? 1 / Mark.liveBox : 1.3 }

    /// The breath at phase `p` of the period: the mark's size, from the trough at 0 up to 1 at the peak and back down.
    static func breath(_ p: Double) -> Double {
        p < peak ? lerp(trough, 1, sine(p / peak)) : lerp(1, trough, sine((p - peak) / (1 - peak)))
    }

    private func disc(_ ctx: CGContext, _ r: Double) { ctx.fillEllipse(in: CGRect(x: -r, y: -r, width: 2 * r, height: 2 * r)) }
    private func circle(_ ctx: CGContext, _ r: Double, _ stroke: Double) {
        ctx.setLineWidth(stroke)
        ctx.strokeEllipse(in: CGRect(x: -r, y: -r, width: 2 * r, height: 2 * r))
    }
    private func diamond(_ r: Double) -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 0, y: -r)); p.addLine(to: CGPoint(x: r, y: 0)); p.addLine(to: CGPoint(x: 0, y: r)); p.addLine(to: CGPoint(x: -r, y: 0))
        p.closeSubpath()
        return p
    }

    func draw(_ ctx: CGContext, _ f: ShapeFrame, _ env: Env) throws {
        let s = f.w
        // Each mark keeps its own count from its landing, so no two are in step.
        let phase: Double? = f.sinceLand.map { (Mark.birth + $0 / Mark.period).truncatingRemainder(dividingBy: 1) }
        ctx.setFillColor(rgb(ink))
        ctx.setStrokeColor(rgb(ink))
        ctx.setLineJoin(.round)
        let b = live && phase != nil ? Mark.breath(phase!) : 1.0
        // `g` is a live glyph's box: larger than the settled marks' so its figure at full breath is as wide as their rings.
        let g = s * Mark.liveBox
        switch state {
        case .working, .awaiting:
            disc(ctx, g * 0.30 * b)
        case .background:
            ctx.addPath(diamond(g * 0.30 * b))
            ctx.fillPath()
        case .done:
            disc(ctx, s * 0.24)
            circle(ctx, s * 0.38, s * 0.07)
        case .idle:
            disc(ctx, s * 0.13)
            circle(ctx, s * 0.36, s * 0.07)
        case .error:
            disc(ctx, s * 0.25)
            circle(ctx, s * 0.38, s * 0.07)
        }
        // The pulse a live mark sheds, the same figure as the mark: born on the mark's own edge (0.59 of the box
        // across), out to the box's edge on an ease-out cubic, its stroke a hairline at birth that opens with the
        // radius to a sixteenth of the box, its opacity falling in a line from 0.95 to nothing. Then nothing until
        // the next birth.
        if live, let p = phase, p >= Mark.birth {
            let u = (p - Mark.birth) / (1 - Mark.birth)
            let radius = g * lerp(0.295, 0.5, outCubic(u))
            let stroke = g / 16 * (radius / (g * 0.5))
            ctx.setStrokeColor(rgb(pulse, CGFloat(0.95 * (1 - u))))
            if state == .background {
                ctx.setLineJoin(.miter)
                ctx.setLineWidth(stroke)
                ctx.addPath(diamond(radius))
                ctx.strokePath()
            } else {
                circle(ctx, radius, stroke)
            }
        }
    }

    func ops(_ f: ShapeFrame, _ env: Env) throws -> [PaintOp] {
        let s = f.w
        let box = CGSize(width: f.w, height: f.h)
        let phase: Double? = f.sinceLand.map { (Mark.birth + $0 / Mark.period).truncatingRemainder(dividingBy: 1) }
        let own = Fill.color(rgb(ink))
        func ring(_ r: Double) -> CGPath { CGPath(ellipseIn: CGRect(x: -r, y: -r, width: 2 * r, height: 2 * r), transform: nil) }
        func disc(_ r: Double) -> PaintOp { .fill(ring(r), rule: .winding, ink: own, box: box) }
        func circle(_ r: Double, _ stroke: Double, _ ink: Fill) -> PaintOp { .stroke(ring(r), StrokeStyle(width: stroke, join: .round), ink: ink, box: box, lineSpace: nil) }
        let b = live && phase != nil ? Mark.breath(phase!) : 1.0
        let g = s * Mark.liveBox
        var ops: [PaintOp]
        switch state {
        case .working, .awaiting: ops = [disc(g * 0.30 * b)]
        case .background: ops = [.fill(diamond(g * 0.30 * b), rule: .winding, ink: own, box: box)]
        case .done: ops = [disc(s * 0.24), circle(s * 0.38, s * 0.07, own)]
        case .idle: ops = [disc(s * 0.13), circle(s * 0.36, s * 0.07, own)]
        case .error: ops = [disc(s * 0.25), circle(s * 0.38, s * 0.07, own)]
        }
        if live, let p = phase, p >= Mark.birth {
            let u = (p - Mark.birth) / (1 - Mark.birth)
            let radius = g * lerp(0.295, 0.5, outCubic(u))
            let stroke = g / 16 * (radius / (g * 0.5))
            let shed = Fill.color(rgb(pulse, CGFloat(0.95 * (1 - u))))
            if state == .background {
                ops.append(.stroke(diamond(radius), StrokeStyle(width: stroke, join: .miter), ink: shed, box: box, lineSpace: nil))
            } else {
                ops.append(circle(radius, stroke, shed))
            }
        }
        return ops
    }
}
