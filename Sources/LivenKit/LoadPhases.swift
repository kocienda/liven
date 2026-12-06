import Foundation

/// Where a load's time went, by phase, wall and processor: what `liven timing --load` prints under each load's line.
/// Installed for the loads a body makes on this thread (`during`), as `FrameKeeping` is; a load marks the end of each
/// of its phases where one is installed (`LoadPhases.current?.mark`), and measures nothing where none is. A movie of
/// shapes has four: `expand`, from the load's start through the cast members' expansion and its sort by `z`, the
/// file's reading with it; `build`, the shapes built and placed, the states read and the checks made; `sweep`, the
/// reads checked and the `frame` formulas swept, or a simulation baked; and `rest`, the change spans and the rest
/// poses. A phase's processor time is the process's, so it counts the workers the phase ran on.
public final class LoadPhases {
    /// One phase: its name, and how long it took in milliseconds.
    public struct Phase: Equatable {
        public let name: String
        public var wall: Double
        public var processor: Double

        public init(name: String, wall: Double, processor: Double) {
            self.name = name
            self.wall = wall
            self.processor = processor
        }
    }

    /// The phases marked so far, in the order each was first marked. A phase marked again is added to.
    public private(set) var phases: [Phase] = []
    private var wall: UInt64
    private var processor: UInt64

    /// The clocks start here: the first phase marked runs from this moment.
    public init() {
        wall = DispatchTime.now().uptimeNanoseconds
        processor = clock_gettime_nsec_np(CLOCK_PROCESS_CPUTIME_ID)
    }

    private static let slot = "liven.load-phases"

    /// The phases a load made on this thread now reports into, or nil.
    public static var current: LoadPhases? { Thread.current.threadDictionary[slot] as? LoadPhases }

    /// Runs `body` with `phases` installed for every load it makes on this thread.
    public static func during<T>(_ phases: LoadPhases, _ body: () throws -> T) rethrows -> T {
        let dictionary = Thread.current.threadDictionary
        let outer = dictionary[slot]
        dictionary[slot] = phases
        defer { dictionary[slot] = outer }
        return try body()
    }

    /// The phase `name` ends here: the time since the last mark, or since the clocks started, is its.
    public func mark(_ name: String) {
        let w = DispatchTime.now().uptimeNanoseconds, p = clock_gettime_nsec_np(CLOCK_PROCESS_CPUTIME_ID)
        let wallMS = Double(w - wall) / 1_000_000, processorMS = Double(p - processor) / 1_000_000
        wall = w
        processor = p
        if let k = phases.firstIndex(where: { $0.name == name }) {
            phases[k].wall += wallMS
            phases[k].processor += processorMS
        } else {
            phases.append(Phase(name: name, wall: wallMS, processor: processorMS))
        }
    }
}
