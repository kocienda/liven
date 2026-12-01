// Where an accordion's sections stand and how far its scroll moves: arithmetic over heights with no view, so the
// tests read it and `UnderlingAccordionView` only applies it.
import CoreGraphics

/// An accordion's sections stacked top to bottom, in a flipped space whose top is 0.
public struct UnderlingAccordionLayout: Equatable, Sendable {
    /// One section: its header and, when open, its body under it.
    public struct Section: Equatable, Sendable {
        public var id: String
        /// The header's top.
        public var top: CGFloat
        public var header: CGFloat
        /// The body's height as shown: 0 for a closed section.
        public var body: CGFloat

        public var headerBottom: CGFloat { top + header }
        public var bottom: CGFloat { top + header + body }
    }

    public var sections: [Section]
    /// The height of them all.
    public var height: CGFloat

    /// Stacks `entries` in order: each its header's height and, when open, its body's.
    public init(_ entries: [(id: String, header: CGFloat, body: CGFloat, open: Bool)]) {
        var top: CGFloat = 0
        sections = entries.map { entry in
            let section = Section(id: entry.id, top: top, header: entry.header, body: entry.open ? max(entry.body, 0) : 0)
            top = section.bottom
            return section
        }
        height = top
    }

    public func section(_ id: String) -> Section? { sections.first { $0.id == id } }

    /// Where a header that floats is drawn when the view's top is at `visibleTop`: at its own place while that is in
    /// view, pinned to the view's top while its section runs past it, and pushed up by the end of its section, so
    /// the next header takes its place.
    public static func floatingTop(_ section: Section, visibleTop: CGFloat) -> CGFloat {
        guard section.body > 0 else { return section.top }
        return min(max(section.top, visibleTop), section.bottom - section.header)
    }

    /// Where the scroll's top goes so that `section`, just opened, is shown, or nil where it already is: only as far
    /// as its bottom needs, or to its top where it is taller than the view or above it.
    public static func revealTop(_ section: Section, visibleTop: CGFloat, visibleHeight: CGFloat) -> CGFloat? {
        let visibleBottom = visibleTop + visibleHeight
        if section.top < visibleTop || section.bottom - section.top > visibleHeight {
            return section.top == visibleTop ? nil : section.top
        }
        return section.bottom > visibleBottom ? section.bottom - visibleHeight : nil
    }

    /// Where the scroll's top goes so that a thing at `before` before a change, now at `after`, stays where it was on
    /// screen, held inside what the content's `height` lets a view `visibleHeight` tall scroll to.
    public static func anchoredTop(visibleTop: CGFloat, before: CGFloat, after: CGFloat, height: CGFloat,
                                   visibleHeight: CGFloat) -> CGFloat {
        clamped(visibleTop + (after - before), height: height, visibleHeight: visibleHeight)
    }

    /// `top` held between 0 and the furthest a view `visibleHeight` tall scrolls over `height`.
    public static func clamped(_ top: CGFloat, height: CGFloat, visibleHeight: CGFloat) -> CGFloat {
        min(max(top, 0), max(height - visibleHeight, 0))
    }

    /// Where among these sections a section being dragged falls when its header's middle is at `y`: after every
    /// section whose middle is above it. The sections are the others, stacked without it.
    public func dropIndex(at y: CGFloat) -> Int {
        sections.filter { ($0.top + $0.bottom) / 2 < y }.count
    }

    /// These sections with a gap `height` tall opened before the one at `index`, as the others part to show where
    /// a dragged section will fall.
    public func parted(at index: Int, height: CGFloat) -> UnderlingAccordionLayout {
        var parted = self
        for i in parted.sections.indices where i >= index { parted.sections[i].top += height }
        parted.height += height
        return parted
    }

    /// The section a change keeps still when no header was clicked: the first whose top is in view, else the one
    /// the view's top falls in.
    public func anchor(visibleTop: CGFloat) -> Section? {
        sections.first { $0.top >= visibleTop } ?? sections.last { $0.top < visibleTop }
    }
}
