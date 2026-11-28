// The color the canvas draws a selection in: chosen against the ground the frame shows, every time the frame changes,
// so it stands out whatever color the scene's ground is, the style's or one the user set. The system's accent is
// first choice; where it is too near the ground in lightness or in hue, the first of a few bright inks that is far
// enough from it in both, and where none is, white or black, whichever stands further from it. One of those two
// always clears the WCAG contrast a control's edge needs (3:1), so the ink is never lost in the ground.

import Foundation

public enum SelectionInk {
    /// A color in sRGB, each channel 0 to 1.
    public struct RGB: Equatable, Sendable {
        public var r: Double, g: Double, b: Double
        public init(_ r: Double, _ g: Double, _ b: Double) { (self.r, self.g, self.b) = (r, g, b) }
    }

    /// The contrast a selection must have against its ground: WCAG's for the edge of a control.
    public static let leastContrast = 3.0
    /// How far apart in hue the ink and a colored ground must be, in degrees.
    public static let leastHueDistance = 60.0
    /// How saturated a ground must be before its hue counts.
    static let colored = 0.2

    /// The inks tried after the accent, in order: magenta, orange, yellow and cyan.
    public static let inks: [RGB] = [RGB(1, 0.1, 0.75), RGB(1, 0.55, 0), RGB(1, 0.85, 0), RGB(0, 0.9, 1)]
    public static let white = RGB(1, 1, 1), black = RGB(0, 0, 0)

    /// The ink a selection is drawn in over `ground`, the accent first.
    public static func ink(over ground: RGB, accent: RGB) -> RGB {
        for candidate in [accent] + inks where fits(candidate, over: ground) { return candidate }
        return contrast(white, ground) >= contrast(black, ground) ? white : black
    }

    /// Whether `ink` stands out from `ground`: enough contrast, and, over a colored ground, a hue far enough from it.
    static func fits(_ ink: RGB, over ground: RGB) -> Bool {
        guard contrast(ink, ground) >= leastContrast else { return false }
        guard saturation(ground) >= colored, saturation(ink) >= colored else { return true }
        return hueDistance(hue(ink), hue(ground)) >= leastHueDistance
    }

    /// The WCAG contrast ratio of two colors, 1 to 21.
    public static func contrast(_ a: RGB, _ b: RGB) -> Double {
        let la = luminance(a), lb = luminance(b)
        return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
    }

    /// WCAG's relative luminance.
    public static func luminance(_ c: RGB) -> Double {
        func linear(_ v: Double) -> Double {
            let v = min(max(v, 0), 1)
            return v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(c.r) + 0.7152 * linear(c.g) + 0.0722 * linear(c.b)
    }

    static func saturation(_ c: RGB) -> Double {
        let hi = max(c.r, c.g, c.b), lo = min(c.r, c.g, c.b)
        return hi <= 0 ? 0 : (hi - lo) / hi
    }

    /// The hue in degrees, 0 to 360.
    static func hue(_ c: RGB) -> Double {
        let hi = max(c.r, c.g, c.b), lo = min(c.r, c.g, c.b), d = hi - lo
        guard d > 0 else { return 0 }
        let h: Double
        if hi == c.r { h = (c.g - c.b) / d }
        else if hi == c.g { h = (c.b - c.r) / d + 2 }
        else { h = (c.r - c.g) / d + 4 }
        return (h * 60 + 360).truncatingRemainder(dividingBy: 360)
    }

    static func hueDistance(_ a: Double, _ b: Double) -> Double {
        let d = abs(a - b).truncatingRemainder(dividingBy: 360)
        return min(d, 360 - d)
    }

    /// The ground of a frame from the pixels round its edge, which is where the ground shows most: the median of each
    /// channel, each pixel first laid over `behind` (the checkerboard's gray) as far as it is clear. `pixels` is RGBA,
    /// 8 bits a channel, premultiplied, `width` by `height`, rows packed.
    public static func ground(edgeOf pixels: [UInt8], width: Int, height: Int, behind: RGB) -> RGB {
        guard width > 0, height > 0, pixels.count >= width * height * 4 else { return behind }
        var rs: [Double] = [], gs: [Double] = [], bs: [Double] = []
        func take(_ x: Int, _ y: Int) {
            let i = (y * width + x) * 4
            let a = Double(pixels[i + 3]) / 255
            rs.append(Double(pixels[i]) / 255 + behind.r * (1 - a))
            gs.append(Double(pixels[i + 1]) / 255 + behind.g * (1 - a))
            bs.append(Double(pixels[i + 2]) / 255 + behind.b * (1 - a))
        }
        for x in 0..<width {
            take(x, 0)
            if height > 1 { take(x, height - 1) }
        }
        if height > 2 {
            for y in 1..<(height - 1) {
                take(0, y)
                if width > 1 { take(width - 1, y) }
            }
        }
        func median(_ v: [Double]) -> Double { v.sorted()[v.count / 2] }
        return RGB(min(median(rs), 1), min(median(gs), 1), min(median(bs), 1))
    }
}
