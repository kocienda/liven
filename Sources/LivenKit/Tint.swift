import CoreGraphics

/// A paint resolved to its colors: what a move's `color` or `stroke` blends from and to. A `Fill` cannot give a
/// gradient's colors back, and a `Gradient` holds names the style resolves only as it draws, so a blend works on
/// these.
enum Ink {
    case color(CGColor)
    case gradient(places: [Double], colors: [CGColor], angle: Double, radial: Bool)

    static let space = CGColorSpace(name: CGColorSpace.sRGB)!

    init(_ fill: Fill, _ style: Style) throws {
        switch fill {
        case .color(let c): self = .color(c)
        case .gradient(let g, _):
            // A loop, not a closure: a closure that captures `style` copies it whole.
            var colors: [CGColor] = []
            colors.reserveCapacity(g.stops.count)
            for stop in g.stops { colors.append(try style.color(stop.color)) }
            self = .gradient(places: g.stops.map(\.at), colors: colors, angle: g.angle, radial: g.radial)
        }
    }

    /// The flat color, for a kind that draws with one.
    var flat: CGColor? {
        if case .color(let c) = self { return c }
        return nil
    }

    /// What a shape draws with.
    var fill: Fill {
        switch self {
        case .color(let c): return .color(c)
        case .gradient(let places, let colors, let angle, let radial):
            var locations = places.map { CGFloat($0) }
            let g = CGGradient(colorsSpace: Ink.space, colors: colors as CFArray, locations: &locations)!
            // The painter reads only the gradient's angle and kind; the colors are the `CGGradient`'s.
            return .gradient(Gradient(stops: places.map { Gradient.Stop(at: $0, color: "") }, angle: angle, radial: radial), g)
        }
    }

    /// The same paint with nothing of it showing, which a paint blends from where there was none.
    var clear: Ink {
        switch self {
        case .color(let c): return .color(c.copy(alpha: 0) ?? c)
        case .gradient(let places, let colors, let angle, let radial):
            return .gradient(places: places, colors: colors.map { $0.copy(alpha: 0) ?? $0 }, angle: angle, radial: radial)
        }
    }

    /// `from` blended `u` of the way to `to`: `from` itself at 0 and before, `to` itself at 1 and after. A missing
    /// `from` is `to` with nothing showing. Colors blend premultiplied in sRGB; a color and a gradient blend as a
    /// gradient of the color at the other's places; two gradients blend stop for stop, and a linear one's angle.
    static func blend(from: Ink?, to: Ink, u: Double) -> Ink {
        let from = from ?? to.clear
        if u <= 0 { return from }
        if u >= 1 { return to }
        switch (from, to) {
        case (.color(let a), .color(let b)):
            return .color(mix(a, b, u))
        case (.color(let a), .gradient(let places, let colors, let angle, let radial)):
            return .gradient(places: places, colors: colors.map { mix(a, $0, u) }, angle: angle, radial: radial)
        case (.gradient(let places, let colors, let angle, let radial), .color(let b)):
            return .gradient(places: places, colors: colors.map { mix($0, b, u) }, angle: angle, radial: radial)
        case (.gradient(let p0, let c0, let a0, let r0), .gradient(let p1, let c1, let a1, let r1)):
            // Read refuses a pair that cannot blend; were one to reach here it would change at the middle.
            guard r0 == r1, p0.count == p1.count else { return u < 0.5 ? from : to }
            return .gradient(places: zip(p0, p1).map { lerp($0, $1, u) }, colors: zip(c0, c1).map { mix($0, $1, u) }, angle: lerp(a0, a1, u), radial: r1)
        }
    }

    /// Nil when `a` can blend to `b`; else what differs between them, for the refusal.
    static func compatible(_ a: Ink?, _ b: Ink) -> String? {
        guard case .gradient(let p0, _, _, let r0)? = a, case .gradient(let p1, _, _, let r1) = b else { return nil }
        if r0 != r1 { return "a \(r0 ? "radial" : "linear") gradient and a \(r1 ? "radial" : "linear") one" }
        if p0.count != p1.count { return "a gradient of \(p0.count) stops and one of \(p1.count)" }
        return nil
    }

    /// Two colors blended premultiplied in sRGB; a clear color where nothing of either shows.
    static func mix(_ a: CGColor, _ b: CGColor, _ u: Double) -> CGColor {
        let x = components(a), y = components(b)
        let alpha = lerp(x[3], y[3], u)
        guard alpha > 0 else { return CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0) }
        let c = (0..<3).map { lerp(x[$0] * x[3], y[$0] * y[3], u) / alpha }
        return CGColor(srgbRed: c[0], green: c[1], blue: c[2], alpha: alpha)
    }

    /// A color's red, green, blue and alpha in sRGB.
    static func components(_ c: CGColor) -> [Double] {
        let s = c.colorSpace?.name == CGColorSpace.sRGB ? c : (c.converted(to: space, intent: .defaultIntent, options: nil) ?? c)
        let k = (s.components ?? []).map { Double($0) }
        switch k.count {
        case 4: return k
        case 2: return [k[0], k[0], k[0], k[1]]
        default: return [0, 0, 0, Double(c.alpha)]
        }
    }
}

/// The paint a move or an accent has reached, over what a shape was written with: nil members are as written.
struct Tint {
    var color: Ink? = nil
    /// A `page`'s darker tone, or a lit limb's shade side, which follows its color.
    var dark: CGColor? = nil
    /// A mesh's tones past its shade and its shine, which follow its color as its shade does.
    var deeper: [CGColor]? = nil
    var shine: CGColor? = nil
    var stroke: Ink? = nil
    var strokeWidth: Double? = nil

    /// These targets laid over `base`.
    func over(_ base: Tint?) -> Tint {
        var t = base ?? Tint()
        if let color { t.color = color }
        if let dark { t.dark = dark }
        if let deeper { t.deeper = deeper }
        if let shine { t.shine = shine }
        if let stroke { t.stroke = stroke }
        if let strokeWidth { t.strokeWidth = strokeWidth }
        return t
    }

    var isEmpty: Bool { color == nil && dark == nil && deeper == nil && shine == nil && stroke == nil && strokeWidth == nil }

    /// `target`'s members blended `u` of the way from where they stand (`rest`, or as written where `rest` has
    /// none) laid over `rest`: what a move or an accent shows in mid-flight.
    static func blend(from rest: Tint?, written: Tint?, to target: Tint, u: Double) -> Tint {
        var out = rest ?? Tint()
        if let c = target.color { out.color = Ink.blend(from: rest?.color ?? written?.color, to: c, u: u) }
        if let d = target.dark {
            out.dark = Ink.blend(from: (rest?.dark ?? written?.dark).map { .color($0) }, to: .color(d), u: u).flat
        }
        if let s = target.stroke { out.stroke = Ink.blend(from: rest?.stroke ?? written?.stroke, to: s, u: u) }
        if let w = target.strokeWidth {
            let from = rest?.strokeWidth ?? written?.strokeWidth ?? Paint.width
            out.strokeWidth = u <= 0 ? from : u >= 1 ? w : max(0, lerp(from, w, u))
        }
        return out
    }
}

/// A kind whose paint a move can change: what it was written with, which a first paint move blends from.
protocol Tintable {
    var written: Tint { get }
}

extension Block: Tintable {
    var written: Tint { Tint(color: paint.fillInk, stroke: paint.strokeInk, strokeWidth: paint.width) }
}
extension PathShape: Tintable {
    var written: Tint { Tint(color: paint.fillInk, stroke: paint.strokeInk, strokeWidth: paint.width) }
}
extension Pill: Tintable { var written: Tint { Tint(color: .color(fill)) } }
extension Page: Tintable { var written: Tint { Tint(color: .color(fill), dark: dark) } }
extension Wave: Tintable { var written: Tint { Tint(color: .color(ink)) } }
extension Window: Tintable { var written: Tint { Tint(color: .color(fill)) } }
extension Laptop: Tintable { var written: Tint { Tint(color: .color(body)) } }
extension Symbol: Tintable { var written: Tint { Tint(color: .color(fill)) } }
extension Word: Tintable {
    var written: Tint { Tint(color: paint.fillInk, stroke: paint.strokeInk, strokeWidth: paint.width) }
}
