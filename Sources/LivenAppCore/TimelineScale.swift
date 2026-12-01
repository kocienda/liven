import Foundation

/// The timeline's horizontal scale: how many points a second of the scene takes. At rest it fits the whole scene and
/// half a second past its end into the lanes' width, so there is somewhere to drag a thing beyond the end; zoomed it
/// widens, up to a frame every `framePoints`, and the lanes scroll sideways.
public struct TimelineScale: Equatable {
    /// The time shown past the scene's end, grayed.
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
        ticks(from: Self.steps, minorGap: minorGap, labelGap: labelGap)
    }

    /// The ticks from `steps`, smallest first, in seconds.
    func ticks(from steps: [Double], minorGap: Double, labelGap: Double) -> (minor: Double, major: Double) {
        let minor = steps.first { $0 * pointsPerSecond >= minorGap } ?? steps.last!
        let major = steps.first { $0 >= minor && $0 * pointsPerSecond >= labelGap && Self.multiple($0, of: minor) } ?? max(minor, steps.last!)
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

/// What the ruler and the strip's readout count in, chosen under View ▸ Ruler Units for every window. Only what is
/// shown changes: a time typed anywhere is still read as the scene writes it.
public enum RulerUnits: String, CaseIterable {
    /// Seconds, as the scene writes them: `3 s`, `1.5`.
    case seconds
    /// Frames, numbered from 0 as the app numbers them, ticks on whole frames.
    case frames
    /// `HH:MM:SS:FF` at the scene's rate, a second being that many frames.
    case timecode

    /// The name in the menu.
    public var title: String {
        switch self {
        case .seconds: return "Seconds"
        case .frames: return "Frames"
        case .timecode: return "Timecode"
        }
    }

    /// The least room between two labels, which a timecode's length needs more of.
    var labelGap: Double { self == .timecode ? 84 : 56 }

    /// The frames a timecode's second holds: the scene's rate, whole.
    static func rate(_ fps: Double) -> Int { max(Int(fps.rounded()), 1) }

    /// The steps between ticks the ruler chooses from at `fps`, in seconds: whole frames for frames, and for timecode
    /// the frames that divide its second evenly, then whole seconds of it.
    func steps(fps: Double) -> [Double] {
        let fps = fps > 0 ? fps : 30
        switch self {
        case .seconds:
            return TimelineScale.steps
        case .frames:
            return [1, 2, 5, 10, 20, 50, 100, 200, 500, 1000, 2000, 5000, 10000, 20000, 50000].map { $0 / fps }
        case .timecode:
            let rate = Self.rate(fps)
            let within = [1, 2, 3, 4, 5, 6, 8, 10, 12, 15].filter { $0 < rate && rate % $0 == 0 }
            let seconds = [1, 2, 5, 10, 15, 30, 60, 120, 300, 600].map { $0 * rate }
            return (within + seconds).map { Double($0) / fps }
        }
    }

    /// A tick's label at `time`, for ticks `step` apart at `fps`.
    public func label(_ time: Double, step: Double, fps: Double) -> String {
        switch self {
        case .seconds: return TimelineScale.label(time, step: step)
        case .frames: return "\(Self.frame(time, fps: fps))"
        case .timecode: return Self.timecode(frame: Self.frame(time, fps: fps), fps: fps)
        }
    }

    /// The frame a time is, to the nearest.
    public static func frame(_ time: Double, fps: Double) -> Int { Int((time * (fps > 0 ? fps : 30)).rounded()) }

    /// Frame `f` as `HH:MM:SS:FF`, a second being the scene's rate in frames.
    public static func timecode(frame f: Int, fps: Double) -> String {
        let rate = Self.rate(fps), f = max(f, 0)
        let s = f / rate
        return String(format: "%02d:%02d:%02d:%02d", s / 3600, s / 60 % 60, s % 60, f % rate)
    }

    /// The strip's readout at frame `f`, at the transport's left: `1.23 s   frame 37` in seconds, `frame 37` in
    /// frames, and `00:00:01:07   frame 37` in timecode.
    public func readout(frame f: Int, timeline: Timeline) -> String {
        switch self {
        case .seconds: return String(format: "%.2f s   frame %d", timeline.time(of: f), f)
        case .frames: return "frame \(f)"
        case .timecode: return "\(Self.timecode(frame: timeline.clamp(f), fps: timeline.fps))   frame \(f)"
        }
    }

    /// The readout at the transport's right: the last frame's, as a player shows the length opposite the time.
    public func end(timeline: Timeline) -> String { readout(frame: timeline.last, timeline: timeline) }
}

extension TimelineScale {
    /// The ruler's ticks in `units` at `fps`: as `ticks(minorGap:labelGap:)`, from the steps those units count in, so
    /// frames tick on whole frames and timecode on frames that divide its second.
    public func ticks(in units: RulerUnits, fps: Double, minorGap: Double = 8) -> (minor: Double, major: Double) {
        ticks(from: units.steps(fps: fps), minorGap: minorGap, labelGap: units.labelGap)
    }
}

/// The timeline's heights, and the one the window keeps in the defaults.
public enum TimelineHeights {
    /// The Score Header, the transport: the readouts, the five buttons between them, loop and zoom.
    public static let strip = 36.0
    /// The time on top: the seconds, their ticks and the playhead's head; then the beats, the stills and the end in
    /// a band of their own under it, nearer the rows they time, so a marker's name never covers a second's.
    public static let ruler = timeBand + beatBand
    /// The ruler's top band, for the time.
    public static let timeBand = 24.0
    /// One lane of the markers' band: a row of tags, which is the whole band where no tag covers another.
    public static let lane = 18.0
    /// The ruler's band for the markers' names, under the time, one lane tall.
    public static let beatBand = lane
    /// Where the time band stands, in points from the ruler's top.
    public static let timeBandTop = 0.0
    /// Where the markers' band stands, in points from the ruler's top: straight under the time.
    public static let beatBandTop = timeBandTop + timeBand
    /// One shape or group.
    public static let row = 26.0
    /// The rows a timeline starts with.
    public static let startingRows = 6
    /// The transport's height the timeline took the place of: a new window is taller by the difference.
    public static let transport = 40.0

    /// The folded timeline's track stands in from the timeline's sides and its foot by this much.
    public static let foldedInset = 12.0
    /// The folded track: the ruler's two bands and a little under the markers, so a tag stands clear of its edge.
    public static var foldedTrack: Double { ruler + 3 }
    /// The strip and the track with its foot: what is left when the timeline is folded, which still plays and scrubs.
    public static var folded: Double { strip + foldedTrack + foldedInset }
    /// The strip, the ruler and the starting rows.
    public static var starting: Double { strip + ruler + row * Double(startingRows) }

    /// The lanes counted: at least one, at most the most the markers' band grows to.
    static func counted(_ lanes: Int) -> Double { Double(min(max(lanes, 1), MarkerLanes.most)) }
    /// The markers' band with so many lanes in use, each a lane tall.
    public static func beatBand(lanes: Int) -> Double { lane * counted(lanes) }
    /// The ruler with so many lanes of markers under the time.
    public static func ruler(lanes: Int) -> Double { timeBand + beatBand(lanes: lanes) }
    /// The folded track with so many lanes of markers.
    public static func foldedTrack(lanes: Int) -> Double { ruler(lanes: lanes) + 3 }
    /// The folded timeline with so many lanes of markers in its track.
    public static func folded(lanes: Int) -> Double { strip + foldedTrack(lanes: lanes) + foldedInset }
    /// The strip, a ruler of so many lanes and the starting rows.
    public static func starting(lanes: Int) -> Double { strip + ruler(lanes: lanes) + row * Double(startingRows) }

    /// A dragged height kept between the folded one and what leaves the canvas `leastCanvas` of `available`, the
    /// height the canvas and the timeline share; the folded one with its track's lanes of markers.
    public static func clamp(_ height: Double, available: Double, leastCanvas: Double, lanes: Int = 1) -> Double {
        max(folded(lanes: lanes), min(height, available - leastCanvas))
    }
}

/// The timeline's settings, in the app's defaults: the height a new window's has, the one dragged last in any window,
/// whether a new window shows its rows, and what every window's ruler counts in.
extension Settings {
    static let timelineHeightKey = "TimelineHeight"
    static let timelineExpandedKey = "TimelineExpanded"
    static let rulerUnitsKey = "RulerUnits"

    /// The timeline's height as last dragged, never less than folded; the starting height until it is dragged.
    public var timelineHeight: Double {
        get {
            let h = defaults.double(forKey: Self.timelineHeightKey)
            return h > 0 ? max(h, TimelineHeights.folded) : TimelineHeights.starting
        }
        nonmutating set { defaults.set(newValue, forKey: Self.timelineHeightKey) }
    }

    /// Whether a window opens with its timeline expanded, its rows showing, as Settings ▸ Timeline chooses: folded to
    /// the strip and the ruler until it is chosen, the rows being mostly the assistant's to write. Each window then
    /// expands and collapses on its own.
    public var timelineExpanded: Bool {
        get { defaults.bool(forKey: Self.timelineExpandedKey) }
        nonmutating set { defaults.set(newValue, forKey: Self.timelineExpandedKey) }
    }

    /// What the ruler and the readout count in, chosen under View ▸ Ruler Units: seconds until it is chosen.
    public var rulerUnits: RulerUnits {
        get { defaults.string(forKey: Self.rulerUnitsKey).flatMap(RulerUnits.init(rawValue:)) ?? .seconds }
        nonmutating set { defaults.set(newValue.rawValue, forKey: Self.rulerUnitsKey) }
    }
}
