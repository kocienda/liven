// Files dragged over a view the host wants to take them in the view's place. A view inside a window that would
// otherwise refuse a file, or type its path, hands the drag to its host through one of these, so the window decides
// what every file does wherever it lands.
import AppKit

/// What a view does with files dragged over it, in its host's place.
public struct UnderlingFileDrop {
    /// The operation the drag is shown as, while it is over the view.
    public var over: (NSDraggingInfo) -> NSDragOperation
    /// The drop: whether it was taken.
    public var drop: (NSDraggingInfo) -> Bool
    /// The drag left the view or ended.
    public var exited: () -> Void

    public init(over: @escaping (NSDraggingInfo) -> NSDragOperation, drop: @escaping (NSDraggingInfo) -> Bool,
                exited: @escaping () -> Void = {}) {
        self.over = over
        self.drop = drop
        self.exited = exited
    }

    /// Whether a drag carries files.
    public static func carriesFiles(_ sender: NSDraggingInfo) -> Bool {
        sender.draggingPasteboard.canReadObject(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true])
    }
}
