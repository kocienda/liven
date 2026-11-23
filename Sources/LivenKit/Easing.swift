import CoreGraphics
import Foundation

// The curves every scene moves on. One copy, so two scenes cannot drift apart.

public func clamp(_ x: Double) -> Double { min(max(x, 0), 1) }
public func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }
public func outCubic(_ u: Double) -> Double { let v = clamp(u) - 1; return 1 + v * v * v }
public func inCubic(_ u: Double) -> Double { let v = clamp(u); return v * v * v }
public func inOutCubic(_ u: Double) -> Double { let v = clamp(u); return v < 0.5 ? 4 * v * v * v : 1 - pow(-2 * v + 2, 3) / 2 }
/// An ease that overshoots its rest and comes back: a thing arriving with weight.
public func outBack(_ u: Double, _ c: Double = 1.70158) -> Double { let v = clamp(u) - 1; return 1 + (c + 1) * v * v * v + c * v * v }
public func sine(_ u: Double) -> Double { 0.5 - 0.5 * cos(.pi * clamp(u)) }

/// "#rrggbb" as an sRGB colour, or "#rrggbbaa", whose last two digits are its opacity, times `alpha`.
public func rgb(_ hex: String, _ alpha: CGFloat = 1) -> CGColor {
    let digits = hex.dropFirst()
    let v = UInt32(digits.prefix(6), radix: 16) ?? 0
    let own = digits.count == 8 ? CGFloat(UInt32(digits.suffix(2), radix: 16) ?? 255) / 255 : 1
    return CGColor(srgbRed: CGFloat((v >> 16) & 255) / 255, green: CGFloat((v >> 8) & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: alpha * own)
}

/// What went wrong, in words the person who wrote the scene can act on.
public struct LivenError: Error, CustomStringConvertible {
    public let description: String
    public init(_ description: String) { self.description = description }
}
