// What a transcript's rows say, apart from how they are drawn: the wave's poses, the end-state line, a tool call's
// header, a row's name, and the rule that keeps the list at its bottom.
import Foundation

/// Tug's thinking wave: three bars that pass a swell from left to right on a 960 ms loop. Underling keeps its own copy
/// of the stylesheet's keyframes, since it imports nothing of the host's; Liven's tests hold it equal to the engine's.
public enum UnderlingWave {
    public static let period: TimeInterval = 0.96
    /// A bar's width, as a share of the wave's height, and the gap between bars, as a share of a bar.
    public static let barWidth = 0.15
    public static let gap = 0.8
    public static let across = 3 * barWidth + 2 * barWidth * gap

    /// The stylesheet's keyframes, one track per bar: (share of the period, scaleY).
    public static let tracks: [[(Double, Double)]] = [
        [(0, 0.5), (0.05, 0.5077), (0.10, 0.5316), (0.15, 0.5723), (0.20, 0.6307), (0.25, 0.7067), (0.30, 0.7998), (0.35, 0.9088),
         (0.3877, 1), (0.40, 0.969), (0.45, 0.8371), (0.50, 0.7), (0.55, 0.5629), (0.5735, 0.5), (1, 0.5)],
        [(0, 1), (0.30, 1), (0.35, 0.8912), (0.40, 0.769), (0.45, 0.6371), (0.50, 0.5), (0.55, 0.6371), (0.60, 0.769), (0.65, 0.8912),
         (0.70, 1), (1, 1)],
        [(0, 0.5), (0.4265, 0.5), (0.45, 0.5629), (0.50, 0.7), (0.55, 0.8371), (0.60, 0.969), (0.6123, 1), (0.65, 0.9088),
         (0.70, 0.7998), (0.75, 0.7067), (0.80, 0.6307), (0.85, 0.5723), (0.90, 0.5316), (0.95, 0.5077), (1, 0.5)],
    ]

    /// What the wave is doing: running its loop, or standing in one of Tug's poses.
    public enum State: Equatable, Sendable {
        /// The loop runs.
        case running
        /// Short, long, short: the rest pose, which the loop starts from.
        case stopped
        /// All three bars tall.
        case completed
        /// The rest pose, tinted as a failure.
        case aborted
    }

    /// Bar `bar`'s height, as a share of the wave's, `elapsed` seconds into the loop, or in the state's pose.
    public static func scale(_ bar: Int, state: State, elapsed: TimeInterval = 0) -> Double {
        switch state {
        case .completed: return 1
        case .stopped, .aborted: return scale(bar, phase: 0)
        case .running:
            let phase = (max(0, elapsed) / period).truncatingRemainder(dividingBy: 1)
            return scale(bar, phase: phase)
        }
    }

    /// Bar `bar`'s height at `phase` of the loop, linear between the keyframes.
    public static func scale(_ bar: Int, phase: Double) -> Double {
        let track = tracks[min(max(bar, 0), tracks.count - 1)]
        for (a, b) in zip(track, track.dropFirst()) where phase <= b.0 {
            guard b.0 > a.0 else { return b.1 }
            return a.1 + (b.1 - a.1) * (phase - a.0) / (b.0 - a.0)
        }
        return track[track.count - 1].1
    }
}

/// The line a turn ends on: `OK • 42s • 12.3K tokens`, then Copy.
public struct UnderlingEndLine: Equatable, Sendable {
    public enum Badge: String, Equatable, Sendable {
        case ok = "OK"
        case interrupted = "Interrupted"
        case error = "Error"
    }

    public var badge: Badge
    public var duration: String
    public var tokens: String

    /// The line for a turn that has ended; nil while it runs.
    public init?(_ turn: Turn) {
        guard let outcome = turn.outcome else { return nil }
        switch outcome {
        case .finished: badge = .ok
        case .stopped: badge = .interrupted
        case .failed: badge = .error
        }
        duration = turn.end == nil ? UnderlingFormat.unknown : UnderlingFormat.duration(turn.duration())
        tokens = turn.tokens.map(UnderlingFormat.tokens) ?? UnderlingFormat.unknown
    }

    /// The line's words, without its Copy.
    public var text: String {
        "\(badge.rawValue) \(UnderlingEndLine.separator) \(duration) \(UnderlingEndLine.separator) \(tokens) tokens"
    }

    public static let separator = "\u{2022}"
}

/// The row a compaction leaves where it happened, in the end line's style: `Compacted · 474.6K → 41.0K`. A count the
/// connection did not say is shown as unknown.
public enum UnderlingCompactionLine {
    public static let word = "Compacted"
    public static let separator = "\u{00B7}"
    public static let arrow = "\u{2192}"

    public static func text(before: Int?, after: Int?) -> String {
        let count = { (n: Int?) in n.map(UnderlingFormat.tokens) ?? UnderlingFormat.unknown }
        return "\(word) \(separator) \(count(before)) \(arrow) \(count(after))"
    }
}

/// The words on a row's head and on the one-line rows of a reply.
public enum UnderlingRowText {
    /// The user's row's name.
    public static let you = "You"

    /// The reply's name: the model's, shortened, as the connection reports it; else the connection's own name.
    public static func name(_ turn: Turn, connection: String) -> String {
        turn.model.map(UnderlingFormat.modelName) ?? connection
    }

    /// A tool call's header: its name and what it acts on ("Edit scene.liven").
    public static func tool(_ call: ToolCall) -> String {
        UnderlingToolText.header(call)
    }

    /// What a row's Copy puts on the pasteboard: the user's prompt as typed, or the reply's words as markdown.
    public static func copy(_ turn: Turn, user: Bool) -> String {
        user ? UnderlingLinks.plain(turn.prompt) : turn.replyText
    }
}

/// Whether the transcript keeps its last line in view. It follows at rest; a scroll up by the user leaves it; a
/// scroll back to within `slack` of the bottom, or a prompt sent, takes it up again.
public struct UnderlingFollow: Equatable, Sendable {
    public var slack: Double
    public private(set) var following = true

    public init(slack: Double = 60) {
        self.slack = slack
    }

    /// A scroll the user made, from one distance above the bottom to another.
    public mutating func userScrolled(from old: Double, to new: Double) {
        if new <= slack, new <= old || new <= 0 {
            following = true
        } else if new > old {
            following = false
        }
    }

    /// A prompt was sent.
    public mutating func sent() {
        following = true
    }
}
