// The size a document window opens at, new or read from disk: the size the user last left a window at, kept within
// the screen; or, before there is one, the sidebar, the canvas and the inspector standing 6 : 11 : 4 across a window
// at most 1300 pt wide and about half the screen tall, whatever the scene's aspect. A panel that is hidden takes its
// share out of the window rather than giving it to the canvas.
import CoreGraphics
import Foundation

public enum WindowLayout {
    /// The shares of the width the sidebar, the canvas and the inspector stand in.
    public static let sidebarShare: CGFloat = 6
    public static let canvasShare: CGFloat = 11
    public static let inspectorShare: CGFloat = 4
    public static var shares: CGFloat { sidebarShare + canvasShare + inspectorShare }
    /// The widest a window opens, and how much of the screen's room it may take across and down.
    public static let widest: CGFloat = 1300
    public static let acrossScreen: CGFloat = 0.92
    public static let downScreen: CGFloat = 0.55

    /// What a window opens at: its content's size, and the sidebar's width in it.
    public struct Opening: Equatable, Sendable {
        public var content: CGSize
        public var sidebar: CGFloat
    }

    /// The opening for a screen whose room is `screen`, with the panels shown or hidden as the settings have them.
    /// The inspector is as wide as its panes, `inspector`, and stands near its share; the sidebar takes its share
    /// within its limits; the canvas takes its share, and never less than `least`. A `kept` size, the one a window was
    /// last left at, is the content's instead, within the screen and never under `least`.
    public static func opening(screen: CGSize, sidebarShown: Bool, inspectorShown: Bool, inspector: CGFloat,
                               least: CGSize, kept: CGSize? = nil) -> Opening {
        let across = min(widest, (screen.width * acrossScreen).rounded())
        let sidebar = SidebarWidth.clamp(across * sidebarShare / shares)
        if let kept, kept.width > 0, kept.height > 0 {
            let width = min(max(kept.width, least.width), screen.width).rounded()
            let height = min(max(kept.height, least.height), screen.height).rounded()
            return Opening(content: CGSize(width: width, height: height), sidebar: sidebar)
        }
        let canvas = max(least.width, (across * canvasShare / shares).rounded())
        let width = canvas + (sidebarShown ? sidebar : 0) + (inspectorShown ? inspector : 0)
        let height = max(least.height, (screen.height * downScreen).rounded())
        return Opening(content: CGSize(width: width, height: height), sidebar: sidebar)
    }
}

public extension Settings {
    /// The content size the user last left a document window at; nil before any.
    var windowSize: CGSize? {
        get {
            guard let text = defaults.string(forKey: "WindowContentSize") else { return nil }
            let parts = text.split(separator: "x").compactMap { Double($0) }
            guard parts.count == 2, parts[0] > 0, parts[1] > 0 else { return nil }
            return CGSize(width: parts[0], height: parts[1])
        }
        nonmutating set {
            guard let size = newValue else { defaults.removeObject(forKey: "WindowContentSize"); return }
            defaults.set("\(Int(size.width.rounded()))x\(Int(size.height.rounded()))", forKey: "WindowContentSize")
        }
    }
}
