// The size a document window opens at, new or read from disk: the sidebar, the canvas and the inspector stand 6 : 11 : 4
// across a window about 1500 pt wide, whatever the scene's aspect, so every window has the same layout. A panel
// that is hidden takes its share out of the window rather than giving it to the canvas.
import CoreGraphics

public enum WindowLayout {
    /// The shares of the width the sidebar, the canvas and the inspector stand in.
    public static let sidebarShare: CGFloat = 6
    public static let canvasShare: CGFloat = 11
    public static let inspectorShare: CGFloat = 4
    public static var shares: CGFloat { sidebarShare + canvasShare + inspectorShare }
    /// The widest a window opens, and how much of the screen's room it may take across and down.
    public static let widest: CGFloat = 1500
    public static let acrossScreen: CGFloat = 0.92
    public static let downScreen: CGFloat = 0.85

    /// What a window opens at: its content's size, and the sidebar's width in it.
    public struct Opening: Equatable, Sendable {
        public var content: CGSize
        public var sidebar: CGFloat
    }

    /// The opening for a screen whose room is `screen`, with the panels shown or hidden as the settings have them.
    /// The inspector is as wide as its panes, `inspector`, and stands near its share; the sidebar takes its share
    /// within its limits; the canvas takes its share, and never less than `least`.
    public static func opening(screen: CGSize, sidebarShown: Bool, inspectorShown: Bool, inspector: CGFloat,
                               least: CGSize) -> Opening {
        let across = min(widest, (screen.width * acrossScreen).rounded())
        let sidebar = SidebarWidth.clamp(across * sidebarShare / shares)
        let canvas = max(least.width, (across * canvasShare / shares).rounded())
        let width = canvas + (sidebarShown ? sidebar : 0) + (inspectorShown ? inspector : 0)
        let height = max(least.height, (screen.height * downScreen).rounded())
        return Opening(content: CGSize(width: width, height: height), sidebar: sidebar)
    }
}
