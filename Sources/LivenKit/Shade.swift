import Foundation

/// A contact shadow's shape, read off the lighting spike's mannequin, plant and sideboard: an ellipse as wide as the
/// thing's footprint, what it draws in its lowest `foot` of its height, and `spread` of its height wider; `depth`
/// deep and leaning `lean` across the frame, each of its width or its height, the smaller, the lean times the
/// light's lean across the frame; and none under a thing `least` px tall, where the manner sheds fine light, as the
/// panel's shadow is shed.
enum ContactShadow {
    static let foot = 0.25
    static let spread = 0.2
    static let depth = 0.2
    static let lean = 0.25
    static let least = 80.0
}

/// A color's deeper tones, by one rule: a role's named shade where the style has one, and else the palette's own
/// step, each tone L, a and b times `Shade.step` in OKLab with the hue kept. Every deeper tone the engine draws and
/// Bingo's `shade` read it.
enum Shade {
    /// How much each tone keeps of the one before it, in OKLab's L, a and b: fitted to the palette's named shades.
    static let step = 0.83

    /// The deepest tone asked for: a mesh's last of the twelve it may be painted in (`SurfacePaint.mostTones`).
    static let deepest = 11.0

    /// `color` (a role or `#rrggbb[aa]`) `depth` tones deep, as hex: 0 the color, 1 its shade. A color with a named
    /// shade is that shade exactly at 1, laid between the two in OKLab below 1 and stepped from the shade past it;
    /// any other is stepped from itself. Alpha is kept.
    static func of(_ color: String, depth: Double, style: Style) throws -> String {
        guard depth.isFinite, (0...deepest).contains(depth) else {
            throw LivenError("a shade's depth is from 0 to \(Int(deepest)) tones, and \(depth) is not")
        }
        let hex = try style.hex(color)
        guard let (rgb, alpha) = parse(hex) else {
            throw LivenError("`\(color)` is no color: write a role or hex, as `#e05a3a`")
        }
        let c = oklab(rgb)
        var out: SIMD3<Double>
        if let named = try named(color, hex: hex, style: style), let (s, _) = parse(named) {
            let shade = oklab(s)
            out = depth <= 1 ? c + (shade - c) * depth : shade * pow(step, depth - 1)
        } else {
            out = c * pow(step, depth)
        }
        return write(srgb(out), alpha: alpha)
    }

    /// The color `share` of the way from hex `a` to hex `b` in OKLab, as hex with `a`'s alpha: 0 `a` and 1 `b`.
    static func between(_ a: String, _ b: String, share: Double) throws -> String {
        guard let (x, alpha) = parse(a), let (y, _) = parse(b) else { throw LivenError("`\(a)` or `\(b)` is no color in hex") }
        if share >= 1 { return write(y, alpha: alpha) }
        let p = oklab(x), q = oklab(y)
        return write(srgb(p + (q - p) * share), alpha: alpha)
    }

    /// The shade the style names for a color: `<role>-shade` for a role that has one, else that of the first role, by
    /// name, whose hex is the color's six digits.
    static func named(_ color: String, hex: String, style: Style) throws -> String? {
        if !color.hasPrefix("#"), style.has("\(color)-shade") { return try style.hex("\(color)-shade") }
        let six = String(hex.lowercased().prefix(7))
        // The roles with a shade, by name: each `<role>-shade` the palette or the underlay names whose `<role>` one
        // of them names too. Found from the few shades, never by sorting every role, since a formula's color asks
        // this in every frame.
        var roles = underlayShaded.filter { style.palette[$0 + "-shade"] == nil && (style.palette[$0] != nil || Style.underlay[$0] != nil) }
        for name in style.palette.keys where name.hasSuffix("-shade") {
            let role = String(name.dropLast(6))
            if !role.hasSuffix("-shade"), style.palette[role] != nil || Style.underlay[role] != nil { roles.append(role) }
        }
        roles.sort()
        for role in roles {
            guard let h = try? style.hex(role), h.lowercased().prefix(7) == six else { continue }
            return try style.hex("\(role)-shade")
        }
        return nil
    }

    /// The roles the underlay names a shade for, less any that is itself a shade.
    private static let underlayShaded: [String] = Style.underlay.keys.compactMap { name -> String? in
        guard name.hasSuffix("-shade") else { return nil }
        let role = String(name.dropLast(6))
        return role.hasSuffix("-shade") ? nil : role
    }

    /// The distance between two hex colors in OKLab, for tests and fits.
    static func distance(_ a: String, _ b: String) -> Double? {
        guard let (x, _) = parse(a), let (y, _) = parse(b) else { return nil }
        let d = oklab(x) - oklab(y)
        return (d * d).sum().squareRoot()
    }

    // MARK: - sRGB and OKLab

    /// `#rrggbb` or `#rrggbbaa` as channels from 0 to 1 and its alpha byte, nil where it is neither.
    static func parse(_ hex: String) -> (SIMD3<Double>, String?)? {
        guard hex.hasPrefix("#") else { return nil }
        let digits = hex.dropFirst()
        guard digits.count == 6 || digits.count == 8, let v = UInt32(digits.prefix(6), radix: 16) else { return nil }
        let rgb = SIMD3(Double((v >> 16) & 255), Double((v >> 8) & 255), Double(v & 255)) / 255
        return (rgb, digits.count == 8 ? String(digits.suffix(2)) : nil)
    }

    static func write(_ rgb: SIMD3<Double>, alpha: String?) -> String {
        let k = [rgb.x, rgb.y, rgb.z].map { Int((Swift.min(Swift.max($0, 0), 1) * 255).rounded()) }
        return String(format: "#%02x%02x%02x", k[0], k[1], k[2]) + (alpha ?? "")
    }

    static func linear(_ u: Double) -> Double { u <= 0.04045 ? u / 12.92 : pow((u + 0.055) / 1.055, 2.4) }
    static func gamma(_ u: Double) -> Double { u <= 0.0031308 ? u * 12.92 : 1.055 * pow(u, 1 / 2.4) - 0.055 }

    /// sRGB to OKLab (D65, Ottosson's matrices).
    static func oklab(_ c: SIMD3<Double>) -> SIMD3<Double> {
        let r = linear(c.x), g = linear(c.y), b = linear(c.z)
        let l = cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
        let m = cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
        let s = cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
        return SIMD3(0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
                     1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
                     0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s)
    }

    /// OKLab to sRGB, each channel left unclamped.
    static func srgb(_ lab: SIMD3<Double>) -> SIMD3<Double> {
        let l = lab.x + 0.3963377774 * lab.y + 0.2158037573 * lab.z
        let m = lab.x - 0.1055613458 * lab.y - 0.0638541728 * lab.z
        let s = lab.x - 0.0894841775 * lab.y - 1.2914855480 * lab.z
        let l3 = l * l * l, m3 = m * m * m, s3 = s * s * s
        let r = 4.0767416621 * l3 - 3.3077115913 * m3 + 0.2309699292 * s3
        let g = -1.2684380046 * l3 + 2.6097574011 * m3 - 0.3413193965 * s3
        let b = -0.0041960863 * l3 - 0.7034186147 * m3 + 1.7076147010 * s3
        return SIMD3(gamma(Swift.max(r, 0)), gamma(Swift.max(g, 0)), gamma(Swift.max(b, 0)))
    }
}
