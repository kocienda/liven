// The sidebar down a document window's left, the full height: the assistant, which is the transcript, the status bar
// and the prompt entry, and the library, its second tab. Whether it shows, which tab, and how wide it was dragged are
// kept for every window and the next launch.
import Foundation

/// The sidebar's two tabs, in the order its segmented control shows them.
public enum SidebarTab: Int, CaseIterable {
    case assistant, library

    public var title: String {
        switch self {
        case .assistant: return "Assistant"
        case .library: return "Library"
        }
    }
}

/// How wide the sidebar stands: about 360 pt, and dragged by its edge within limits.
public enum SidebarWidth {
    public static let standard: CGFloat = 360
    public static let least: CGFloat = 260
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

    /// The tab the sidebar shows: the assistant until the library is chosen.
    var sidebarTab: SidebarTab {
        get { SidebarTab(rawValue: defaults.integer(forKey: "SidebarTab")) ?? .assistant }
        nonmutating set { defaults.set(newValue.rawValue, forKey: "SidebarTab") }
    }

    /// The sidebar's width as last dragged, within its limits.
    var sidebarWidth: CGFloat {
        get {
            let kept = defaults.double(forKey: "SidebarWidth")
            return kept > 0 ? SidebarWidth.clamp(CGFloat(kept)) : SidebarWidth.standard
        }
        nonmutating set { defaults.set(Double(SidebarWidth.clamp(newValue)), forKey: "SidebarWidth") }
    }
}
