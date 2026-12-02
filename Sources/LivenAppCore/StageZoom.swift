import CoreGraphics
import Foundation

/// How large the Stage shows the frame, as Final Cut Pro's viewer does: fitted to the Stage, or at a percentage, 100%
/// being one pixel of the scene to one point of the screen. Zoomed past the Stage, the frame stands with the scene
/// point `center` at the Stage's middle, held so the frame always covers the Stage along a side it overflows, and
/// centered along a side it does not.
public enum StageZoom: Equatable, Sendable {
    case fit
    /// Points per scene pixel, times 100.
    case percent(Double)

    /// The percentages the zoom menu offers, and Zoom In and Zoom Out step between.
    public static let levels: [Double] = [12.5, 25, 50, 100, 150, 200, 400, 600]
    /// The least and greatest a pinch goes to.
    public static let least = 12.5, most = 600.0

    /// A percentage as the menu writes it: whole where it is whole, else to one decimal.
    public static func title(_ percent: Double) -> String {
        let p = (percent * 10).rounded() / 10
        return p == p.rounded() ? "\(Int(p))%" : String(format: "%.1f%%", p)
    }

    /// The scale shown, points per scene pixel, where `fitting` is the scale at which the frame fits the Stage.
    public func scale(fitting: Double) -> Double {
        switch self {
        case .fit: return fitting
        case .percent(let p): return p / 100
        }
    }

    /// The scale that fits a scene of `scene` pixels in a Stage of `bounds` points.
    public static func fitting(scene: CGSize, in bounds: CGSize) -> Double {
        guard scene.width > 0, scene.height > 0 else { return 1 }
        return Double(min(bounds.width / scene.width, bounds.height / scene.height))
    }

    /// The next level above `scale`, the greatest where none is.
    public static func zoomedIn(from scale: Double) -> StageZoom {
        let p = scale * 100
        return .percent(levels.first { $0 > p * 1.001 } ?? most)
    }

    /// The next level below `scale`, the least where none is.
    public static func zoomedOut(from scale: Double) -> StageZoom {
        let p = scale * 100
        return .percent(levels.last { $0 < p / 1.001 } ?? least)
    }

    /// `scale` grown by a pinch's `magnification`, held between the least and the greatest.
    public static func pinched(from scale: Double, by magnification: Double) -> StageZoom {
        .percent(min(max(scale * (1 + magnification) * 100, least), most))
    }

    /// Where the frame stands in a Stage of `bounds` points (origin at the bottom left) at `scale`, with the scene point
    /// `center` (from the scene's top left; nil for the scene's middle) at the Stage's middle, held so the frame covers
    /// the Stage along a side it overflows and is centered along one it does not; on whole points. Also the center as
    /// held, which is the one to keep.
    public static func place(scene: CGSize, in bounds: CGSize, scale: Double, center: CGPoint?) -> (frame: CGRect, center: CGPoint) {
        guard scene.width > 0, scene.height > 0, bounds.width > 0, bounds.height > 0, scale > 0 else {
            return (.zero, CGPoint(x: scene.width / 2, y: scene.height / 2))
        }
        let s = CGFloat(scale)
        let w = (scene.width * s).rounded(), h = (scene.height * s).rounded()
        let c = center ?? CGPoint(x: scene.width / 2, y: scene.height / 2)
        func origin(length: CGFloat, room: CGFloat, wanted: CGFloat) -> CGFloat {
            length <= room ? ((room - length) / 2).rounded() : min(max(wanted, room - length), 0).rounded()
        }
        let x = origin(length: w, room: bounds.width, wanted: bounds.width / 2 - c.x * s)
        // The scene counts down from its top; the Stage up from its bottom.
        let y = origin(length: h, room: bounds.height, wanted: bounds.height / 2 - (scene.height - c.y) * s)
        let frame = CGRect(x: x, y: y, width: w, height: h)
        let held = CGPoint(x: (bounds.width / 2 - x) / s, y: scene.height - (bounds.height / 2 - y) / s)
        return (frame, held)
    }
}
