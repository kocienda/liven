// The sidebar down a document window's left, the full height: the assistant, which is the transcript, the status bar
// and the prompt entry, the Cast, its second tab, and the Breakdown, its third, a scene's shots in order. Whether it
// shows is kept for every window and the next launch, and so are the assistant's text sizes and the face the prompt
// is typed in, which Settings ▸ Message sets. Its tab, titled Message for the assistant, and how wide it was dragged
// are its own window's alone, the tab chosen last kept for the next new window.
import Underling
import Foundation

/// The sidebar's tabs, in the order its segmented control shows them. The Breakdown is last, so the tab a user's
/// settings kept as a number is the tab it was.
public enum SidebarTab: Int, CaseIterable {
    case assistant, cast, breakdown

    public var title: String {
        switch self {
        case .assistant: return "Message"
        case .cast: return "Cast"
        case .breakdown: return "Breakdown"
        }
    }

    /// The key View's item for it takes, with Option and Command.
    public var key: String {
        switch self {
        case .assistant: return "k"
        case .cast: return "l"
        case .breakdown: return "b"
        }
    }

    /// The tabs a window shows: a cast member's has no Breakdown, since a cast member has no shots.
    public static func shown(castMember: Bool) -> [SidebarTab] {
        castMember ? [.assistant, .cast] : allCases
    }

    /// The tab a window shows for the one the settings keep: the assistant where the window does not show that one.
    public func shown(castMember: Bool) -> SidebarTab {
        SidebarTab.shown(castMember: castMember).contains(self) ? self : .assistant
    }
}

/// How wide the sidebar stands: its share of the window it opens in (`WindowLayout`), and dragged by its edge within
/// limits. The least is never under what the status bar needs to show all three of its cells, beside the sidebar's
/// own line down its trailing edge, which the status bar stops short of.
public enum SidebarWidth {
    /// The line down the sidebar's trailing edge.
    public static let line: CGFloat = 1
    public static let least: CGFloat = max(260, UnderlingStatusBarView.leastWidth() + line)
    public static let standard: CGFloat = max(360, least)
    public static let most: CGFloat = 640

    /// A dragged width, held within the limits and to whole points.
    public static func clamp(_ width: CGFloat) -> CGFloat {
        min(max(width, least), most).rounded()
    }
}

public extension Settings {
    /// Whether windows show the sidebar: shown until View ▸ Hide Sidebar says otherwise, for every window.
    var sidebarShown: Bool {
        get { !defaults.bool(forKey: "SidebarHidden") }
        nonmutating set { defaults.set(!newValue, forKey: "SidebarHidden") }
    }

    /// The tab a new window's sidebar shows, the one chosen last in any window: the assistant until another is.
    var sidebarTab: SidebarTab {
        get { SidebarTab(rawValue: defaults.integer(forKey: "SidebarTab")) ?? .assistant }
        nonmutating set { defaults.set(newValue.rawValue, forKey: "SidebarTab") }
    }
}

/// The face the prompt entry is typed in.
public enum PromptFace: String, CaseIterable, Sendable {
    case monospaced, proportional

    public var title: String {
        switch self {
        case .monospaced: return "Monospaced"
        case .proportional: return "Proportional"
        }
    }
}

/// The assistant's text as Settings keeps it: the transcript's size, the prompt entry's size and its face, and whether
/// the prompt shows line numbers, which it does not until asked.
public struct AssistantText: Equatable, Sendable {
    /// The sizes offered, in points, and the two the app starts on.
    public static let sizes = 10...20
    public static let standardTranscript = 13
    public static let standardPrompt = 13

    public var transcriptSize: Int
    public var promptSize: Int
    public var promptFace: PromptFace
    public var promptLineNumbers: Bool

    public init(transcriptSize: Int = AssistantText.standardTranscript, promptSize: Int = AssistantText.standardPrompt,
                promptFace: PromptFace = .monospaced, promptLineNumbers: Bool = false) {
        self.transcriptSize = Self.clamp(transcriptSize)
        self.promptSize = Self.clamp(promptSize)
        self.promptFace = promptFace
        self.promptLineNumbers = promptLineNumbers
    }

    /// A size held within the ones offered.
    public static func clamp(_ size: Int) -> Int {
        min(max(size, sizes.lowerBound), sizes.upperBound)
    }

    /// Underling's tokens at these sizes: the transcript's body, with what is measured from it, and the entry's size and
    /// face.
    public var tokens: UnderlingTokens {
        var tokens = UnderlingTokens.standard.withBody(CGFloat(transcriptSize))
        tokens.entrySize = CGFloat(promptSize)
        tokens.entryMono = promptFace == .monospaced
        return tokens
    }
}

public extension Settings {
    /// The assistant's text sizes, the prompt's face and its line numbers: the standard ones, and no numbers, until
    /// Settings ▸ Assistant says otherwise.
    var assistantText: AssistantText {
        get {
            let transcript = defaults.integer(forKey: "TranscriptTextSize")
            let prompt = defaults.integer(forKey: "PromptTextSize")
            return AssistantText(transcriptSize: transcript > 0 ? transcript : AssistantText.standardTranscript,
                                 promptSize: prompt > 0 ? prompt : AssistantText.standardPrompt,
                                 promptFace: defaults.string(forKey: "PromptFace").flatMap(PromptFace.init(rawValue:)) ?? .monospaced,
                                 promptLineNumbers: defaults.bool(forKey: "PromptLineNumbers"))
        }
        nonmutating set {
            defaults.set(newValue.transcriptSize, forKey: "TranscriptTextSize")
            defaults.set(newValue.promptSize, forKey: "PromptTextSize")
            defaults.set(newValue.promptFace.rawValue, forKey: "PromptFace")
            defaults.set(newValue.promptLineNumbers, forKey: "PromptLineNumbers")
        }
    }
}
