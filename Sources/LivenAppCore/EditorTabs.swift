// How Tab indents in both of the app's text editors, the Script and the prompt: spaces to the next stop or a tab
// character, and how wide a stop is. Tug's editor settings and its defaults: soft tabs, four to a stop, held to 1…16.
import Underling

public struct EditorTabs: Equatable, Sendable {
    /// The widths offered, and the one the app starts on.
    public static let widths = 1...16
    public static let standardWidth = 4

    /// Tab inserts spaces (true) or a tab character.
    public var soft: Bool
    public var width: Int

    public init(soft: Bool = true, width: Int = EditorTabs.standardWidth) {
        self.soft = soft
        self.width = min(max(width, Self.widths.lowerBound), Self.widths.upperBound)
    }

    /// The tabs Underling's editors indent by.
    public var underling: UnderlingLineEditing.Tabs { UnderlingLineEditing.Tabs(soft: soft, width: width) }
}

public extension Settings {
    static let softTabsKey = "EditorSoftTabs"
    static let tabWidthKey = "EditorTabWidth"

    /// How Tab indents in the Script and the prompt: Tug's soft tabs four wide until Settings ▸ Editing says otherwise.
    var editorTabs: EditorTabs {
        get {
            let soft = defaults.object(forKey: Self.softTabsKey) as? Bool ?? true
            let width = defaults.integer(forKey: Self.tabWidthKey)
            return EditorTabs(soft: soft, width: width > 0 ? width : EditorTabs.standardWidth)
        }
        nonmutating set {
            defaults.set(newValue.soft, forKey: Self.softTabsKey)
            defaults.set(newValue.width, forKey: Self.tabWidthKey)
        }
    }
}
