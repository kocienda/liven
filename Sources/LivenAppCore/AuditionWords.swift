// What a movie's window says and offers around the Audition, its fourth editor, with no window: the editors the
// Editor Header's switch offers and in what order, the Audition last, after the Storyboard where there is one, offered
// for every movie and never in a cast member's window; what the Cast's menus call bringing members on; and the two
// questions Keep or Discard is asked by, before a changed member is taken off and before a window with changed
// members closes.

import Foundation

/// One of the editors a movie's window shows in its middle, which the Editor Header switches between.
public enum WindowEditor: Int, CaseIterable, Sendable {
    case stage, script, storyboard, audition

    public var title: String {
        switch self {
        case .stage: return "Stage"
        case .script: return "Script"
        case .storyboard: return "Storyboard"
        case .audition: return "Audition"
        }
    }

    /// The editors the switch offers, in its order: none for a cast member's window, which has no header; else the
    /// Stage, the Script, the Storyboard for a movie with shots, and the Audition for every movie.
    public static func offered(isCastMember: Bool, shots: Bool) -> [WindowEditor] {
        guard !isCastMember else { return [] }
        return [.stage, .script] + (shots ? [.storyboard] : []) + [.audition]
    }
}

public enum AuditionWords {
    /// Whether a window has the Audition: every movie's, never a cast member's.
    public static func offered(isCastMember: Bool) -> Bool { !isCastMember }

    /// What a member's menu in the Cast calls putting it on audition, or the several selected with it.
    public static func comeOn(count: Int) -> String { count > 1 ? "Audition \(count) Members" : "Audition" }

    /// What a category's head calls putting its members on audition.
    public static func comeOn(category: String) -> String { "Audition All \(category)" }

    /// What the pane says with no member on audition.
    public static let empty = "No cast member is on audition. Drag a member here from the Cast, or choose Audition from a member's menu, from a selection of several, or from a category's head."

    /// A question asked before something leaves a changed member behind: its words and its buttons, the first the
    /// default and the last Cancel.
    public struct Ask: Equatable, Sendable {
        public let message: String
        public let info: String
        public let buttons: [String]
    }

    public static let keep = "Keep", discard = "Discard", keepAll = "Keep All", discardAll = "Discard All", cancel = "Cancel"

    /// What a row's button and its menu call taking the member off, and the button's tip.
    public static let takeOff = "Take Off Audition"
    public static func takeOffTip(_ name: String) -> String { "Take \(name) off the Audition (Delete)" }

    /// What the pane says while cast members are dragged over it.
    public static let dropToAudition = "Drop to audition"

    /// The refusal of cast member files dropped on the Audition that no part of the movie's cast holds.
    public static func strays(_ files: [URL]) -> String {
        let names = files.map { "`\($0.lastPathComponent)`" }.joined(separator: ", ")
        return "\(names) \(files.count == 1 ? "is" : "are") in no part of the cast, so the Audition cannot edit \(files.count == 1 ? "it" : "them") where the movie finds \(files.count == 1 ? "it" : "them"): add \(files.count == 1 ? "it" : "them") to the Internal or External Cast first."
    }

    /// Before taking a changed member off the roster.
    public static func takingOff(_ member: Audition.Member) -> Ask {
        Ask(message: "Keep the changes to \u{201C}\(member.name)\u{201D}?",
            info: "It is being taken off the Audition. Keep leaves its file as it is now; Discard puts back what it held when it came on\(member.reach == nil ? "" : ", in every movie that uses it").",
            buttons: [keep, discard, cancel])
    }

    /// Before closing a window whose roster has changed members.
    public static func closing(_ changed: [Audition.Member]) -> Ask {
        let names = changed.map { "\u{201C}\($0.name)\u{201D}" }
        let them = names.count == 1 ? names[0] : names.dropLast().joined(separator: ", ") + " and " + names[names.count - 1]
        return Ask(message: changed.count == 1 ? "Keep the changes to \(them)?" : "Keep the changes to \(changed.count) members on audition?",
                   info: "\(them) \(changed.count == 1 ? "has" : "have") changed since coming on. Keep All leaves the files as they are now; Discard All puts back what each held when it came on.",
                   buttons: [keepAll, discardAll, cancel])
    }

    /// The caption a row's half carries: Before, Now, or both where nothing has changed.
    public static func half(before: Bool, changed: Bool) -> String {
        guard changed else { return "Before and Now" }
        return before ? "Before" : "Now"
    }

    /// What a half says in its pictures' place where there is nothing to draw.
    public static func nothing(before: Bool) -> String {
        before ? "New on audition: nothing before." : "No file: Discard to put it back."
    }

    /// The disclosure the ladder is folded under, and its tip.
    public static let sizes = "Sizes"
    public static let sizesTip = "Show the member at 240, 96, 48 and 24 px, as a use that size draws it"
}
