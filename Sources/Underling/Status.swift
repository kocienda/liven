// What the status bar under the transcript says: Tug's Z2 with three cells, STATE, TIME and CONTEXT.
import Foundation

/// The three cells' values, read from the transcript at a moment.
public struct UnderlingStatus: Equatable, Sendable {
    /// How full CONTEXT's cell is drawn: plain, then caution at three quarters of the window, then danger at nine
    /// tenths.
    public enum Level: Equatable, Sendable { case normal, caution, danger }

    public static let cautionShare = 0.75
    public static let dangerShare = 0.90

    public var state: UnderlingState
    /// The running turn's length, or the last one's; `0m 00s` before any.
    public var time: String
    /// `123.4K / 200K`; the used figure alone when the window is unknown; a dash before any is reported.
    public var context: String
    public var level: Level

    /// The cells for `transcript` at `now`. `window` gives a model's window when the connection did not report one.
    public init(_ transcript: Transcript, now: Date = Date(), window: (String) -> Int? = { _ in nil }) {
        let last = transcript.turns.last
        state = UnderlingState(last)
        time = UnderlingFormat.clock(last?.duration(at: now) ?? 0)
        // What fills the window is the last request's; a turn that has reported none yet keeps the turn before's.
        let reported = transcript.turns.last { $0.context != nil }
        let used = reported?.context
        let size = reported.flatMap { turn in turn.window ?? turn.model.flatMap(window) }
            ?? last.flatMap { turn in turn.window ?? turn.model.flatMap(window) }
        (context, level) = UnderlingStatus.context(used: used, window: size)
    }

    /// CONTEXT's words and level for a figure used of a window.
    public static func context(used: Int?, window: Int?) -> (String, Level) {
        guard let used else { return (UnderlingFormat.unknown, .normal) }
        guard let window, window > 0 else { return (UnderlingFormat.tokens(used), .normal) }
        let share = Double(used) / Double(window)
        let level: Level = share >= dangerShare ? .danger : share >= cautionShare ? .caution : .normal
        return ("\(UnderlingFormat.tokens(used)) / \(UnderlingFormat.tokenCap(window))", level)
    }

    /// CONTEXT's words in two parts: the figure used, and the window after the slash, which the bar draws muted.
    public static func contextParts(_ context: String) -> (used: String, window: String?) {
        guard let slash = context.range(of: " / ") else { return (context, nil) }
        return (String(context[..<slash.lowerBound]), String(context[slash.lowerBound...]))
    }
}

/// The status bar's cells and how wide each stands. A cell's width is a count of zeros, Tug's `ch`, fixed whatever it
/// shows, so a clock ticking or a state word changing never moves the cell beside it.
public enum UnderlingStatusCell: String, CaseIterable, Sendable {
    case state = "STATE"
    case time = "TIME"
    case context = "CONTEXT"

    public typealias Widths = (state: CGFloat, time: CGFloat, context: CGFloat)

    /// The cell's width for `widths` counted in zeros `zero` wide.
    public func width(_ widths: Widths, zero: CGFloat) -> CGFloat {
        let count: CGFloat
        switch self {
        case .state: count = widths.state
        case .time: count = widths.time
        case .context: count = widths.context
        }
        return (count * zero).rounded(.up)
    }

    /// The cells a bar `available` wide shows: all three when they fit with their gaps, else TIME goes first, as it
    /// does in Tug.
    public static func shown(in available: CGFloat, widths: Widths, zero: CGFloat, gap: CGFloat) -> [UnderlingStatusCell] {
        all(widths, zero: zero, gap: gap) <= available ? allCases : [.state, .context]
    }

    /// The width of all three cells with their gaps.
    public static func all(_ widths: Widths, zero: CGFloat, gap: CGFloat) -> CGFloat {
        allCases.reduce(0) { $0 + $1.width(widths, zero: zero) } + gap * CGFloat(allCases.count - 1)
    }
}
