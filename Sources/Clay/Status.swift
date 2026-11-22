// What the status bar under the transcript says: Tug's Z2 with three cells, STATE, TIME and CONTEXT.
import Foundation

/// The three cells' values, read from the transcript at a moment.
public struct ClayStatus: Equatable, Sendable {
    /// How full CONTEXT's cell is drawn: plain, then caution at three quarters of the window, then danger at nine
    /// tenths.
    public enum Level: Equatable, Sendable { case normal, caution, danger }

    public static let cautionShare = 0.75
    public static let dangerShare = 0.90

    public var state: ClayState
    /// The running turn's length, or the last one's; `0m 00s` before any.
    public var time: String
    /// `123.4K / 200K`; the used figure alone when the window is unknown; a dash before any is reported.
    public var context: String
    public var level: Level

    /// The cells for `transcript` at `now`. `window` gives a model's window when the connection did not report one.
    public init(_ transcript: Transcript, now: Date = Date(), window: (String) -> Int? = { _ in nil }) {
        let last = transcript.turns.last
        state = ClayState(last)
        time = ClayFormat.clock(last?.duration(at: now) ?? 0)
        // What fills the window is the last request's; a turn that has reported none yet keeps the turn before's.
        let reported = transcript.turns.last { $0.context != nil }
        let used = reported?.context
        let size = reported.flatMap { turn in turn.window ?? turn.model.flatMap(window) }
            ?? last.flatMap { turn in turn.window ?? turn.model.flatMap(window) }
        (context, level) = ClayStatus.context(used: used, window: size)
    }

    /// CONTEXT's words and level for a figure used of a window.
    public static func context(used: Int?, window: Int?) -> (String, Level) {
        guard let used else { return (ClayFormat.unknown, .normal) }
        guard let window, window > 0 else { return (ClayFormat.tokens(used), .normal) }
        let share = Double(used) / Double(window)
        let level: Level = share >= dangerShare ? .danger : share >= cautionShare ? .caution : .normal
        return ("\(ClayFormat.tokens(used)) / \(ClayFormat.tokenCap(window))", level)
    }
}
