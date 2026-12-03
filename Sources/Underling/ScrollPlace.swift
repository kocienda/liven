import AppKit

/// A scroll view's place kept across a relayout: something noted at a distance below the visible top is stood at that
/// distance again once the content is laid out anew, as far as the content's height allows.
public enum UnderlingScrollPlace {
    /// Where the visible area's top goes so a thing now at `anchor` stands `offset` below it again, held inside
    /// content `height` tall seen through an area `visible` tall.
    public static func top(anchor: CGFloat, offset: CGFloat, height: CGFloat, visible: CGFloat) -> CGFloat {
        max(0, min(anchor - offset, height - visible))
    }

    /// Scrolls `scroll` so a thing now at `anchor` in its document view stands `offset` below the visible top.
    public static func restore(_ scroll: NSScrollView, anchor: CGFloat, offset: CGFloat) {
        let clip = scroll.contentView
        let visible = clip.bounds
        let height = scroll.documentView?.frame.height ?? 0
        let y = top(anchor: anchor, offset: offset, height: height, visible: visible.height)
        guard abs(y - visible.minY) > 0.5 else { return }
        clip.scroll(to: NSPoint(x: visible.minX, y: y))
        scroll.reflectScrolledClipView(clip)
    }
}
