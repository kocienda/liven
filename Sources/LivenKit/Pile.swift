import AppKit
import LivenEngine

/// "The pile and the snap" (short-layout), the one choreography too particular to declare as shapes and acts: flat
/// window silhouettes glide into the whole frame from every edge and pile up, each landing nudging the ones under
/// it; then four of them straighten and move into the deck's four slots, the rest slide clear, the deck's canvas
/// opens under them, and the slot numbers arrive and stand long enough to be read. The four blocks end exactly on
/// the real cards' rects, so the fade that follows is a match cut: each block becomes its card.
///
/// It is paced to be read, not to dazzle: six windows, one landing every quarter second or so, no flashing and no
/// shake. The first cut had nine, a slam from the lens and a shudder, and the numerals were gone before they could
/// be read.
///
/// Its scene file:
///
///     choreography = "pile"
///     lands  [t × 6]   when each window comes to rest, in pile order
///     snap   t         when the pile snaps into the slots
///     until  t         the graphics hold to here…
///     fade   s         …and the composer fades them off the real deck over this long
///
/// and its bindings: the cells `slots.0` to `slots.3` (the four real cards, left to right) and `tray` (the real
/// picture's rect, where the canvas opens). The frames are opaque, on black. No words: the numerals are the only
/// glyphs.
final class Pile: Drawing {
    /// A window of the pile: its color and size, where and at what tilt it comes to rest, the way it flies in
    /// from, when it lands, and the slot it survives into (nil: thrown clear at the snap).
    struct Win {
        let color: CGColor
        let w: Double, h: Double
        let cx: Double, cy: Double
        let angle: Double
        let from: (Double, Double)
        let land: Double
        let slot: Int?
    }
    /// What a window looks like at one moment.
    struct Pose {
        var cx: Double, cy: Double, w: Double, h: Double, angle: Double, scale: Double
        var radius: Double, bar: Double
        var alpha: Double = 1
        var numeral: (scale: Double, alpha: Double)? = nil
    }

    let env: Env
    /// What the GPU painter keeps of the pile between pictures.
    let paintStore = PaintStore()
    let until: Double
    let hold: Double
    let fade: Double
    let snap: Double
    let wins: [Win]
    let slots: [[Double]]
    let tray: [Double]
    let ink: CGColor
    let flight = 0.42

    var fadeOut: (at: Double, dur: Double)? { (hold, fade) }

    init(_ t: Table, _ env: Env) throws {
        self.env = env
        try t.only(["choreography", "size", "fps", "style", "cells", "lands", "snap", "until", "fade"])
        let lands = try t.require("lands", try t.numbers("lands", count: [6]))
        snap = try t.require("snap", try t.number("snap"))
        fade = try t.number("fade", or: 0.35)
        // `until` in the scene is when the fade starts; the drawing runs through the fade.
        hold = try t.require("until", try t.number("until"))
        until = hold + fade
        slots = try (0..<4).map { try env.rect("slots.\($0)", in: \.cells, what: "the pile's slot \($0 + 1)") }
        tray = try env.rect("tray", in: \.cells, what: "the pile's tray")
        ink = try env.style.color("ink")
        // The survivors run warm to cool across the slots; the rest are the colors that do not stay.
        func c(_ role: String) throws -> CGColor { try env.style.color(role) }
        wins = [
            Win(color: try c("orange"), w: 760, h: 560, cx: 330, cy: 520, angle: -9, from: (-1, -0.35), land: lands[0], slot: 0),
            Win(color: try c("violet"), w: 700, h: 520, cx: 760, cy: 1330, angle: 10, from: (1, 0.2), land: lands[1], slot: nil),
            Win(color: try c("teal"), w: 640, h: 760, cx: 730, cy: 700, angle: 6, from: (0.3, -1), land: lands[2], slot: 2),
            Win(color: try c("blue"), w: 720, h: 540, cx: 400, cy: 1090, angle: -5, from: (-1, 0.1), land: lands[3], slot: 3),
            Win(color: try c("pink"), w: 620, h: 480, cx: 300, cy: 1580, angle: -11, from: (-0.6, 1), land: lands[4], slot: nil),
            Win(color: try c("yellow"), w: 680, h: 600, cx: 720, cy: 1600, angle: -7, from: (0.2, 1), land: lands[5], slot: 1),
        ]
    }

    func pose(_ i: Int, _ t: Double) -> Pose? {
        let win = wins[i]
        let W = env.width, H = env.height
        let start = win.land - flight
        if t < start { return nil }
        var p = Pose(cx: win.cx, cy: win.cy, w: win.w, h: win.h, angle: win.angle, scale: 1, radius: 30, bar: min(win.h * 0.12, 66))
        // The flight in: from off the frame along `from`, easing to rest.
        let u = (t - start) / flight
        if u < 1 {
            let n = (win.from.0 * win.from.0 + win.from.1 * win.from.1).squareRoot()
            let away = 1700 * (1 - outCubic(u))
            p.cx += win.from.0 / n * away
            p.cy += win.from.1 / n * away
            p.angle += lerp(win.angle > 0 ? 6 : -6, 0, outCubic(u))
        }
        // Every later landing nudges it: a small push away from the newcomer that eases back, with no ringing.
        for j in (i + 1)..<max(i + 1, wins.count) where wins[j].land <= t {
            let dt = t - wins[j].land
            let amp = 7.0 * exp(-dt / 0.14)
            var dx = win.cx - wins[j].cx, dy = win.cy - wins[j].cy
            let d = max((dx * dx + dy * dy).squareRoot(), 1)
            dx /= d; dy /= d
            p.cx += dx * amp
            p.cy += dy * amp
            p.angle += (i % 2 == 0 ? 1 : -1) * amp * 0.09
        }
        // The breath before the snap: the pile draws in on the tray's middle.
        let mx = tray[0] + tray[2] / 2, my = tray[1] + tray[3] / 2
        let squeeze = inCubic((t - (snap - 0.2)) / 0.2) * 0.04
        p.cx = lerp(p.cx, mx, squeeze)
        p.cy = lerp(p.cy, my, squeeze)
        p.scale *= 1 - squeeze * 0.6
        if t < snap { return p }
        if let k = win.slot {
            // Into its slot: straightened and resized, with only a hair of overshoot.
            let s = slots[k]
            let v = (t - snap - 0.04 * Double(k)) / 0.42
            let e = outBack(v, 0.6), flat = outCubic(v * 1.4)
            p.cx = lerp(p.cx, s[0] + s[2] / 2, e)
            p.cy = lerp(p.cy, s[1] + s[3] / 2, e)
            p.w = lerp(p.w, s[2], e)
            p.h = lerp(p.h, s[3], e)
            p.scale = lerp(p.scale, 1, flat)
            p.angle = lerp(p.angle, 0, flat)
            p.radius = lerp(p.radius, 12, flat)
            p.bar = lerp(p.bar, 44, flat)
            // Its number: a small settle, not a stamp, and then it stands still to be read.
            let n = (t - snap - 0.3 - 0.06 * Double(k)) / 0.2
            if n > 0 { p.numeral = (scale: lerp(1.25, 1, outCubic(n)), alpha: clamp(n * 2.5)) }
        } else {
            // Slid clear, outward from the middle of the frame, with a slight turn.
            let v = (t - snap - 0.012 * Double(i)) / 0.45
            var dx = win.cx - W / 2, dy = win.cy - H / 2
            if abs(dx) + abs(dy) < 60 { dx = 0.25; dy = 1 }
            let d = (dx * dx + dy * dy).squareRoot()
            let far = 2300 * inCubic(v)
            p.cx += dx / d * far
            p.cy += dy / d * far
            p.angle += (i % 2 == 0 ? 25 : -25) * inCubic(v)
            if v >= 1 { return nil }
        }
        return p
    }

    /// The numerals are set in the built-in IBM Plex Sans Bold, like every face Liven draws content in by default.
    let numeralFont: NSFont = FontCatalog.fallback(210)

    func image(at t: Double, panels: [Panel]) throws -> CGImage {
        guard panels.isEmpty else { throw LivenError("the pile draws whole frames only: a still of it takes `--at`, not `--panel`") }
        return try image(at: t, scale: 1, ground: true)
    }

    func image(at t: Double, scale: Double, ground: Bool) throws -> CGImage {
        try MetalPainter.picture(store: paintStore) { try plan(at: t, scale: scale, ground: ground) }
    }

    var summary: [String] {
        [
            "style \(env.style.name), \(Int(env.width)) × \(Int(env.height)) at \(Int(env.fps)) fps, \(frames) frames, to \(String(format: "%.2f", until)) s",
            "the pile: six windows landing at " + wins.map { String(format: "%.2f", $0.land) }.joined(separator: ", ") + ", the snap at \(String(format: "%.2f", snap)), fading from \(String(format: "%.2f", hold))",
        ] + (env.style.missingNote.map { [$0] } ?? [])
    }
}
