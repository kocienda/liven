// What the bar across the top of the Stage says and what kind of message it is, without a window: the six kinds,
// how each is drawn and how long it stays, and which of the window's messages the bar shows when several stand.

import Foundation

/// One message for the bar over the Stage. Its sender names its kind; the bar turns the kind into its tint, icon,
/// face, lifetime and close control, so no sender picks a color.
public struct BarMessage: Equatable {
    /// What a message is. Only a failure is red, so red keeps meaning that something broke.
    public enum Kind: CaseIterable, Equatable {
        /// Something broke: the scene does not read, or an edit was not saved.
        case failure
        /// Work under way, as the physics bake is.
        case progress
        /// A fact that is not a fault: a missing style, missing beats, "already the same".
        case note
        /// What was asked is not allowed here.
        case refusal
        /// How to work the mode you are in, as the pen's instructions are.
        case guide
        /// An action worked.
        case done
    }

    /// The color a message is tinted with, a role the bar turns into a pale tint in the light appearance and a deep
    /// one in the dark.
    public enum Tint: Equatable {
        case red, gray, amber, accent, green
    }

    /// How long a message stays on the bar.
    public enum Lifetime: Equatable {
        /// Until the file reads again.
        case untilItReads
        /// Until its work finishes.
        case untilFinished
        /// While its condition holds.
        case whileItHolds
        /// Until the next press on the Stage.
        case untilNextPress
        /// While its mode is on.
        case whileModeIsOn
        /// Fades after this many seconds, and goes sooner at the next press on the Stage or its close control.
        case fades(seconds: Double)
    }

    public var kind: Kind
    public var text: String
    /// A done that left something behind ("…without: …"): drawn in amber with a warning in place of the check.
    public var partial: Bool

    public init(_ kind: Kind, _ text: String, partial: Bool = false) {
        self.kind = kind
        self.text = text
        self.partial = kind == .done && partial
    }

    public static func failure(_ text: String) -> BarMessage { BarMessage(.failure, text) }
    public static func progress(_ text: String) -> BarMessage { BarMessage(.progress, text) }
    public static func note(_ text: String) -> BarMessage { BarMessage(.note, text) }
    public static func refusal(_ text: String) -> BarMessage { BarMessage(.refusal, text) }
    public static func guide(_ text: String) -> BarMessage { BarMessage(.guide, text) }
    public static func done(_ text: String, partial: Bool = false) -> BarMessage { BarMessage(.done, text, partial: partial) }

    /// The color the bar is tinted.
    public var tint: Tint {
        switch kind {
        case .failure: return .red
        case .progress, .note: return .gray
        case .refusal: return .amber
        case .guide: return .accent
        case .done: return partial ? .amber : .green
        }
    }

    /// The SF Symbol drawn at the message's start; nil for progress, which turns a spinner instead.
    public var symbol: String? {
        switch kind {
        case .failure: return "xmark.octagon.fill"
        case .progress: return nil
        case .note: return "info.circle.fill"
        case .refusal: return "hand.raised.fill"
        case .guide: return "pencil.tip"
        case .done: return partial ? "exclamationmark.triangle.fill" : "checkmark.circle.fill"
        }
    }

    /// Whether the text is set in a fixed-width face: a failure's alone, since it quotes the engine and the file.
    public var monospaced: Bool { kind == .failure }

    /// How long a done stays before it fades.
    public static let doneSeconds = 4.0

    /// How long the message stays.
    public var lifetime: Lifetime {
        switch kind {
        case .failure: return .untilItReads
        case .progress: return .untilFinished
        case .note: return .whileItHolds
        case .refusal: return .untilNextPress
        case .guide: return .whileModeIsOn
        case .done: return .fades(seconds: Self.doneSeconds)
        }
    }

    /// Whether the bar has an `x` that closes the message: a done's alone.
    public var closable: Bool { kind == .done }

    /// The one message the bar shows when several stand, the first of: the scene's failure, the bake's progress, the
    /// window's hint, the document's notice, then, for a cast member, the beats it names that nothing supplies, or,
    /// for a scene, the note that its style was found nowhere. Nil when none stands.
    public static func showing(failure: String?, progress: String?, hint: BarMessage?, notice: BarMessage?,
                               isCastMember: Bool, missingBeats: String?, styleNote: String?) -> BarMessage? {
        if let failure { return .failure(failure) }
        if let progress { return .progress(progress) }
        if let hint { return hint }
        if let notice { return notice }
        if isCastMember { return missingBeats.map(BarMessage.note) }
        return styleNote.map(BarMessage.note)
    }
}
