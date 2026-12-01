import AppKit
@testable import Underling
import XCTest

final class AccordionLayoutTests: XCTestCase {
    private let layout = UnderlingAccordionLayout([
        ("a", 20, 100, true), ("b", 20, 300, false), ("c", 20, 50, true),
    ])

    func testSectionsStackWithClosedBodiesTakingNoRoom() {
        XCTAssertEqual(layout.sections.map(\.top), [0, 120, 140])
        XCTAssertEqual(layout.section("b")?.body, 0)
        XCTAssertEqual(layout.height, 210)
    }

    func testAFloatingHeaderPinsUntilTheNextPushesItOff() throws {
        let a = try XCTUnwrap(layout.section("a"))
        XCTAssertEqual(UnderlingAccordionLayout.floatingTop(a, visibleTop: 0), 0)
        XCTAssertEqual(UnderlingAccordionLayout.floatingTop(a, visibleTop: 40), 40, "pinned at the view's top")
        XCTAssertEqual(UnderlingAccordionLayout.floatingTop(a, visibleTop: 110), 100, "pushed up by the end of a")
        let b = try XCTUnwrap(layout.section("b"))
        XCTAssertEqual(UnderlingAccordionLayout.floatingTop(b, visibleTop: 130), 120, "a closed section never floats")
    }

    func testOpeningScrollsOnlyAsFarAsShowsTheSection() throws {
        let c = try XCTUnwrap(layout.section("c"))
        XCTAssertNil(UnderlingAccordionLayout.revealTop(c, visibleTop: 0, visibleHeight: 300), "already in view")
        XCTAssertEqual(UnderlingAccordionLayout.revealTop(c, visibleTop: 0, visibleHeight: 150), 60, "its bottom just shows")
        XCTAssertEqual(UnderlingAccordionLayout.revealTop(c, visibleTop: 180, visibleHeight: 100), 140, "above the view")
        let a = try XCTUnwrap(layout.section("a"))
        XCTAssertEqual(UnderlingAccordionLayout.revealTop(a, visibleTop: 10, visibleHeight: 60), 0, "taller: its top")
        XCTAssertNil(UnderlingAccordionLayout.revealTop(a, visibleTop: 0, visibleHeight: 60))
    }

    func testWhatIsReadStaysPutAndTheScrollStaysInRange() {
        XCTAssertEqual(UnderlingAccordionLayout.anchoredTop(visibleTop: 400, before: 420, after: 120, height: 1000,
                                                            visibleHeight: 200), 100)
        XCTAssertEqual(UnderlingAccordionLayout.anchoredTop(visibleTop: 50, before: 60, after: 0, height: 1000,
                                                            visibleHeight: 200), 0)
        XCTAssertEqual(UnderlingAccordionLayout.clamped(900, height: 1000, visibleHeight: 200), 800)
        XCTAssertEqual(UnderlingAccordionLayout.clamped(30, height: 100, visibleHeight: 200), 0)
        XCTAssertEqual(layout.anchor(visibleTop: 0)?.id, "a")
        XCTAssertEqual(layout.anchor(visibleTop: 10)?.id, "b")
        XCTAssertEqual(layout.anchor(visibleTop: 200)?.id, "c", "past every top, the one the view's top falls in")
    }
}

final class AccordionDragTests: XCTestCase {
    private let others = UnderlingAccordionLayout([("a", 20, 100, true), ("b", 20, 0, false), ("c", 20, 40, true)])

    func testADraggedSectionFallsAfterEverySectionWhoseMiddleIsAbove() {
        XCTAssertEqual(others.dropIndex(at: 0), 0)
        XCTAssertEqual(others.dropIndex(at: 59), 0, "a's middle is at 60")
        XCTAssertEqual(others.dropIndex(at: 61), 1)
        XCTAssertEqual(others.dropIndex(at: 131), 2, "past b's middle, 130")
        XCTAssertEqual(others.dropIndex(at: 500), 3)
    }

    func testTheOthersPartToShowTheGap() {
        let parted = others.parted(at: 1, height: 20)
        XCTAssertEqual(parted.sections.map(\.top), [0, 140, 160])
        XCTAssertEqual(parted.height, others.height + 20)
    }

    func testAPressBecomesADragPastAFewPoints() {
        XCTAssertFalse(UnderlingAccordionHeaderView.isDrag(from: .zero, to: NSPoint(x: 2, y: 3)))
        XCTAssertTrue(UnderlingAccordionHeaderView.isDrag(from: .zero, to: NSPoint(x: 0, y: 5)))
    }
}

final class AccordionViewTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suite = ""

    override func setUp() {
        super.setUp()
        suite = "AccordionViewTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suite)
        super.tearDown()
    }

    /// A body `height` tall, any width.
    private func body(_ height: CGFloat) -> NSView {
        let view = NSView()
        view.translatesAutoresizingMaskIntoConstraints = false
        view.heightAnchor.constraint(equalToConstant: height).isActive = true
        return view
    }

    private func item(_ id: String, _ height: CGFloat, collapsed: Bool = false) -> UnderlingAccordionItem {
        let item = UnderlingAccordionItem(identifier: .init(id), title: id.capitalized, view: body(height))
        item.isCollapsed = collapsed
        return item
    }

    /// An accordion as a scroll view's document, in a window that is never shown.
    private func shown(height: CGFloat = 400, name: String? = nil,
                       _ items: [UnderlingAccordionItem]) -> (UnderlingAccordionView, NSScrollView, NSWindow) {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 300, height: height), styleMask: [.titled],
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let scroll = NSScrollView(frame: NSRect(x: 0, y: 0, width: 300, height: height))
        scroll.hasVerticalScroller = false
        let accordion = UnderlingAccordionView(frame: NSRect(x: 0, y: 0, width: 300, height: 10))
        accordion.animates = false
        accordion.autosaveDefaults = defaults
        accordion.autosaveName = name
        scroll.documentView = accordion
        window.contentView = scroll
        for item in items { accordion.addItem(item) }
        accordion.layoutSubtreeIfNeeded()
        return (accordion, scroll, window)
    }

    private func tops(_ accordion: UnderlingAccordionView) -> [String: CGFloat] {
        Dictionary(uniqueKeysWithValues: accordion.items.compactMap { item in
            item.header.superview === accordion ? (item.identifier.rawValue, item.header.frame.minY) : nil
        })
    }

    func testABodyThatGrowsMovesTheSectionsUnderIt() {
        let header = UnderlingTokens.standard.accordionHeaderHeight
        let stack = NSStackView(views: [body(40), body(30)])
        stack.orientation = .vertical
        stack.spacing = 0
        stack.views[1].isHidden = true
        let grows = UnderlingAccordionItem(identifier: .init("a"), title: "A", view: stack)
        let (accordion, _, window) = shown([grows, item("b", 20)])
        defer { window.close() }
        XCTAssertEqual(tops(accordion)["b"], header + 40)
        stack.views[1].isHidden = false
        window.contentView?.layoutSubtreeIfNeeded()
        accordion.layoutSubtreeIfNeeded()
        XCTAssertEqual(tops(accordion)["b"], header + 70, "a row shown in a body is room taken from the sections under it")
    }

    /// A closed header's detail stands whole at its trailing edge, set before the list is laid out or after; an
    /// open one says none, its body showing what the detail would.
    func testAHeadersDetailIsShownWhole() throws {
        let a = item("a", 40, collapsed: true), b = item("b", 40, collapsed: true)
        a.detail = "Rest"
        let (accordion, _, window) = shown([a, b])
        defer { window.close() }
        b.detail = "tug"
        accordion.layoutSubtreeIfNeeded()
        for (item, word) in [(a, "Rest"), (b, "tug")] {
            item.header.layoutSubtreeIfNeeded()
            let field = try XCTUnwrap(item.header.subviews.compactMap { $0 as? NSTextField }.first { $0.stringValue == word })
            XCTAssertGreaterThanOrEqual(field.frame.width, field.cell!.cellSize.width - 0.5, "\(word) is cut short")
            XCTAssertEqual(field.frame.maxX, item.header.bounds.maxX - UnderlingTokens.standard.accordionInset, accuracy: 0.5)
            XCTAssertFalse(field.isHidden)
        }
        accordion.setCollapsed(false, for: a, animated: false)
        accordion.layoutSubtreeIfNeeded()
        XCTAssertTrue(try XCTUnwrap(a.header.subviews.compactMap { $0 as? NSTextField }.first { $0.stringValue == "Rest" }).isHidden,
                      "an open section's header says no detail")
    }

    /// Beside a scroller that takes room and hides while the list fits, the sections are as wide while the list
    /// fits as while it scrolls: the scroller's room is kept whether or not it shows.
    func testTheColumnKeepsItsWidthAsAScrollerComesAndGoes() {
        let b = item("b", 600, collapsed: true)
        let (accordion, scroll, window) = shown(height: 200, [item("a", 40), b])
        defer { window.close() }
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.scrollerStyle = .legacy
        scroll.tile()
        accordion.needsLayout = true
        accordion.layoutSubtreeIfNeeded()
        let room = NSScroller.scrollerWidth(for: .regular, scrollerStyle: .legacy)
        let a = accordion.items[0]
        XCTAssertEqual(a.container.frame.width, 300 - room, "the list fits, and the room is kept")
        XCTAssertEqual(a.header.frame.width, 300, "the band runs under the room")
        XCTAssertEqual(a.header.frame.width - a.header.trailingRoom, 300 - room, "its words stay in the column")
        b.isCollapsed = false
        scroll.tile()
        accordion.layoutSubtreeIfNeeded()
        XCTAssertGreaterThan(accordion.frame.height, 200, "the list scrolls now")
        XCTAssertEqual(a.container.frame.width, 300 - room)
        XCTAssertEqual(b.container.frame.width, 300 - room)
        XCTAssertEqual(a.header.frame.width - a.header.trailingRoom, 300 - room)
        XCTAssertEqual(b.header.frame.width - b.header.trailingRoom, 300 - room)
    }

    /// A header made narrower, as when a scroller comes, moves its detail in to its new edge.
    func testANarrowedHeaderKeepsItsDetailInside() throws {
        let a = item("a", 40, collapsed: true)
        a.detail = "focus"
        let (accordion, _, window) = shown([a])
        defer { window.close() }
        a.header.setFrameSize(NSSize(width: a.header.frame.width - 15, height: a.header.frame.height))
        a.header.layoutSubtreeIfNeeded()
        let field = try XCTUnwrap(a.header.subviews.compactMap { $0 as? NSTextField }.first { $0.stringValue == "focus" })
        XCTAssertEqual(field.frame.maxX, a.header.bounds.maxX - accordion.tokens.accordionInset, accuracy: 0.5)
    }

    /// A list at its top stays there when a section appears above what is in view, so the new section is seen; one
    /// scrolled down keeps what is being read where it was.
    func testAListAtItsTopStaysThereAndOneScrolledDownStaysOnWhatIsRead() {
        let header = UnderlingTokens.standard.accordionHeaderHeight
        let a = item("a", 100), b = item("b", 400), c = item("c", 400)
        a.isHidden = true
        let (accordion, scroll, window) = shown(height: 200, [a, b, c])
        defer { window.close() }
        a.isHidden = false
        accordion.layoutSubtreeIfNeeded()
        XCTAssertEqual(scroll.contentView.bounds.minY, 0, "at the top, a's appearing is seen")
        a.isHidden = true
        accordion.layoutSubtreeIfNeeded()
        scroll.contentView.setBoundsOrigin(NSPoint(x: 0, y: header + 400))
        a.isHidden = false
        accordion.layoutSubtreeIfNeeded()
        XCTAssertEqual(scroll.contentView.bounds.minY, 2 * header + 500, accuracy: 0.5, "c, being read, stays put")
    }

    func testSectionsStandWhereTheArrangementSays() {
        let header = UnderlingTokens.standard.accordionHeaderHeight
        let (accordion, _, window) = shown([item("a", 100), item("b", 60, collapsed: true), item("c", 40)])
        defer { window.close() }
        XCTAssertEqual(tops(accordion), ["a": 0, "b": header + 100, "c": header * 2 + 100])
        XCTAssertEqual(accordion.frame.height, header * 3 + 140)
        XCTAssertEqual(accordion.frame.width, 300)
        let a = accordion.items[0]
        XCTAssertEqual(a.container.frame, NSRect(x: 0, y: header, width: 300, height: 100))
        XCTAssertEqual(a.view.frame.width, 300, "a body is laid out at the accordion's width")
        XCTAssertNil(accordion.items[1].container.superview, "a collapsed body is out of the view hierarchy")
        XCTAssertTrue(accordion.items[0].header.isFirst)
    }

    func testClosingOpeningHidingAndMovingPutThemBack() {
        let header = UnderlingTokens.standard.accordionHeaderHeight
        let (accordion, _, window) = shown([item("a", 100), item("b", 60), item("c", 40)])
        defer { window.close() }
        let (a, b, c) = (accordion.items[0], accordion.items[1], accordion.items[2])
        a.isCollapsed = true
        accordion.layoutSubtreeIfNeeded()
        XCTAssertEqual(tops(accordion), ["a": 0, "b": header, "c": header * 2 + 60])
        XCTAssertNil(a.container.superview)
        b.isHidden = true
        accordion.layoutSubtreeIfNeeded()
        XCTAssertEqual(tops(accordion), ["a": 0, "c": header])
        XCTAssertNil(b.header.superview)
        accordion.moveItem(at: 2, to: 0)
        accordion.layoutSubtreeIfNeeded()
        XCTAssertEqual(accordion.items.map(\.identifier.rawValue), ["c", "a", "b"])
        XCTAssertEqual(tops(accordion), ["c": 0, "a": header + 40])
        XCTAssertTrue(c.header.isFirst)
        b.isHidden = false
        a.isCollapsed = false
        accordion.layoutSubtreeIfNeeded()
        XCTAssertEqual(tops(accordion), ["c": 0, "a": header + 40, "b": header * 2 + 140])
        XCTAssertEqual(a.container.frame.height, 100)
        accordion.removeItem(b)
        accordion.layoutSubtreeIfNeeded()
        XCTAssertNil(b.owner)
        XCTAssertEqual(accordion.items.map(\.identifier.rawValue), ["c", "a"])
    }

    func testAnArrangementIsKeptAndRestoredUnderItsName() {
        let header = UnderlingTokens.standard.accordionHeaderHeight
        do {
            let (accordion, _, window) = shown(name: "Inspector", [item("a", 100), item("b", 60), item("c", 40)])
            defer { window.close() }
            accordion.moveItem(at: 0, to: 2)
            accordion.collapseAll(nil)
        }
        let (accordion, _, window) = shown(name: "Inspector", [
            item("a", 100), item("new", 30, collapsed: true), item("b", 60), item("c", 40),
        ])
        defer { window.close() }
        XCTAssertEqual(accordion.items.map(\.identifier.rawValue), ["b", "c", "a", "new"])
        XCTAssertTrue(accordion.items.allSatisfy(\.isCollapsed))
        XCTAssertEqual(tops(accordion), ["b": 0, "c": header, "a": header * 2, "new": header * 3])
        accordion.expandAll(nil)
        XCTAssertEqual(tops(accordion), ["b": 0, "c": header + 60, "a": header * 2 + 100, "new": header * 3 + 200])
    }

    func testTheDelegateIsAskedOnAClickAndToldOfEveryChange() {
        final class Watcher: NSObject, UnderlingAccordionViewDelegate {
            var said: [String] = []
            var refuse: Set<String> = []
            func accordionView(_ accordionView: UnderlingAccordionView, shouldCollapse item: UnderlingAccordionItem) -> Bool {
                !refuse.contains(item.identifier.rawValue)
            }
            func accordionView(_ accordionView: UnderlingAccordionView, willCollapse item: UnderlingAccordionItem) {
                said.append("will collapse \(item.identifier.rawValue)")
            }
            func accordionView(_ accordionView: UnderlingAccordionView, didCollapse item: UnderlingAccordionItem) {
                said.append("did collapse \(item.identifier.rawValue)")
            }
            func accordionView(_ accordionView: UnderlingAccordionView, didExpand item: UnderlingAccordionItem) {
                said.append("did expand \(item.identifier.rawValue)")
            }
        }
        let watcher = Watcher()
        let (accordion, _, window) = shown([item("a", 100), item("b", 60), item("c", 40)])
        defer { window.close() }
        accordion.delegate = watcher
        var posted: [Notification.Name] = []
        let observer = NotificationCenter.default.addObserver(forName: nil, object: accordion, queue: nil) {
            if $0.name.rawValue.hasPrefix("UnderlingAccordion") { posted.append($0.name) }
        }
        defer { NotificationCenter.default.removeObserver(observer) }
        watcher.refuse = ["b"]
        accordion.headerClicked(accordion.items[1], option: false)
        XCTAssertFalse(accordion.items[1].isCollapsed, "refused")
        accordion.headerClicked(accordion.items[0], option: true)
        XCTAssertEqual(accordion.items.map(\.isCollapsed), [true, false, true], "Option-click: all the delegate allows")
        XCTAssertEqual(watcher.said, ["will collapse a", "will collapse c", "did collapse a", "did collapse c"])
        XCTAssertEqual(posted, [UnderlingAccordionView.willCollapseItemNotification,
                                UnderlingAccordionView.willCollapseItemNotification,
                                UnderlingAccordionView.didCollapseItemNotification,
                                UnderlingAccordionView.didCollapseItemNotification])
        accordion.setCollapsed(false, for: accordion.items[2], animated: false)
        XCTAssertEqual(watcher.said.last, "did expand c")
    }

    func testCollapseAllAndExpandAllAreValidatedByWhatTheyWouldChange() {
        let (accordion, _, window) = shown([item("a", 100), item("b", 60, collapsed: true)])
        defer { window.close() }
        let collapse = NSMenuItem(title: "", action: #selector(UnderlingAccordionView.collapseAll(_:)), keyEquivalent: "")
        let expand = NSMenuItem(title: "", action: #selector(UnderlingAccordionView.expandAll(_:)), keyEquivalent: "")
        XCTAssertTrue(accordion.validateUserInterfaceItem(collapse))
        XCTAssertTrue(accordion.validateUserInterfaceItem(expand))
        accordion.collapseAll(nil)
        XCTAssertFalse(accordion.validateUserInterfaceItem(collapse))
        accordion.items[0].canCollapse = false
        XCTAssertFalse(accordion.items[0].isCollapsed, "a section that cannot close opens")
        accordion.expandAll(nil)
        XCTAssertFalse(accordion.validateUserInterfaceItem(expand))
        let menu = accordion.menu(for: accordion.items[0])
        XCTAssertEqual(menu.items.map(\.title), ["Collapse All", "Expand All"])
    }

    func testADragDropsTheSectionWhereTheOthersParted() {
        let header = UnderlingTokens.standard.accordionHeaderHeight
        let (accordion, _, window) = shown([item("a", 100), item("b", 60), item("c", 40)])
        defer { window.close() }
        let a = accordion.items[0]
        accordion.beginDrag(a, at: NSPoint(x: 10, y: 5))
        XCTAssertTrue(accordion.isDragging)
        XCTAssertNil(a.container.superview, "a lifted section is its header alone")
        XCTAssertTrue(a.header.isLifted)
        // Past c's middle: b and c close up above the gap.
        accordion.dragged(to: NSPoint(x: 10, y: header * 2 + 100 + 5))
        XCTAssertEqual(accordion.items[1].header.frame.minY, 0)
        XCTAssertEqual(accordion.items[2].header.frame.minY, header + 60)
        accordion.endDrag(cancelled: false)
        XCTAssertFalse(accordion.isDragging)
        XCTAssertFalse(a.header.isLifted)
        XCTAssertEqual(accordion.items.map(\.identifier.rawValue), ["b", "c", "a"])
        XCTAssertEqual(tops(accordion), ["b": 0, "c": header + 60, "a": header * 2 + 100])
        XCTAssertEqual(a.container.frame, NSRect(x: 0, y: header * 3 + 100, width: 300, height: 100))
    }

    func testEscapeOrARefusalPutsTheSectionBack() {
        final class Refuser: NSObject, UnderlingAccordionViewDelegate {
            func accordionView(_ accordionView: UnderlingAccordionView, shouldMoveItem item: UnderlingAccordionItem,
                               toIndex index: Int) -> Bool { false }
        }
        let header = UnderlingTokens.standard.accordionHeaderHeight
        let (accordion, _, window) = shown([item("a", 100), item("b", 60)])
        defer { window.close() }
        let a = accordion.items[0]
        accordion.beginDrag(a, at: NSPoint(x: 10, y: 5))
        accordion.dragged(to: NSPoint(x: 10, y: 400))
        accordion.endDrag(cancelled: true)
        XCTAssertEqual(accordion.items.map(\.identifier.rawValue), ["a", "b"])
        XCTAssertEqual(tops(accordion), ["a": 0, "b": header + 100])
        let refuser = Refuser()
        accordion.delegate = refuser
        accordion.beginDrag(a, at: NSPoint(x: 10, y: 5))
        accordion.dragged(to: NSPoint(x: 10, y: 400))
        accordion.endDrag(cancelled: false)
        XCTAssertEqual(accordion.items.map(\.identifier.rawValue), ["a", "b"])
        XCTAssertFalse(accordion.moveByOne(a, up: false))
        accordion.delegate = nil
        accordion.allowsReordering = false
        accordion.beginDrag(a, at: NSPoint(x: 10, y: 5))
        XCTAssertFalse(accordion.isDragging, "a view that does not reorder lifts nothing")
    }

    func testKeysMoveBetweenHeadersOpenCloseAndMoveSections() throws {
        let header = UnderlingTokens.standard.accordionHeaderHeight
        let (accordion, _, window) = shown([item("a", 100), item("b", 60), item("c", 40)])
        defer { window.close() }
        let (a, b, c) = (accordion.items[0], accordion.items[1], accordion.items[2])
        func key(_ character: Int, code: UInt16, flags: NSEvent.ModifierFlags = []) throws -> NSEvent {
            let text = String(UnicodeScalar(character)!)
            return try XCTUnwrap(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0,
                                                  windowNumber: window.windowNumber, context: nil, characters: text,
                                                  charactersIgnoringModifiers: text, isARepeat: false, keyCode: code))
        }
        XCTAssertTrue(accordion.header(from: a, offset: 1) === b.header)
        XCTAssertNil(accordion.header(from: a, offset: -1))
        b.header.keyDown(with: try key(NSLeftArrowFunctionKey, code: 123))
        XCTAssertTrue(b.isCollapsed, "Left closes")
        b.header.keyDown(with: try key(NSRightArrowFunctionKey, code: 124))
        XCTAssertFalse(b.isCollapsed, "Right opens")
        b.header.keyDown(with: try key(0x20, code: 49))
        XCTAssertTrue(b.isCollapsed, "Space toggles")
        b.header.keyDown(with: try key(0x0D, code: 36))
        XCTAssertFalse(b.isCollapsed, "Return toggles")
        c.header.keyDown(with: try key(NSUpArrowFunctionKey, code: 126, flags: [.command, .option]))
        XCTAssertEqual(accordion.items.map(\.identifier.rawValue), ["a", "c", "b"], "⌥⌘↑ moves c up")
        XCTAssertEqual(tops(accordion), ["a": 0, "c": header + 100, "b": header * 2 + 140])
        a.header.keyDown(with: try key(NSUpArrowFunctionKey, code: 126, flags: [.command, .option]))
        XCTAssertEqual(accordion.items.map(\.identifier.rawValue), ["a", "c", "b"], "the first goes no higher")
    }

    func testAHeaderIsADisclosureTriangleWithMovesForAccessibility() throws {
        let (accordion, _, window) = shown([item("a", 100), item("b", 60)])
        defer { window.close() }
        let a = accordion.items[0]
        XCTAssertEqual(a.header.accessibilityRole(), .disclosureTriangle)
        XCTAssertEqual(a.header.accessibilityLabel(), "A")
        XCTAssertTrue(a.header.isAccessibilityExpanded())
        XCTAssertEqual(a.container.accessibilityRole(), .group)
        XCTAssertEqual(a.container.accessibilityLabel(), "A")
        XCTAssertTrue(a.header.accessibilityPerformPress())
        XCTAssertTrue(a.isCollapsed)
        XCTAssertFalse(a.header.isAccessibilityExpanded())
        let actions = try XCTUnwrap(a.header.accessibilityCustomActions())
        XCTAssertEqual(actions.map(\.name), ["Move Up", "Move Down"])
        XCTAssertTrue(actions[1].handler?() ?? false)
        XCTAssertEqual(accordion.items.map(\.identifier.rawValue), ["b", "a"])
        accordion.allowsReordering = false
        XCTAssertNil(a.header.accessibilityCustomActions())
    }

    func testOpeningScrollsToShowTheSectionAndHeadersFloat() throws {
        let header = UnderlingTokens.standard.accordionHeaderHeight
        let (accordion, scroll, window) = shown(height: 200, [item("a", 300), item("b", 100, collapsed: true),
                                                               item("c", 300)])
        defer { window.close() }
        let clip = scroll.contentView
        let b = accordion.items[1]
        clip.scroll(to: NSPoint(x: 0, y: 150))
        scroll.reflectScrolledClipView(clip)
        accordion.placeFloatingHeaders()
        XCTAssertEqual(accordion.items[0].header.frame.minY, 150, "a's header pinned at the view's top")
        XCTAssertTrue(accordion.items[0].header.isFloating)
        accordion.headerClicked(b, option: false)
        XCTAssertFalse(b.isCollapsed)
        // b's section, 326 to 452, is now just in view at the bottom.
        XCTAssertEqual(clip.bounds.minY, header * 2 + 400 - 200)
        XCTAssertEqual(accordion.items[0].header.frame.minY, clip.bounds.minY, "a's header still pinned")
        clip.scroll(to: NSPoint(x: 0, y: 440))
        scroll.reflectScrolledClipView(clip)
        accordion.placeFloatingHeaders()
        XCTAssertEqual(b.header.frame.minY, header * 2 + 300 + 100 - header, "pushed up by the end of b, under c's")
        let c = accordion.items[2]
        let onScreen = c.header.frame.minY - clip.bounds.minY
        accordion.items[0].isCollapsed = true
        // Closing a, above what is read, leaves c where it was on screen.
        XCTAssertEqual(c.header.frame.minY - clip.bounds.minY, onScreen)
        XCTAssertEqual(clip.bounds.minY, 140)
        accordion.scrollItemToVisible(accordion.items[0])
        XCTAssertEqual(clip.bounds.minY, 0)
    }
}
