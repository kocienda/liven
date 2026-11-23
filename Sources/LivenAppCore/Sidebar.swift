// The sidebar down a document window's left, the full height: the assistant, which is the transcript, the status bar
// and the prompt entry, and the Cast, its second tab. Whether it shows and which tab are kept for every window and
// the next launch, and so are the assistant's text sizes and the face the prompt is typed in, which Settings ▸
// Assistant sets. How wide it was dragged is kept by its own window alone.
import Underling
import Foundation

/// The sidebar's two tabs, in the order its segmented control shows them.
public enum SidebarTab: Int, CaseIterable {
    case assistant, cast

    public var title: String {
        switch self {
        case .assistant: return "Assistant"
        case .cast: return "Cast"
        }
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

    /// The tab the sidebar shows: the assistant until the Cast is chosen.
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

/// The assistant's text as Settings keeps it: the transcript's size, the prompt entry's size and its face.
public struct AssistantText: Equatable, Sendable {
    /// The sizes offered, in points, and the two the app starts on.
    public static let sizes = 10...20
    public static let standardTranscript = 12
    public static let standardPrompt = 12

    public var transcriptSize: Int
    public var promptSize: Int
    public var promptFace: PromptFace

    public init(transcriptSize: Int = AssistantText.standardTranscript, promptSize: Int = AssistantText.standardPrompt,
                promptFace: PromptFace = .monospaced) {
        self.transcriptSize = Self.clamp(transcriptSize)
        self.promptSize = Self.clamp(promptSize)
        self.promptFace = promptFace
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
    /// The assistant's text sizes and the prompt's face: the standard ones until Settings ▸ Assistant says otherwise.
    var assistantText: AssistantText {
        get {
            let transcript = defaults.integer(forKey: "TranscriptTextSize")
            let prompt = defaults.integer(forKey: "PromptTextSize")
            return AssistantText(transcriptSize: transcript > 0 ? transcript : AssistantText.standardTranscript,
                                 promptSize: prompt > 0 ? prompt : AssistantText.standardPrompt,
                                 promptFace: defaults.string(forKey: "PromptFace").flatMap(PromptFace.init(rawValue:)) ?? .monospaced)
        }
        nonmutating set {
            defaults.set(newValue.transcriptSize, forKey: "TranscriptTextSize")
            defaults.set(newValue.promptSize, forKey: "PromptTextSize")
            defaults.set(newValue.promptFace.rawValue, forKey: "PromptFace")
        }
    }
}
