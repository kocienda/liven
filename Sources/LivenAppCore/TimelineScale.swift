import Foundation

/// The timeline's horizontal scale: how many points a second of the scene takes. At rest it fits the whole scene and
/// half a second past its end into the lanes' width, so there is somewhere to drag a thing beyond the end; zoomed it
/// widens, up to a frame every `framePoints`, and the lanes scroll sideways.
public struct TimelineScale: Equatable {
    /// The time shown past the scene's end, greyed.
    public static let margin = 0.5
    /// The widest zoom: one frame every this many points.
    public static let framePoints = 8.0

    /// Points per second.
    public let pointsPerSecond: Double
    /// The scene's length the scale was made for.
    public let length: Double

    public init(pointsPerSecond: Double, length: Double) {
        self.pointsPerSecond = pointsPerSecond
        self.length = length
    }

    /// The scale for a scene `length` seconds long at `fps`, in lanes `width` points wide, at `zoom` from 0 (the whole
    /// scene fits) to 1 (a frame every `framePoints`), each step of zoom multiplying the scale alike.
    public static func fitted(width: Double, length: Double, fps: Double, zoom: Double = 0) -> TimelineScale {
        let span = max(length, 0) + margin
        let fit = max(width, 1) / span
        let most = max(fit, framePoints * max(fps, 1))
        let z = min(max(zoom, 0), 1)
        return TimelineScale(pointsPerSecond: fit * pow(most / fit, z), length: max(length, 0))
    }

    /// The width of the whole span, the scene and its margin, in points.
    public var contentWidth: Double { (length + Self.margin) * pointsPerSecond }

    /// Where a time stands, in points from the lanes' left edge.
    public func x(of time: Double) -> Double { time * pointsPerSecond }

    /// The time at `x` points from the lanes' left edge.
    public func time(at x: Double) -> Double { x / pointsPerSecond }

    /// The steps between ticks the ruler chooses from, in seconds.
    static let steps = [0.01, 0.02, 0.05, 0.1, 0.2, 0.25, 0.5, 1, 2, 5, 10, 15, 30, 60, 120, 300, 600]

    /// The ruler's ticks: a `minor` step whose ticks are at least `minorGap` points apart, and a `major` one, a whole
    /// number of minors, whose labels are at least `labelGap` apart.
    public func ticks(minorGap: Double = 8, labelGap: Double = 56) -> (minor: Double, major: Double) {
        let minor = Self.steps.first { $0 * pointsPerSecond >= minorGap } ?? Self.steps.last!
        let major = Self.steps.first { $0 >= minor && $0 * pointsPerSecond >= labelGap && Self.multiple($0, of: minor) } ?? max(minor, Self.steps.last!)
        return (minor, major)
    }

    static func multiple(_ a: Double, of b: Double) -> Bool {
        let n = a / b
        return abs(n - n.rounded()) < 1e-9
    }

    /// A tick's label: whole seconds as `3 s`, otherwise as few places as the step needs (`1.5`, `0.25`).
    public static func label(_ time: Double, step: Double) -> String {
        let places = step >= 1 ? 0 : step >= 0.1 && multiple(step, of: 0.1) ? 1 : 2
        if places == 0 { return "\(Int(time.rounded())) s" }
        return String(format: "%.\(places)f", time)
    }
}

/// The timeline's heights, and the one the window keeps in the defaults.
public enum TimelineHeights {
    /// Play, the readout, loop and zoom.
    public static let strip = 28.0
    /// The beats and the end in a band of their own over the seconds, so a marker's name never covers a second's;
    /// then the seconds, their ticks and the playhead's head.
    public static let ruler = beatBand + 24.0
    /// The ruler's band for the markers' names.
    public static let beatBand = 16.0
    /// One shape or group.
    public static let row = 22.0
    /// The rows a timeline starts with.
    public static let startingRows = 6
    /// The transport's height the timeline took the place of: a new window is taller by the difference.
    public static let transport = 40.0

    /// The strip and the ruler: what is left when the timeline is folded, which still plays and scrubs.
    public static var folded: Double { strip + ruler }
    /// The strip, the ruler and the starting rows.
    public static var starting: Double { folded + row * Double(startingRows) }

    /// A dragged height kept between the folded one and what leaves the canvas `leastCanvas` of `available`, the
    /// height the canvas and the timeline share.
    public static func clamp(_ height: Double, available: Double, leastCanvas: Double) -> Double {
        max(folded, min(height, available - leastCanvas))
    }
}

/// The timeline's settings, in the app's defaults, for every window: its height and whether it is folded.
extension Settings {
    static let timelineHeightKey = "TimelineHeight"
    static let timelineFoldedKey = "TimelineFolded"

    /// The timeline's height as last dragged, never less than folded; the starting height until it is dragged.
    public var timelineHeight: Double {
        get {
            let h = defaults.double(forKey: Self.timelineHeightKey)
            return h > 0 ? max(h, TimelineHeights.folded) : TimelineHeights.starting
        }
        nonmutating set { defaults.set(newValue, forKey: Self.timelineHeightKey) }
    }

    /// Whether View ▸ Hide Timeline has folded it to the strip and the ruler.
    public var timelineFolded: Bool {
        get { defaults.bool(forKey: Self.timelineFoldedKey) }
        nonmutating set { defaults.set(newValue, forKey: Self.timelineFoldedKey) }
    }
}
