// The arrangement an accordion view keeps: which items it holds, in what order, which are collapsed and which are
// hidden, and what its autosave writes and restores. It needs no window, so `UnderlingAccordionView` draws it and the
// tests read it.
import Foundation

/// An accordion's items by identifier, in order, with what is collapsed and what is hidden.
///
/// The order is longer than the items: it also holds identifiers the arrangement has known and holds no item for now,
/// one removed or one a restored arrangement named before its item was added, so an item that returns takes its old
/// place. An item never seen takes the place it was added at.
public struct UnderlingAccordionArrangement: Equatable, Sendable {
    /// Every identifier known, in order, held or not.
    public private(set) var order: [String] = []
    /// The identifiers of the items held.
    public private(set) var held: Set<String> = []
    /// The known identifiers that are collapsed, held or not.
    public private(set) var collapsed: Set<String> = []
    /// The held identifiers that are hidden: absent from the view, keeping their place.
    public private(set) var hidden: Set<String> = []
    /// The held identifiers that cannot collapse.
    public private(set) var fixed: Set<String> = []

    public init() {}

    /// The items held, in order, hidden ones among them.
    public var items: [String] { order.filter { held.contains($0) } }

    /// The items the view shows, in order.
    public var visible: [String] { order.filter { held.contains($0) && !hidden.contains($0) } }

    public func isCollapsed(_ id: String) -> Bool { collapsed.contains(id) }
    public func isHidden(_ id: String) -> Bool { hidden.contains(id) }
    public func canCollapse(_ id: String) -> Bool { !fixed.contains(id) }

    // MARK: Items

    /// Holds `id` at `index` among the items, or after the last with no index. An identifier the arrangement already
    /// knows keeps its place and whether it was collapsed; one never seen goes where it was put, `collapsed` as given.
    /// Returns false for an identifier already held.
    @discardableResult
    public mutating func insert(_ id: String, at index: Int? = nil, collapsed isCollapsed: Bool = false,
                                canCollapse: Bool = true) -> Bool {
        guard !held.contains(id) else { return false }
        if !order.contains(id) {
            order.insert(id, at: fullIndex(forItemIndex: index ?? items.count))
            if isCollapsed && canCollapse { collapsed.insert(id) }
        }
        held.insert(id)
        if canCollapse { fixed.remove(id) } else { fixed.insert(id); collapsed.remove(id) }
        return true
    }

    /// Lets `id` go. Its place and whether it was collapsed are kept for when it returns.
    @discardableResult
    public mutating func remove(_ id: String) -> Bool {
        guard held.remove(id) != nil else { return false }
        hidden.remove(id)
        fixed.remove(id)
        return true
    }

    /// Moves the item at `from` among the items to stand at `to` among them once it has left `from`. Returns false
    /// when either index is out of range or nothing would move.
    @discardableResult
    public mutating func move(at from: Int, to: Int) -> Bool {
        let current = items
        guard current.indices.contains(from), current.indices.contains(to), from != to else { return false }
        let id = current[from]
        order.removeAll { $0 == id }
        order.insert(id, at: fullIndex(forItemIndex: to))
        return true
    }

    /// The index among the items of the item at `visibleIndex` among the visible, or of the place just past the
    /// last visible item for `visibleIndex == visible.count`, which a drop at the end asks for.
    public func itemIndex(forVisibleIndex visibleIndex: Int) -> Int? {
        let shown = visible
        guard visibleIndex >= 0, visibleIndex <= shown.count else { return nil }
        let all = items
        if visibleIndex == shown.count {
            return shown.last.flatMap { all.firstIndex(of: $0) } ?? (all.isEmpty ? nil : all.count - 1)
        }
        return all.firstIndex(of: shown[visibleIndex])
    }

    /// The index among the items, once `id` has left its place, that `move(at:to:)` takes so `id` stands at
    /// `visibleIndex` among the visible items it does not count: before the visible item now there, or just after
    /// the last. Nil for an identifier not held, an index out of range, or a place where it already stands.
    public func moveTarget(_ id: String, toVisibleIndex visibleIndex: Int) -> Int? {
        guard held.contains(id) else { return nil }
        let others = visible.filter { $0 != id }
        guard visibleIndex >= 0, visibleIndex <= others.count else { return nil }
        let rest = items.filter { $0 != id }
        let to: Int
        if visibleIndex < others.count {
            guard let at = rest.firstIndex(of: others[visibleIndex]) else { return nil }
            to = at
        } else if let last = others.last, let at = rest.firstIndex(of: last) {
            to = at + 1
        } else {
            to = rest.count
        }
        return items.firstIndex(of: id) == to ? nil : to
    }

    // MARK: Collapsing and hiding

    /// Sets whether `id` is collapsed. Returns whether it changed; an item that cannot collapse never does.
    @discardableResult
    public mutating func setCollapsed(_ isCollapsed: Bool, for id: String) -> Bool {
        guard held.contains(id), !fixed.contains(id), collapsed.contains(id) != isCollapsed else { return false }
        if isCollapsed { collapsed.insert(id) } else { collapsed.remove(id) }
        return true
    }

    /// Sets every held item that can collapse to `isCollapsed`, hidden ones too, and returns those that changed, in
    /// order: Collapse All, Expand All and an Option-click are one change, laid out once.
    @discardableResult
    public mutating func setAllCollapsed(_ isCollapsed: Bool) -> [String] {
        items.filter { setCollapsed(isCollapsed, for: $0) }
    }

    /// Whether Collapse All (`true`) or Expand All (`false`) would change anything.
    public func canSetAll(collapsed isCollapsed: Bool) -> Bool {
        items.contains { !fixed.contains($0) && collapsed.contains($0) != isCollapsed }
    }

    /// Sets whether `id` is hidden. Returns whether it changed.
    @discardableResult
    public mutating func setHidden(_ isHidden: Bool, for id: String) -> Bool {
        guard held.contains(id), hidden.contains(id) != isHidden else { return false }
        if isHidden { hidden.insert(id) } else { hidden.remove(id) }
        return true
    }

    /// Sets whether `id` can collapse; one that no longer can is opened. Returns whether it opened.
    @discardableResult
    public mutating func setCanCollapse(_ canCollapse: Bool, for id: String) -> Bool {
        guard held.contains(id) else { return false }
        if canCollapse { fixed.remove(id); return false }
        fixed.insert(id)
        return collapsed.remove(id) != nil
    }

    // MARK: Autosave

    /// What an autosave keeps: the order of every identifier known and which of them are collapsed. Whether an
    /// item is hidden is the host's to say each time, and is not kept.
    public struct Saved: Equatable, Sendable {
        public var order: [String]
        public var collapsed: [String]

        public init(order: [String], collapsed: [String]) {
            self.order = order
            self.collapsed = collapsed
        }

        /// The property list the user defaults hold.
        public var plist: [String: Any] { ["order": order, "collapsed": collapsed] }

        /// Reads a property list written by `plist`, or nil for anything else.
        public init?(plist: Any?) {
            guard let dictionary = plist as? [String: Any], let order = dictionary["order"] as? [String] else {
                return nil
            }
            self.order = order
            self.collapsed = dictionary["collapsed"] as? [String] ?? []
        }

        /// The defaults key an accordion saved under `name` is kept at.
        public static func key(_ name: String) -> String { "UnderlingAccordion Arrangement \(name)" }

        /// What is kept in `defaults` under `name`, if anything readable is.
        public static func load(_ name: String, from defaults: UserDefaults = .standard) -> Saved? {
            Saved(plist: defaults.object(forKey: key(name)))
        }

        /// Keeps this in `defaults` under `name`.
        public func store(_ name: String, in defaults: UserDefaults = .standard) {
            defaults.set(plist, forKey: Saved.key(name))
        }
    }

    /// What an autosave writes now.
    public var saved: Saved {
        Saved(order: order, collapsed: order.filter { collapsed.contains($0) })
    }

    /// Takes `saved`'s order and collapsed set. Items held that `saved` never named stay after the item they
    /// followed, or first where they followed none, and keep whether they are collapsed; identifiers `saved` names
    /// with no item are kept for when one is added. An item that cannot collapse stays open whatever was saved.
    public mutating func restore(_ saved: Saved) {
        var seen = Set<String>()
        var restored = saved.order.filter { seen.insert($0).inserted }
        let named = seen
        var previous: String?
        for id in order {
            if !named.contains(id) {
                let at = previous.flatMap { restored.firstIndex(of: $0) }.map { $0 + 1 } ?? 0
                restored.insert(id, at: at)
            }
            previous = id
        }
        let savedCollapsed = Set(saved.collapsed)
        collapsed = Set(restored.filter { id in
            guard !fixed.contains(id) else { return false }
            return named.contains(id) ? savedCollapsed.contains(id) : collapsed.contains(id)
        })
        order = restored
    }

    // MARK: Places

    /// The index in `order` an item put at `itemIndex` among the items goes to: before the item now there, or just
    /// after the last item for an index past them, so known identifiers with no item between two items stay where
    /// they were relative to both.
    private func fullIndex(forItemIndex itemIndex: Int) -> Int {
        let current = items
        if itemIndex < current.count, itemIndex >= 0 {
            return order.firstIndex(of: current[itemIndex]) ?? order.count
        }
        guard let last = current.last, let at = order.firstIndex(of: last) else { return order.count }
        return at + 1
    }
}
