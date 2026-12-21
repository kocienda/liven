import Foundation

/// What a pass keeps on its thread, the memos `MomentMemo`, `FrameLetMemo` and `PoseMemo` and an open
/// `FormulaCount`, held in one object reached through a pthread key rather than Foundation's thread dictionary.
/// The sweep reads these at every formula, and a dictionary lookup by a string key cost 12% to 22% of a sweep on one
/// worker and much of the traffic between cores on twelve; a key's slot is one load from the thread's own storage.
/// Each thread makes its object the first time it asks and frees it when the thread ends.
final class PassSlots {
    var moment: MomentMemo?
    var frameLets: FrameLetMemo?
    var pose: PoseMemo?
    var count: FormulaCount.Box?
    /// The reader a formula's moving params are read through (`Scene.runLink`), made once a thread.
    let params = ParamReader()

    private static let key: pthread_key_t = {
        var key = pthread_key_t()
        let made = pthread_key_create(&key) { Unmanaged<PassSlots>.fromOpaque($0).release() }
        precondition(made == 0, "no thread key for a pass's memos")
        return key
    }()

    /// This thread's slots, made the first time it asks.
    static var here: PassSlots {
        if let held = pthread_getspecific(key) { return Unmanaged<PassSlots>.fromOpaque(held).takeUnretainedValue() }
        let made = PassSlots()
        pthread_setspecific(key, Unmanaged.passRetained(made).toOpaque())
        return made
    }

    /// This thread's slots where it has made them, without making them: a reader outside any pass asks nothing more.
    static var held: PassSlots? {
        guard let held = pthread_getspecific(key) else { return nil }
        return Unmanaged<PassSlots>.fromOpaque(held).takeUnretainedValue()
    }

    /// What this thread holds, to be carried to a thread that runs in its place (`Cores.deep`).
    struct Carried {
        let moment: MomentMemo?
        let frameLets: FrameLetMemo?
        let pose: PoseMemo?
        let count: FormulaCount.Box?
    }

    static func carried() -> Carried {
        let slots = held
        return Carried(moment: slots?.moment, frameLets: slots?.frameLets, pose: slots?.pose, count: slots?.count)
    }

    /// Runs `body` with `carried` installed on this thread, what it held put back after.
    static func with<T>(_ carried: Carried, _ body: () throws -> T) rethrows -> T {
        let slots = here
        let before = Carried(moment: slots.moment, frameLets: slots.frameLets, pose: slots.pose, count: slots.count)
        slots.moment = carried.moment
        slots.frameLets = carried.frameLets
        slots.pose = carried.pose
        slots.count = carried.count
        defer {
            slots.moment = before.moment
            slots.frameLets = before.frameLets
            slots.pose = before.pose
            slots.count = before.count
        }
        return try body()
    }
}

/// A use's moving params as a formula reads them (`Scene.paramValue`), for the use, the time and the strictness its
/// fields hold now: one object a thread whose one closure is handed to the evaluator, where a closure made for each
/// formula was an allocation every formula of a frame paid for. A chain sets the fields around one formula and puts
/// back what they held, so a chain worked out inside another, through a read or a moment, leaves the outer one's.
final class ParamReader {
    private var scene: Unmanaged<Scene>?
    private var use = -1
    private var t = 0.0
    private var strict = false
    /// The closure the evaluator reads a param through, made once in `init`.
    private(set) var read: (Bingo.Symbol) throws -> Bingo.Value = { _ in .number(0) }

    init() {
        // The scene is borrowed, never retained: every worker reads through the one scene, and a retain and release
        // at each read made its reference count a line all twelve cores fought over.
        read = { [unowned(unsafe) self] symbol in
            try self.scene!._withUnsafeGuaranteedRef {
                try $0.paramValue(use: self.use, symbol: symbol, at: self.t, strict: self.strict)
            }
        }
    }

    /// What the fields held before a set, to be put back.
    struct Held {
        fileprivate let scene: Unmanaged<Scene>?
        fileprivate let use: Int
        fileprivate let t: Double
        fileprivate let strict: Bool
    }

    /// Points the reader at `use` of `scene` at `t`, giving back what it held.
    func set(_ scene: Scene, use: Int, at t: Double, strict: Bool) -> Held {
        let held = Held(scene: self.scene, use: self.use, t: self.t, strict: self.strict)
        self.scene = Unmanaged.passUnretained(scene)
        self.use = use
        self.t = t
        self.strict = strict
        return held
    }

    func restore(_ held: Held) {
        (scene, use, t, strict) = (held.scene, held.use, held.t, held.strict)
    }
}

/// What one walk of a thing's `frame` chain carries down its links (`Scene.runChain`): the pass's memos and the
/// param reader, fetched from the thread once for the walk and borrowed by each link, never copied.
struct ChainPass: ~Copyable {
    let moment: MomentMemo?
    let frameLets: FrameLetMemo?
    unowned(unsafe) let params: ParamReader

    init() {
        let slots = PassSlots.here
        (moment, frameLets, params) = (slots.moment, slots.frameLets, slots.params)
    }
}
