// An accordion: sections stacked down one column, each a header that opens and closes the body under it, as a split
// view holds its items. The arrangement (order, what is open, what is hidden) is `UnderlingAccordionArrangement`'s and
// where things stand is `UnderlingAccordionLayout`'s; this view only puts its headers and bodies there, animates the
// way between, and keeps the scroll it is in where the reader is.
import AppKit

open class UnderlingAccordionView: NSView, NSUserInterfaceValidations {
    // MARK: Configuration

    open weak var delegate: UnderlingAccordionViewDelegate?

    /// The type and color the headers are drawn in.
    open var tokens = UnderlingTokens.standard {
        didSet {
            for item in items { item.header.refresh() }
            needsLayout = true
        }
    }

    /// The name the arrangement is kept under in the user defaults. Setting it restores what was kept, and every
    /// change after is kept; an item added later takes its kept place.
    open var autosaveName: String? {
        didSet {
            guard autosaveName != oldValue, let autosaveName,
                  let saved = UnderlingAccordionArrangement.Saved.load(autosaveName, from: autosaveDefaults) else { return }
            arrangement.restore(saved)
            syncCollapsed()
            needsLayout = true
        }
    }

    /// Where the autosave is kept: the standard defaults unless a host or a test says otherwise.
    open var autosaveDefaults: UserDefaults = .standard

    /// Whether a header can be dragged to move its section.
    open var allowsReordering = true

    /// Whether the header of a section that runs past the top of the scroll stays pinned there.
    open var floatsHeaders = true { didSet { placeFloatingHeaders() } }

    /// Whether opening and closing are animated. Reduce Motion makes them a cut whatever this says.
    open var animates = true

    // MARK: Items

    /// The items held, in order, hidden ones among them.
    open var items: [UnderlingAccordionItem] { arrangement.items.compactMap { byID[$0] } }

    open func item(withIdentifier identifier: NSUserInterfaceItemIdentifier) -> UnderlingAccordionItem? {
        byID[identifier.rawValue]
    }

    open func addItem(_ item: UnderlingAccordionItem) { insertItem(item, at: arrangement.items.count) }

    /// Puts `item` at `index` among the items, unless the autosave already knows its place.
    open func insertItem(_ item: UnderlingAccordionItem, at index: Int) {
        precondition(item.owner == nil, "an accordion item is held by one accordion at a time")
        let id = item.identifier.rawValue
        precondition(byID[id] == nil, "an accordion holds one item for each identifier")
        byID[id] = item
        arrangement.insert(id, at: index, collapsed: item.collapsedState, canCollapse: item.canCollapse)
        arrangement.setHidden(item.isHidden, for: id)
        item.collapsedState = arrangement.isCollapsed(id)
        item.owner = self
        item.container.embed(item.view)
        item.header.refresh()
        save()
        needsLayout = true
    }

    open func removeItem(_ item: UnderlingAccordionItem) {
        let id = item.identifier.rawValue
        guard byID[id] === item else { return }
        arrangement.remove(id)
        byID[id] = nil
        item.header.removeFromSuperview()
        item.container.removeFromSuperview()
        item.owner = nil
        save()
        needsLayout = true
    }

    /// Moves the item at `from` to stand at `to` once it has left `from`.
    open func moveItem(at from: Int, to: Int) {
        let before = items
        guard before.indices.contains(from), arrangement.move(at: from, to: to) else { return }
        let item = before[from]
        save()
        delegate?.accordionView?(self, didMove: item, fromIndex: from, toIndex: to)
        NotificationCenter.default.post(name: Self.didMoveItemNotification, object: self, userInfo: [
            Self.itemUserInfoKey: item, Self.fromIndexUserInfoKey: from, Self.toIndexUserInfoKey: to,
        ])
        needsLayout = true
    }

    // MARK: Opening and closing

    /// Closes or opens `item`'s section, animated or at once. The delegate is told but not asked.
    open func setCollapsed(_ collapsed: Bool, for item: UnderlingAccordionItem, animated: Bool) {
        change([(item, collapsed)], animated: animated, anchor: nil, reveal: collapsed ? nil : item)
    }

    /// Opens every section, as one change.
    @IBAction open func expandAll(_ sender: Any?) { setAll(collapsed: false, anchor: nil) }

    /// Closes every section that can close, as one change.
    @IBAction open func collapseAll(_ sender: Any?) { setAll(collapsed: true, anchor: nil) }

    open func validateUserInterfaceItem(_ item: NSValidatedUserInterfaceItem) -> Bool {
        switch item.action {
        case #selector(expandAll(_:)): return arrangement.canSetAll(collapsed: false)
        case #selector(collapseAll(_:)): return arrangement.canSetAll(collapsed: true)
        default: return true
        }
    }

    /// Scrolls the enclosing scroll view only as far as shows `item`'s section, or its top where it is taller than
    /// the view.
    open func scrollItemToVisible(_ item: UnderlingAccordionItem) {
        layoutSubtreeIfNeeded()
        guard let clip = enclosingClip, let section = shown.section(item.identifier.rawValue) else { return }
        let visible = visibleRect(in: clip)
        guard let top = UnderlingAccordionLayout.revealTop(section, visibleTop: visible.minY, visibleHeight: visible.height)
        else { return }
        scroll(clip, to: UnderlingAccordionLayout.clamped(top, height: shown.height, visibleHeight: visible.height),
               animated: shouldAnimate)
    }

    // MARK: The view

    public override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
    }

    public required init?(coder: NSCoder) {
        super.init(coder: coder)
        wantsLayer = true
    }

    open override var isFlipped: Bool { true }

    open override var intrinsicContentSize: NSSize {
        NSSize(width: NSView.noIntrinsicMetric, height: shown.height)
    }

    open override func viewWillMove(toSuperview newSuperview: NSView?) {
        super.viewWillMove(toSuperview: newSuperview)
        for observer in clipObservers { NotificationCenter.default.removeObserver(observer) }
        clipObservers = []
    }

    open override func viewDidMoveToSuperview() {
        super.viewDidMoveToSuperview()
        guard let clip = superview as? NSClipView else { return }
        clip.postsBoundsChangedNotifications = true
        clip.postsFrameChangedNotifications = true
        clipObservers = [
            NotificationCenter.default.addObserver(forName: NSView.boundsDidChangeNotification, object: clip,
                                                   queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.placeFloatingHeaders() }
            },
            NotificationCenter.default.addObserver(forName: NSView.frameDidChangeNotification, object: clip,
                                                   queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.needsLayout = true }
            },
            // A mouse attached or taken away changes whether a scroller takes room.
            NotificationCenter.default.addObserver(forName: NSScroller.preferredScrollerStyleDidChangeNotification,
                                                   object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.needsLayout = true }
            },
        ]
        needsLayout = true
    }

    open override func layout() {
        super.layout()
        guard running == 0, drag == nil else { return }
        apply(animated: false, anchor: nil, reveal: nil)
    }

    open override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        for item in items { item.header.needsDisplay = true }
    }

    // MARK: What the items and their headers tell it

    func itemChangedLook(_ item: UnderlingAccordionItem) {
        item.header.refresh()
    }

    func itemReplacedView(_ item: UnderlingAccordionItem, old: NSView) {
        old.removeFromSuperview()
        item.container.embed(item.view)
        needsLayout = true
    }

    func itemChangedCanCollapse(_ item: UnderlingAccordionItem) {
        arrangement.setCanCollapse(item.canCollapse, for: item.identifier.rawValue)
        item.collapsedState = arrangement.isCollapsed(item.identifier.rawValue)
        item.header.refresh()
        save()
        needsLayout = true
    }

    func itemChangedHidden(_ item: UnderlingAccordionItem) {
        arrangement.setHidden(item.isHidden, for: item.identifier.rawValue)
        needsLayout = true
    }

    /// A click on `item`'s header: it opens or closes, and with Option every section becomes what it becomes.
    func headerClicked(_ item: UnderlingAccordionItem, option: Bool) {
        guard item.canCollapse else { return }
        let collapsed = !item.isCollapsed
        if option {
            setAll(collapsed: collapsed, anchor: item)
        } else if allowed(item, collapsed: collapsed) {
            change([(item, collapsed)], animated: true, anchor: item, reveal: collapsed ? nil : item)
        }
    }

    /// The menu a header shows: Collapse All and Expand All, and what the delegate adds for `item`.
    func menu(for item: UnderlingAccordionItem) -> NSMenu {
        let menu = NSMenu()
        menu.addItem(withTitle: "Collapse All", action: #selector(collapseAll(_:)), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Expand All", action: #selector(expandAll(_:)), keyEquivalent: "").target = self
        delegate?.accordionView?(self, willOpen: menu, for: item)
        return menu
    }

    // MARK: Moving a section

    /// A section being dragged: its header follows the pointer while the others part to show where it will fall.
    private struct Drag {
        let item: UnderlingAccordionItem
        /// How far below the header's top it was taken hold of.
        let grab: CGFloat
        let header: CGFloat
        /// The others, stacked without it.
        let others: UnderlingAccordionLayout
        /// Where among the others it would fall now.
        var index: Int
    }

    private var drag: Drag?

    /// Whether a section is being dragged.
    var isDragging: Bool { drag != nil }

    /// Whether frames are the animation's or the drag's for now, so a body's own change of height waits.
    var isMoving: Bool { running > 0 || drag != nil }

    /// Lifts `item`'s section, taken hold of at `point` in the view, so it follows the pointer as its header alone.
    func beginDrag(_ item: UnderlingAccordionItem, at point: NSPoint) {
        let id = item.identifier.rawValue
        guard allowsReordering, drag == nil, let index = shown.sections.firstIndex(where: { $0.id == id }) else { return }
        let section = shown.sections[index]
        let others = UnderlingAccordionLayout(shown.sections.filter { $0.id != id }.map {
            ($0.id, $0.header, $0.body, $0.body > 0)
        })
        drag = Drag(item: item, grab: point.y - section.top, header: section.header, others: others, index: index)
        item.container.removeFromSuperview()
        item.header.removeFromSuperview()
        addSubview(item.header)
        item.header.frame = NSRect(x: 0, y: section.top, width: bandWidth, height: section.header)
        item.header.isLifted = true
        part(animated: shouldAnimate)
        dragged(to: point)
    }

    /// Moves the lifted header with the pointer at `point`, and parts the others where it would fall.
    func dragged(to point: NSPoint) {
        guard var drag else { return }
        let top = min(max(point.y - drag.grab, 0), max(bounds.height - drag.header, 0))
        drag.item.header.setFrameOrigin(NSPoint(x: 0, y: top))
        let index = drag.others.dropIndex(at: top + drag.header / 2)
        guard index != drag.index else { return }
        drag.index = index
        self.drag = drag
        part(animated: shouldAnimate)
    }

    /// Scrolls when the pointer of `event` is past the view's edge, keeping the lifted header under it.
    func autoscrollDrag(with event: NSEvent) {
        guard drag != nil, autoscroll(with: event) else { return }
        dragged(to: convert(event.locationInWindow, from: nil))
    }

    /// Drops the lifted section where it would fall, or with `cancelled` back where it was, and settles it.
    func endDrag(cancelled: Bool) {
        guard let drag else { return }
        self.drag = nil
        let item = drag.item
        item.header.isLifted = false
        if !cancelled, let to = arrangement.moveTarget(item.identifier.rawValue, toVisibleIndex: drag.index) {
            _ = requestMove(item, to: to)
        }
        settling = item.identifier.rawValue
        apply(animated: shouldAnimate, anchor: nil, reveal: nil, anchoring: false)
        settling = nil
    }

    /// The others at their parted places.
    private func part(animated: Bool) {
        guard let drag else { return }
        let parted = drag.others.parted(at: drag.index, height: drag.header)
        let width = columnWidth
        var frames: [(NSView, NSRect)] = []
        for section in parted.sections {
            guard let item = byID[section.id] else { continue }
            frames.append((item.header, NSRect(x: 0, y: section.top, width: bandWidth, height: section.header)))
            if section.body > 0 {
                frames.append((item.container, NSRect(x: 0, y: section.headerBottom, width: width, height: section.body)))
            }
        }
        if animated {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.15
                context.allowsImplicitAnimation = true
                for (view, frame) in frames { view.animator().frame = frame }
            }
        } else {
            for (view, frame) in frames { view.frame = frame }
        }
    }

    /// Moves `item` to `to` among the items if the delegate allows it.
    private func requestMove(_ item: UnderlingAccordionItem, to: Int) -> Bool {
        guard let from = items.firstIndex(where: { $0 === item }), from != to,
              delegate?.accordionView?(self, shouldMoveItem: item, toIndex: to) ?? true else { return false }
        moveItem(at: from, to: to)
        return true
    }

    /// Moves `item`'s section one place up or down among those shown: ⌥⌘↑ and ⌥⌘↓, and Move Up and Move Down
    /// to accessibility. Returns whether it moved.
    @discardableResult
    func moveByOne(_ item: UnderlingAccordionItem, up: Bool) -> Bool {
        let id = item.identifier.rawValue
        guard allowsReordering, drag == nil, let at = arrangement.visible.firstIndex(of: id),
              let to = arrangement.moveTarget(id, toVisibleIndex: up ? at - 1 : at + 1),
              requestMove(item, to: to) else { return false }
        layoutSubtreeIfNeededUnlessRunning()
        apply(animated: shouldAnimate, anchor: nil, reveal: id, anchoring: false)
        return true
    }

    /// The header shown `offset` places from `item`'s, for Up and Down between headers.
    func header(from item: UnderlingAccordionItem, offset: Int) -> UnderlingAccordionHeaderView? {
        let shownIDs = arrangement.visible
        guard let at = shownIDs.firstIndex(of: item.identifier.rawValue), shownIDs.indices.contains(at + offset) else {
            return nil
        }
        return byID[shownIDs[at + offset]]?.header
    }

    /// Opens or closes `item` from the keyboard, if the delegate allows it.
    func setOpen(_ open: Bool, for item: UnderlingAccordionItem) {
        guard item.canCollapse, item.isCollapsed == open, allowed(item, collapsed: !open) else { return }
        change([(item, !open)], animated: true, anchor: item, reveal: open ? item : nil)
    }

    // MARK: Internals

    private(set) var arrangement = UnderlingAccordionArrangement()
    private var byID: [String: UnderlingAccordionItem] = [:]
    /// The layout last put on screen, the one a change animates from.
    private(set) var shown = UnderlingAccordionLayout([])
    /// How many animations are running; layout leaves the frames to them meanwhile.
    private var running = 0
    /// The section a drop is settling, whose body opens from its new place.
    private var settling: String?
    private var clipObservers: [NSObjectProtocol] = []

    private var enclosingClip: NSClipView? { superview as? NSClipView }

    private var shouldAnimate: Bool {
        animates && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion && window != nil
    }

    private func visibleRect(in clip: NSClipView) -> NSRect { convert(clip.bounds, from: clip) }

    private func allowed(_ item: UnderlingAccordionItem, collapsed: Bool) -> Bool {
        collapsed ? delegate?.accordionView?(self, shouldCollapse: item) ?? true
            : delegate?.accordionView?(self, shouldExpand: item) ?? true
    }

    private func setAll(collapsed: Bool, anchor: UnderlingAccordionItem?) {
        let targets = items.filter { $0.canCollapse && $0.isCollapsed != collapsed && allowed($0, collapsed: collapsed) }
        change(targets.map { ($0, collapsed) }, animated: true, anchor: anchor, reveal: nil)
    }

    private func syncCollapsed() {
        for (id, item) in byID {
            item.collapsedState = arrangement.isCollapsed(id)
            item.header.refresh()
        }
    }

    private func save() {
        guard let autosaveName else { return }
        arrangement.saved.store(autosaveName, in: autosaveDefaults)
    }

    /// Makes the changes in `targets` one change: the delegate told, the autosave kept, one layout put on screen.
    private func change(_ targets: [(UnderlingAccordionItem, Bool)], animated: Bool, anchor: UnderlingAccordionItem?,
                        reveal: UnderlingAccordionItem?) {
        let changing = targets.filter { item, collapsed in
            item.owner === self && item.canCollapse && item.collapsedState != collapsed
        }
        guard !changing.isEmpty else { return }
        for (item, collapsed) in changing { tell(item, collapsed: collapsed, did: false) }
        for (item, collapsed) in changing {
            arrangement.setCollapsed(collapsed, for: item.identifier.rawValue)
            item.collapsedState = collapsed
        }
        save()
        layoutSubtreeIfNeededUnlessRunning()
        apply(animated: animated && shouldAnimate, anchor: anchor?.identifier.rawValue, reveal: reveal?.identifier.rawValue)
        for (item, collapsed) in changing { tell(item, collapsed: collapsed, did: true) }
    }

    private func layoutSubtreeIfNeededUnlessRunning() {
        // The layout a change animates from is the one on screen; an earlier change still pending is put there first.
        if running == 0, needsLayout { layoutSubtreeIfNeeded() }
    }

    private func tell(_ item: UnderlingAccordionItem, collapsed: Bool, did: Bool) {
        let name: Notification.Name
        switch (collapsed, did) {
        case (true, false): delegate?.accordionView?(self, willCollapse: item); name = Self.willCollapseItemNotification
        case (false, false): delegate?.accordionView?(self, willExpand: item); name = Self.willExpandItemNotification
        case (true, true): delegate?.accordionView?(self, didCollapse: item); name = Self.didCollapseItemNotification
        case (false, true): delegate?.accordionView?(self, didExpand: item); name = Self.didExpandItemNotification
        }
        NotificationCenter.default.post(name: name, object: self, userInfo: [Self.itemUserInfoKey: item])
    }

    /// The width the sections are laid out at: the scroll's, when the view is one's document, and always what is
    /// left beside a scroller that takes room, whether or not it shows, so a section opened or closed never makes
    /// the others wider or narrower as the scroller comes and goes.
    private var columnWidth: CGFloat {
        guard let clip = enclosingClip else { return bounds.width }
        guard let scroll = clip.superview as? NSScrollView, scroll.contentView === clip, scroll.hasVerticalScroller,
              scroll.scrollerStyle == .legacy else { return clip.bounds.width }
        return NSScrollView.contentSize(forFrameSize: scroll.frame.size, horizontalScrollerClass: nil,
                                        verticalScrollerClass: NSScroller.self, borderType: scroll.borderType,
                                        controlSize: .regular, scrollerStyle: .legacy).width
    }

    /// The width a header's band is drawn at: all the scroll shows, so a band runs under the room kept for a
    /// scroller that is not showing, while its words stay in the column.
    private var bandWidth: CGFloat {
        max(enclosingClip?.bounds.width ?? bounds.width, columnWidth)
    }

    /// The layout the arrangement asks for now, each open body measured at `width`.
    private func wanted(width: CGFloat) -> UnderlingAccordionLayout {
        let header = tokens.accordionHeaderHeight
        return UnderlingAccordionLayout(arrangement.visible.compactMap { id in
            guard let item = byID[id] else { return nil }
            let open = !item.collapsedState
            return (id, header, open ? item.container.measure(width: width) : 0, open)
        })
    }

    /// Puts the arrangement on screen: headers and bodies at their places, a closed or hidden body out of the view
    /// hierarchy, the scroll kept on what is being read (`anchor`, else the first section in view, unless the list is
    /// at its top, where it stays, so a section appearing above is seen) and moved only as
    /// far as shows `reveal`.
    private func apply(animated: Bool, anchor: String?, reveal: String?, anchoring: Bool = true) {
        let width = columnWidth
        let before = shown
        let after = wanted(width: width)
        shown = after

        var scrollTo: CGFloat?
        let clip = enclosingClip
        if let clip {
            let visible = visibleRect(in: clip)
            if anchoring, let anchor = anchor ?? (visible.minY > 0.5 ? before.anchor(visibleTop: visible.minY)?.id : nil),
               let was = before.section(anchor), let now = after.section(anchor) {
                let top = UnderlingAccordionLayout.anchoredTop(visibleTop: visible.minY, before: was.top, after: now.top,
                                                               height: after.height, visibleHeight: visible.height)
                if abs(top - visible.minY) > 0.5 { scrollTo = top }
            }
            if let reveal, let section = after.section(reveal) {
                let from = scrollTo ?? visible.minY
                if let top = UnderlingAccordionLayout.revealTop(section, visibleTop: from, visibleHeight: visible.height) {
                    scrollTo = UnderlingAccordionLayout.clamped(top, height: after.height, visibleHeight: visible.height)
                }
            }
        }

        // The view is as tall as the taller of the two layouts while the change runs, so nothing sliding is cut off
        // and the scroll can reach where it is going.
        let band = bandWidth
        resize(width: band, height: animated ? max(before.height, after.height) : after.height)
        invalidateIntrinsicContentSize()

        let first = after.sections.first?.id
        let last = after.sections.last?.id
        var frames: [(NSView, NSRect)] = []
        var leaving: [NSView] = []
        for item in items {
            let id = item.identifier.rawValue
            guard let section = after.section(id) else {
                item.header.removeFromSuperview()
                item.container.removeFromSuperview()
                continue
            }
            let header = item.header
            header.isFirst = id == first
            header.isLast = id == last
            header.trailingRoom = band - width
            if header.superview !== self {
                addSubview(header)
                header.frame = NSRect(x: 0, y: before.section(id)?.top ?? section.top, width: band, height: section.header)
            }
            frames.append((header, NSRect(x: 0, y: section.top, width: band, height: section.header)))
            let container = item.container
            if section.body > 0 {
                if container.superview !== self {
                    addSubview(container, positioned: .below, relativeTo: nil)
                    let from = id == settling ? nil : before.section(id)?.headerBottom
                    let top = animated ? (from ?? section.headerBottom) : section.headerBottom
                    container.frame = NSRect(x: 0, y: top, width: width, height: animated ? 0 : section.body)
                }
                frames.append((container, NSRect(x: 0, y: section.headerBottom, width: width, height: section.body)))
            } else if container.superview === self {
                if animated {
                    frames.append((container, NSRect(x: 0, y: section.headerBottom, width: width, height: 0)))
                }
                leaving.append(container)
            }
        }

        let finish: () -> Void = { [weak self] in
            guard let self else { return }
            for view in leaving where !self.isOpen(view) { view.removeFromSuperview() }
            self.resize(width: self.bandWidth, height: self.shown.height)
            self.placeFloatingHeaders()
        }

        if animated {
            running += 1
            NSAnimationContext.runAnimationGroup({ context in
                context.duration = 0.2
                context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                context.allowsImplicitAnimation = true
                for (view, frame) in frames { view.animator().frame = frame }
                for item in items { item.header.animator().openness = item.collapsedState ? 0 : 1 }
                if let clip, let scrollTo { scroll(clip, to: scrollTo, animated: true) }
            }, completionHandler: { [weak self] in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.running -= 1
                    if self.running == 0 { finish() }
                }
            })
        } else {
            for (view, frame) in frames { view.frame = frame }
            for item in items { item.header.openness = item.collapsedState ? 0 : 1 }
            for view in leaving { view.removeFromSuperview() }
            if let clip, let scrollTo { scroll(clip, to: scrollTo, animated: false) }
            placeFloatingHeaders()
        }
    }

    private func isOpen(_ container: NSView) -> Bool {
        guard let body = container as? UnderlingAccordionBodyView, let item = body.item else { return false }
        return !item.collapsedState && shown.section(item.identifier.rawValue) != nil
    }

    private func resize(width: CGFloat, height: CGFloat) {
        guard enclosingClip != nil else { return }
        let size = NSSize(width: width, height: height)
        if frame.size != size { setFrameSize(size) }
    }

    private func scroll(_ clip: NSClipView, to top: CGFloat, animated: Bool) {
        let point = convert(NSPoint(x: 0, y: top), to: clip)
        let origin = NSPoint(x: clip.bounds.minX, y: point.y)
        if animated {
            clip.animator().setBoundsOrigin(origin)
        } else {
            clip.setBoundsOrigin(origin)
        }
        clip.enclosingScrollView?.reflectScrolledClipView(clip)
    }

    /// Pins the header of the section running past the scroll's top there, until the next header pushes it off.
    func placeFloatingHeaders() {
        guard running == 0, drag == nil else { return }
        let visibleTop = enclosingClip.map { visibleRect(in: $0).minY }
        for section in shown.sections {
            guard let header = byID[section.id]?.header, header.superview === self else { continue }
            let top = floatsHeaders && visibleTop != nil
                ? UnderlingAccordionLayout.floatingTop(section, visibleTop: visibleTop!) : section.top
            if header.frame.minY != top { header.setFrameOrigin(NSPoint(x: 0, y: top)) }
            header.isFloating = top > section.top
        }
    }
}

/// The clip a body is shown under: as tall as the body is shown, its view pinned to its top at the accordion's
/// width, so an opening reveals it from the top down.
final class UnderlingAccordionBodyView: NSView {
    weak var item: UnderlingAccordionItem?
    private var width: NSLayoutConstraint?

    init(item: UnderlingAccordionItem) {
        self.item = item
        super.init(frame: .zero)
        clipsToBounds = true
    }

    required init?(coder: NSCoder) { fatalError("not from a nib") }

    override var isFlipped: Bool { true }

    /// A body whose view has grown or shrunk since it was placed (a row shown, a list opened) has the accordion lay
    /// its sections out again.
    override func layout() {
        super.layout()
        guard let item, let owner = item.owner, !owner.isMoving, !item.collapsedState, bounds.height > 0 else { return }
        if abs(measure(width: bounds.width) - bounds.height) > 0.5 { owner.needsLayout = true }
    }

    override func isAccessibilityElement() -> Bool { true }
    override func accessibilityRole() -> NSAccessibility.Role? { .group }
    override func accessibilityLabel() -> String? { item?.title }

    /// Holds `view` at its top.
    func embed(_ view: NSView) {
        if view.superview !== self { view.removeFromSuperview() }
        width?.isActive = false
        view.translatesAutoresizingMaskIntoConstraints = false
        addSubview(view)
        let width = view.widthAnchor.constraint(equalToConstant: max(bounds.width, 1))
        width.priority = NSLayoutConstraint.Priority(999)
        NSLayoutConstraint.activate([
            view.leadingAnchor.constraint(equalTo: leadingAnchor),
            view.topAnchor.constraint(equalTo: topAnchor),
            width,
        ])
        self.width = width
    }

    /// The body's height at `width`: what Auto Layout fits its view to.
    func measure(width: CGFloat) -> CGFloat {
        guard let view = item?.view else { return 0 }
        if width > 0, self.width?.constant != width { self.width?.constant = width }
        return ceil(view.fittingSize.height)
    }
}
