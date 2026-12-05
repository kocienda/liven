import AppKit

/// Tug's thinking wave, drawn big: three upright bars that pass a swell from left to right.
///
/// It is the real glyph (tug-progress-wave.css and tug-progress-wave.tsx in the Tug checkout), on its own curve:
///
///   the box      as tall as `size`; each bar 0.15 of that wide, the gaps 0.8 of a bar, so 0.69 of the height across.
///   the bars     scaled about the midline. The outer two rest at half height and rise to full; the middle one
///                rests at full and dips to half.
///   the period   960 ms, linear between the stylesheet's own keyframes (the tables below are those keyframes).
///
/// The loop starts on the frame the wave lands and runs on through its trip to the real wave. In flight it stands
/// at the rest pose.
struct Wave: Shape {
    static let period = 0.96
    static let barWidth = 0.15      // of the height
    static let gap = 0.8            // of a bar's width
    static let across = 3 * barWidth + 2 * barWidth * gap

    /// The stylesheet's keyframes, one track per bar: (share of the period, scaleY).
    static let tracks: [[(Double, Double)]] = [
        [(0, 0.5), (0.05, 0.5077), (0.10, 0.5316), (0.15, 0.5723), (0.20, 0.6307), (0.25, 0.7067), (0.30, 0.7998), (0.35, 0.9088),
         (0.3877, 1), (0.40, 0.969), (0.45, 0.8371), (0.50, 0.7), (0.55, 0.5629), (0.5735, 0.5), (1, 0.5)],
        [(0, 1), (0.30, 1), (0.35, 0.8912), (0.40, 0.769), (0.45, 0.6371), (0.50, 0.5), (0.55, 0.6371), (0.60, 0.769), (0.65, 0.8912),
         (0.70, 1), (1, 1)],
        [(0, 0.5), (0.4265, 0.5), (0.45, 0.5629), (0.50, 0.7), (0.55, 0.8371), (0.60, 0.969), (0.6123, 1), (0.65, 0.9088),
         (0.70, 0.7998), (0.75, 0.7067), (0.80, 0.6307), (0.85, 0.5723), (0.90, 0.5316), (0.95, 0.5077), (1, 0.5)],
    ]

    let ink: CGColor

    init(_ t: Table, _ env: Env) throws {
        ink = try env.style.color(try t.string("color") ?? "white")
    }

    var aspect: Double? { 1 / Wave.across }
    var moves: Bool { true }

    /// Bar `i`'s height at phase `p` of the period, as a share of the box's.
    static func scale(_ i: Int, _ p: Double) -> Double {
        let track = tracks[i]
        for (a, b) in zip(track, track.dropFirst()) where p <= b.0 {
            return b.0 > a.0 ? lerp(a.1, b.1, (p - a.0) / (b.0 - a.0)) : b.1
        }
        return track.last!.1
    }

    func extent(_ f: ShapeFrame, _ env: Env) -> CGRect? {
        let w = abs(f.h) * Wave.across
        return CGRect(x: -w / 2, y: -abs(f.h) / 2, width: w, height: abs(f.h))
    }

    func draw(_ ctx: CGContext, _ f: ShapeFrame, _ env: Env) throws {
        let h = f.h
        let bar = h * Wave.barWidth, pitch = bar * (1 + Wave.gap)
        let phase = f.sinceLand.map { ($0 / Wave.period).truncatingRemainder(dividingBy: 1) } ?? 0
        ctx.setFillColor(f.tint?.color?.flat ?? ink)
        for i in 0..<3 {
            let bh = h * Wave.scale(i, phase)
            let rect = CGRect(x: (Double(i) - 1) * pitch - bar / 2, y: -bh / 2, width: bar, height: bh)
            // The real bar's corner is 1 px of a 16 px box.
            let r = min(h / 16, bar / 2)
            ctx.addPath(CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil))
        }
        ctx.fillPath()
    }

    /// The three bars as one fill.
    func ops(_ f: ShapeFrame, _ env: Env) throws -> [PaintOp] {
        let h = f.h
        let bar = h * Wave.barWidth, pitch = bar * (1 + Wave.gap)
        let phase = f.sinceLand.map { ($0 / Wave.period).truncatingRemainder(dividingBy: 1) } ?? 0
        let bars = CGMutablePath()
        for i in 0..<3 {
            let bh = h * Wave.scale(i, phase)
            let r = min(h / 16, bar / 2)
            bars.addPath(CGPath(roundedRect: CGRect(x: (Double(i) - 1) * pitch - bar / 2, y: -bh / 2, width: bar, height: bh), cornerWidth: r, cornerHeight: r, transform: nil))
        }
        return [.fill(bars, rule: .winding, ink: .color(f.tint?.color?.flat ?? ink), box: CGSize(width: f.w, height: f.h))]
    }
}
