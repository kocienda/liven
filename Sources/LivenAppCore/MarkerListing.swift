import Foundation
import LivenKit

/// The Property Inspector's Markers section, with no window: one row a marker the Score draws under its time, in time
/// order, with its name, its time in the ruler's units and the words it quotes where it is cued. Only the markers: a
/// still keeps the Stills section, a go the States section, and a breakdown's shot markers the Breakdown tab.
public enum MarkerListing {
    /// One marker's row.
    public struct Row: Equatable, Sendable {
        public let name: String
        /// Its time, in seconds of the scene.
        public let time: Double
        /// The words its `cue` quotes, or nil where it is written as a time.
        public let quote: String?

        public init(name: String, time: Double, quote: String?) {
            self.name = name
            self.time = time
            self.quote = quote
        }
    }

    /// The rows of the markers the Score draws, earliest first, two at one time in the order given; each quote read
    /// from the file's `[beats]`.
    public static func rows(beats: [SceneSchedule.Beat], file: SceneFile?) -> [Row] {
        let ordered = beats.enumerated().sorted { a, b in
            a.element.time != b.element.time ? a.element.time < b.element.time : a.offset < b.offset
        }
        return ordered.map { entry in
            let beat = entry.element
            return Row(name: beat.name, time: beat.time, quote: file.flatMap { quote(of: beat.name, in: $0) })
        }
    }

    /// The words a marker's `cue` quotes in the file, or nil where it has none.
    public static func quote(of name: String, in file: SceneFile) -> String? {
        guard let table = file.value(at: TimelineBeats.address(name)) as? [String: Any],
              let cue = table["cue"] as? String, !cue.isEmpty else { return nil }
        return cue
    }

    /// A marker's time as the ruler counts: `1.23 s` in seconds, `frame 37` in frames, `00:00:01:07` in timecode.
    public static func time(_ t: Double, units: RulerUnits, fps: Double) -> String {
        switch units {
        case .seconds: return String(format: "%.2f s", t)
        case .frames: return "frame \(RulerUnits.frame(t, fps: fps))"
        case .timecode: return RulerUnits.timecode(frame: RulerUnits.frame(t, fps: fps), fps: fps)
        }
    }

    /// What the section's header says while it is closed: how many markers the scene has.
    public static func detail(count: Int) -> String {
        switch count {
        case 0: return "None"
        case 1: return "1 marker"
        default: return "\(count) markers"
        }
    }
}
