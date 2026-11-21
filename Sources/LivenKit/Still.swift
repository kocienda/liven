import Foundation

/// How big a still is drawn: so many times the frame's size, or one side in pixels with the other following, so
/// the frame keeps its shape either way.
public enum StillSize: Equatable {
    case scale(Double)
    case width(Int)
    case height(Int)

    /// The most pixels a still has on a side.
    public static let largest = 16384

    /// The scale that draws a `width` by `height` frame at this size. It is refused where it is not a size at all,
    /// or where either side would pass `largest`.
    public func scale(width: Double, height: Double) throws -> Double {
        let scale: Double
        switch self {
        case .scale(let s):
            guard s.isFinite, s > 0 else { throw LivenError("a still's scale is a number above 0, not \(s)") }
            scale = s
        case .width(let px):
            guard px >= 1 else { throw LivenError("a still's width is a whole number of pixels from 1, not \(px)") }
            scale = Double(px) / width
        case .height(let px):
            guard px >= 1 else { throw LivenError("a still's height is a whole number of pixels from 1, not \(px)") }
            scale = Double(px) / height
        }
        let w = (width * scale).rounded(), h = (height * scale).rounded()
        guard w <= Double(StillSize.largest), h <= Double(StillSize.largest) else {
            throw LivenError("a still is at most \(StillSize.largest) pixels a side, and this one would be \(Int(w)) × \(Int(h))")
        }
        return scale
    }
}

public extension Drawing {
    /// The scale that draws this drawing's frame at `size`.
    func scale(for size: StillSize) throws -> Double {
        try size.scale(width: env.width, height: env.height)
    }

    /// The second a still of the scene's `[stills]` names.
    func time(ofStill name: String) throws -> Double {
        guard let scene = self as? Scene else { throw LivenError("no still `\(name)`: only a scene keeps `[stills]`") }
        guard let t = scene.stills[name] else {
            let have = scene.stills.keys.sorted()
            throw LivenError("no still `\(name)` (the scene has: \(have.isEmpty ? "none" : have.joined(separator: ", ")))")
        }
        return t
    }
}
