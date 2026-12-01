// One section of an accordion, and what an accordion tells its delegate, as `NSSplitViewItem` and
// `NSSplitViewDelegate` are to a split view.
import AppKit

/// A section of an `UnderlingAccordionView`: a header that opens and closes it, and a body, any view, sized by Auto
/// Layout to the accordion's width.
open class UnderlingAccordionItem: NSObject {
    /// What the accordion and its autosave know the item by.
    public let identifier: NSUserInterfaceItemIdentifier

    /// The words on the header.
    open var title: String { didSet { owner?.itemChangedLook(self) } }

    /// The body. Its height is what Auto Layout fits it to at the accordion's width.
    open var view: NSView {
        didSet { owner?.itemReplacedView(self, old: oldValue) }
    }

    /// A word at the header's trailing edge, which a closed section uses to say what its body holds; it shows only
    /// while the section is closed, the body saying it while open.
    open var detail: String? { didSet { owner?.itemChangedLook(self) } }

    /// A control at the header's trailing edge, standing in for `detail`.
    open var accessoryView: NSView? {
        didSet {
            oldValue?.removeFromSuperview()
            owner?.itemChangedLook(self)
        }
    }

    /// Shown over the header.
    open var toolTip: String? { didSet { owner?.itemChangedLook(self) } }

    /// Whether the header opens and closes the section. One that cannot is open, and draws no triangle.
    open var canCollapse = true {
        didSet {
            guard canCollapse != oldValue else { return }
            if !canCollapse { collapsedState = false }
            owner?.itemChangedCanCollapse(self)
        }
    }

    /// Whether the body is closed. Set it and the accordion closes or opens the section at once; animate it with
    /// `UnderlingAccordionView.setCollapsed(_:for:animated:)`.
    open var isCollapsed: Bool {
        get { collapsedState }
        set {
            if let owner {
                owner.setCollapsed(newValue, for: self, animated: false)
            } else {
                collapsedState = newValue && canCollapse
            }
        }
    }

    /// Whether the section is left out of the accordion while keeping its place in the order, for a section that
    /// does not apply now.
    open var isHidden = false {
        didSet {
            guard isHidden != oldValue else { return }
            owner?.itemChangedHidden(self)
        }
    }

    public init(identifier: NSUserInterfaceItemIdentifier, title: String, view: NSView) {
        self.identifier = identifier
        self.title = title
        self.view = view
        super.init()
    }

    /// The accordion holding the item.
    public internal(set) weak var owner: UnderlingAccordionView?

    // What the accordion keeps for the item: whether it is collapsed, and the views it draws it with.
    var collapsedState = false
    lazy var header = UnderlingAccordionHeaderView(item: self)
    lazy var container: UnderlingAccordionBodyView = UnderlingAccordionBodyView(item: self)
}

/// What an accordion asks before a change it did not make itself, and tells after any.
@objc public protocol UnderlingAccordionViewDelegate: AnyObject {
    @objc optional func accordionView(_ accordionView: UnderlingAccordionView, shouldCollapse item: UnderlingAccordionItem) -> Bool
    @objc optional func accordionView(_ accordionView: UnderlingAccordionView, shouldExpand item: UnderlingAccordionItem) -> Bool
    @objc optional func accordionView(_ accordionView: UnderlingAccordionView, shouldMoveItem item: UnderlingAccordionItem,
                                      toIndex index: Int) -> Bool
    @objc optional func accordionView(_ accordionView: UnderlingAccordionView, willCollapse item: UnderlingAccordionItem)
    @objc optional func accordionView(_ accordionView: UnderlingAccordionView, willExpand item: UnderlingAccordionItem)
    @objc optional func accordionView(_ accordionView: UnderlingAccordionView, didCollapse item: UnderlingAccordionItem)
    @objc optional func accordionView(_ accordionView: UnderlingAccordionView, didExpand item: UnderlingAccordionItem)
    @objc optional func accordionView(_ accordionView: UnderlingAccordionView, didMove item: UnderlingAccordionItem,
                                      fromIndex: Int, toIndex: Int)
    /// The header's menu for `item`, holding Collapse All and Expand All, for the host to add to.
    @objc optional func accordionView(_ accordionView: UnderlingAccordionView, willOpen menu: NSMenu,
                                      for item: UnderlingAccordionItem)
}

public extension UnderlingAccordionView {
    /// Posted with the item under `itemUserInfoKey`, as the delegate is told.
    static let willCollapseItemNotification = Notification.Name("UnderlingAccordionViewWillCollapseItem")
    static let willExpandItemNotification = Notification.Name("UnderlingAccordionViewWillExpandItem")
    static let didCollapseItemNotification = Notification.Name("UnderlingAccordionViewDidCollapseItem")
    static let didExpandItemNotification = Notification.Name("UnderlingAccordionViewDidExpandItem")
    /// Posted after a move, with the item, `fromIndexUserInfoKey` and `toIndexUserInfoKey`.
    static let didMoveItemNotification = Notification.Name("UnderlingAccordionViewDidMoveItem")
    static let itemUserInfoKey = "UnderlingAccordionItem"
    static let fromIndexUserInfoKey = "UnderlingAccordionFromIndex"
    static let toIndexUserInfoKey = "UnderlingAccordionToIndex"
}
