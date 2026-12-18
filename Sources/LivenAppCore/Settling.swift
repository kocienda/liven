import Foundation
import LivenKit

/// The turn queue a document's reads and edits go through, on the main thread. A turn starts from the document's
/// state, does its loading elsewhere and calls `landed` once its result is applied; one turn is in flight at a time,
/// and what is asked meanwhile waits its place: a turn, a body that builds an edit from what is shown (`whenSettled`),
/// or a load, which merges with a load still waiting so a burst of reloads reads the file once, and which stops a
/// load in flight that nothing waits behind but loads, since that load's reading is stale before it lands.
public final class Settling {
    /// What waits behind the turn in flight, in the order it was asked.
    private enum Item {
        case turn((_ landed: @escaping () -> Void) -> Void)
        case body(() -> Void)
        /// A load and the continuations of every load merged into it, run in order once it lands.
        case load(Load, [() -> Void])
    }

    /// A load turn: started with its own stop, which it hands its reading (`LoadStop`), and the call it lands by.
    public typealias Load = (_ stop: LoadStop, _ landed: @escaping () -> Void) -> Void

    /// The stop of the load in flight, nil while a turn that is no load is.
    private var flightStop: LoadStop?

    private var queue: [Item] = []
    /// Whether a turn has started and not yet landed.
    public private(set) var inFlight = false
    /// Whether a load is in flight or waits behind the turn in flight: a read of the movie that an edit made
    /// meanwhile stops, or that it starts again with what the edit wrote (`load(_:then:)`).
    public var loading: Bool { flightStop != nil || queue.contains { if case .load = $0 { true } else { false } } }
    /// Whether the queue is being worked through after a landing, so a body's own turn starts at once.
    private var draining = false
    /// What `isSettling` was when `onChange` last heard of it.
    private var reported = false

    /// Whether a turn is in flight or anything waits behind one.
    public var isSettling: Bool { inFlight || !queue.isEmpty }
    /// Whether a body may run now rather than wait its place: nothing is in flight and nothing waits ahead of it,
    /// which is true of a body the queue is running as it drains.
    public var mayRunNow: Bool { !inFlight && (queue.isEmpty || draining) }
    /// Called whenever `isSettling` changes: the window's reading toast and the undo manager's menu state follow it.
    public var onChange: (() -> Void)?

    public init() {}

    /// Starts a turn now if nothing is in flight or waiting, else queues it. A body run from the queue that starts
    /// a turn starts it at once, ahead of what still waits, since it is that body's own work.
    public func turn(_ start: @escaping (_ landed: @escaping () -> Void) -> Void) {
        if mayRunNow {
            begin(start, then: [])
        } else {
            queue.append(.turn(start))
        }
        report()
    }

    /// Runs `body` now if nothing is in flight or waiting, else once every turn asked before it has landed.
    public func whenSettled(_ body: @escaping () -> Void) {
        if mayRunNow {
            body()
        } else {
            queue.append(.body(body))
        }
        report()
    }

    /// A load turn, with what runs once it has landed. Merged with the load waiting last in the queue, which has not
    /// started: the one load reads what both would have, and both continuations run in the order they were asked.
    /// A load already in flight is never merged with, since it may have read the file before this was asked; it is
    /// stopped instead where nothing but loads waits behind it, so this one starts as soon as it lands, and it lands
    /// as any load does, its continuations run. Behind a turn or a body it runs whole, since they read what it shows.
    public func load(_ start: @escaping Load, then: @escaping () -> Void) {
        if mayRunNow {
            beginLoad(start, then: [then])
            report()
            return
        }
        if queue.allSatisfy({ if case .load = $0 { true } else { false } }) { flightStop?.stop() }
        if case .load(let waiting, let thens)? = queue.last {
            queue[queue.count - 1] = .load(waiting, thens + [then])
        } else {
            queue.append(.load(start, [then]))
        }
        report()
    }

    private func begin(_ start: (_ landed: @escaping () -> Void) -> Void, then: [() -> Void], stop: LoadStop? = nil) {
        inFlight = true
        // Set before the turn starts, since a turn that lands as it starts lands inside `start`.
        flightStop = stop
        var called = false
        start { [weak self] in
            guard !called else {
                assertionFailure("a turn landed twice")
                return
            }
            called = true
            for continuation in then { continuation() }
            self?.landed()
        }
    }

    private func beginLoad(_ start: Load, then: [() -> Void]) {
        let stop = LoadStop()
        begin({ landed in start(stop, landed) }, then: then, stop: stop)
    }

    /// The turn in flight has landed: the queue's bodies run in order until one of its items starts a turn.
    private func landed() {
        inFlight = false
        flightStop = nil
        // A turn that lands as it starts lands inside this loop; it keeps the outer drain's mark.
        let outer = draining
        draining = true
        while !inFlight, !queue.isEmpty {
            switch queue.removeFirst() {
            case .body(let body): body()
            case .turn(let start): begin(start, then: [])
            case .load(let start, let thens): beginLoad(start, then: thens)
            }
        }
        draining = outer
        report()
    }

    private func report() {
        guard isSettling != reported else { return }
        reported = isSettling
        onChange?()
    }
}

extension Settling {
    /// The stack a turn's reading runs on: a main thread's, since a deep formula in a movie recurses as deep off
    /// the main thread as on it, and a dispatch queue's thread has a fraction of that.
    public static let stackSize = 8 << 20

    /// Runs a turn's reading off the main thread, on a thread of its own with `stackSize`. Turns are one at a time,
    /// so the readings are too; the work hands its result back to the main thread itself.
    public static func offMain(_ work: @escaping () -> Void) {
        let thread = Thread(block: work)
        thread.stackSize = stackSize
        thread.qualityOfService = .userInitiated
        thread.name = "com.kocienda.liven.read"
        thread.start()
    }
}

/// An undo manager that does nothing while its document settles: an undo pressed then would apply to a file the turn
/// in flight is about to change, so its menu items dim for the moment and ⌘Z waits for the next press.
public final class SettlingUndoManager: UndoManager {
    /// Whether the document has a turn in flight or waiting.
    public var settling: () -> Bool = { false }

    override public var canUndo: Bool { settling() ? false : super.canUndo }
    override public var canRedo: Bool { settling() ? false : super.canRedo }

    override public func undo() {
        guard !settling() else { return }
        super.undo()
    }

    override public func redo() {
        guard !settling() else { return }
        super.redo()
    }
}
