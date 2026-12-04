// The words and figures Underling writes: durations, token counts, stamps, the state word and a model's name.
//
// Each is Tug's format, carried across by what it shows: whole seconds, never tenths or milliseconds (`0s`, `4s`,
// `42s`, `3m 07s`), for a turn's or a call's length, `950`, `12.3K`, `1.25M` for its tokens, `200K` for a window,
// `3m 07s` in the status bar's TIME cell, and a stamp that names its day the way a person would say it.
import Foundation

public enum UnderlingFormat {
    /// A turn's or a call's length, in whole seconds: `0s`, `4s`, `42s`, `3m 07s`, `1h 04m`.
    public static func duration(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "0s" }
        let total = Int(seconds.rounded(.down))
        if total < 60 { return "\(total)s" }
        if total < 3600 { return "\(total / 60)m \(pad(total % 60))s" }
        return "\(total / 3600)h \(pad((total % 3600) / 60))m"
    }

    /// A length for a clock that ticks once a second: the same as `duration`.
    public static func seconds(_ seconds: TimeInterval) -> String {
        duration(seconds)
    }

    /// The status bar's TIME: `0m 07s`, `3m 07s`, and `1h 02m 07s` past an hour.
    public static func clock(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "0m 00s" }
        let total = Int(seconds.rounded(.down))
        let minutes = (total % 3600) / 60
        if total < 3600 { return "\(minutes)m \(pad(total % 60))s" }
        return "\(total / 3600)h \(pad(minutes))m \(pad(total % 60))s"
    }

    /// A count of tokens, a measurement: `950`, `12.3K`, `1.25M`, `2.10G`; a negative one with a minus sign.
    public static func tokens(_ count: Int) -> String {
        if count < 0 { return "\u{2212}" + tokens(-count) }
        let n = Double(count)
        if count < 1_000 { return String(count) }
        if count < 1_000_000 { return String(format: "%.1fK", n / 1_000) }
        if count < 1_000_000_000 { return String(format: "%.2fM", n / 1_000_000) }
        return String(format: "%.2fG", n / 1_000_000_000)
    }

    /// A window's size, a round number: `200K`, `1M`, `1.5M`, with no trailing `.0`.
    public static func tokenCap(_ count: Int) -> String {
        guard count >= 0 else { return "0" }
        func trim(_ value: Double) -> String {
            let text = String(format: "%.1f", value)
            return text.hasSuffix(".0") ? String(text.dropLast(2)) : text
        }
        let n = Double(count)
        if count < 1_000 { return String(count) }
        if count < 1_000_000 { return trim(n / 1_000) + "K" }
        if count < 1_000_000_000 { return trim(n / 1_000_000) + "M" }
        return trim(n / 1_000_000_000) + "G"
    }

    /// A figure that may be unknown, as a dash when it is.
    public static let unknown = "\u{2013}"

    /// One formatter for each template, calendar and locale, made once: a formatter is slow to make, and every
    /// row's stamp is set each time the transcript is shown.
    private static let stampFormatters = NSCache<NSString, DateFormatter>()

    private static func stampFormatter(_ template: String, calendar: Calendar, locale: Locale) -> DateFormatter {
        let key = "\(template)|\(calendar.identifier)|\(calendar.timeZone.identifier)|\(locale.identifier)" as NSString
        if let found = stampFormatters.object(forKey: key) { return found }
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = locale
        formatter.setLocalizedDateFormatFromTemplate(template)
        stampFormatters.setObject(formatter, forKey: key)
        return formatter
    }

    /// A row's time, read at `now`: the clock alone today; `Yesterday, 7:16 PM`; a weekday within the week;
    /// `Aug 4, 7:16 PM` earlier in the year; `Aug 4, 2025, 7:16 PM` in another. A time in the future gets its date.
    public static func stamp(_ date: Date, now: Date = Date(), calendar: Calendar = .current,
                             locale: Locale = .current) -> String {
        func format(_ template: String) -> String {
            stampFormatter(template, calendar: calendar, locale: locale).string(from: date)
        }
        let clock = format("jmm")
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date),
                                           to: calendar.startOfDay(for: now)).day ?? 0
        switch days {
        case 0: return clock
        case 1: return "Yesterday, \(clock)"
        case 2..<7: return "\(format("EEEE")), \(clock)"
        default:
            let sameYear = calendar.component(.year, from: date) == calendar.component(.year, from: now)
            return "\(format(sameYear ? "MMMd" : "yMMMd")), \(clock)"
        }
    }

    /// A model's name as a row shows it, from the id a connection reports: `claude-opus-5-5` is `Opus 5.5`,
    /// `claude-haiku-4-5-20251001` is `Haiku 4.5`, `claude-opus-4-8[1m]` is `Opus 4.8 · 1M`, `claude-opus` is
    /// `Opus`. An id of another shape is shown as it is.
    public static func modelName(_ model: String) -> String {
        let extendedSuffix = "[1m]"
        let extended = model.hasSuffix(extendedSuffix)
        let base = extended ? String(model.dropLast(extendedSuffix.count)) : model
        let prefix = "claude-"
        guard base.hasPrefix(prefix) else { return model }
        let parts = base.dropFirst(prefix.count).split(separator: "-").map(String.init)
        guard let family = parts.first, let first = family.first, first.isASCII, first.isLetter else { return model }
        var version: [String] = []
        for part in parts.dropFirst() {
            guard (1...2).contains(part.count), part.allSatisfy({ $0.isASCII && $0.isNumber }) else { break }
            version.append(part)
        }
        let name = family.prefix(1).uppercased() + family.dropFirst()
        let core = version.isEmpty ? name : "\(name) \(version.joined(separator: "."))"
        return extended ? "\(core) \u{00B7} 1M" : core
    }

    private static func pad(_ value: Int) -> String {
        value < 10 ? "0\(value)" : String(value)
    }
}

/// What the conversation is doing, as the status bar's STATE cell says it.
public enum UnderlingState: String, Codable, CaseIterable, Sendable {
    /// Nothing running and nothing yet done.
    case idle
    /// The prompt is on its way.
    case sending
    /// Sent, and nothing back yet.
    case waiting
    /// Words are arriving.
    case streaming
    /// A tool is running.
    case working
    /// The last turn finished.
    case done
    /// The last turn failed.
    case error
    /// The user stopped the last turn.
    case stopped

    /// The one word the cell shows.
    public var word: String {
        switch self {
        case .idle: return "Idle"
        case .sending: return "Sending"
        case .waiting: return "Waiting"
        case .streaming: return "Streaming"
        case .working: return "Working"
        case .done: return "Done"
        case .error: return "Error"
        case .stopped: return "Stopped"
        }
    }

    /// Whether a turn is under way.
    public var isActive: Bool {
        switch self {
        case .sending, .waiting, .streaming, .working: return true
        case .idle, .done, .error, .stopped: return false
        }
    }

    /// The state a turn's record shows: what its last block is doing while it runs, how it ended after. It waits only
    /// while nothing has come back yet, or while a tool call waits on the user's answer; thinking and the time between
    /// one tool call and the next are work.
    public init(_ turn: Turn?) {
        guard let turn else { self = .idle; return }
        switch turn.outcome {
        case .finished: self = .done
        case .failed: self = .error
        case .stopped: self = .stopped
        case nil where turn.isAsking: self = .waiting
        case nil:
            switch turn.blocks.last?.kind {
            case nil: self = .waiting
            case .thinking: self = .working
            case .text: self = .streaming
            case .tool, .compaction: self = .working
            }
        }
    }
}
