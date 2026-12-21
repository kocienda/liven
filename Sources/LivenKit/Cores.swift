import Foundation
import Synchronization

/// A thing done once: `claim()` is true for the first caller alone.
final class Once: @unchecked Sendable {
    private var lock = os_unfair_lock()
    private var claimed = false

    func claim() -> Bool {
        os_unfair_lock_lock(&lock)
        defer { os_unfair_lock_unlock(&lock) }
        if claimed { return false }
        claimed = true
        return true
    }
}

/// A claim made once for each key: `claim(k)` is true the first time `k` is asked, from any thread.
final class OnceEach<Key: Hashable>: @unchecked Sendable {
    private var lock = os_unfair_lock()
    private var claimed: Set<Key> = []

    func claim(_ key: Key) -> Bool {
        os_unfair_lock_lock(&lock)
        defer { os_unfair_lock_unlock(&lock) }
        return claimed.insert(key).inserted
    }
}

/// The machine's cores, as work split across them counts them.
public enum Cores {
    /// The performance cores: `hw.perflevel0.logicalcpu`, else every active core; at least 1. Work split across
    /// more workers than this runs some of them on the efficiency cores, which finish last and hold the rest up.
    public static let performance: Int = {
        let all = max(1, ProcessInfo.processInfo.activeProcessorCount)
        var count: Int32 = 0
        var size = MemoryLayout<Int32>.size
        guard sysctlbyname("hw.perflevel0.logicalcpu", &count, &size, nil, 0) == 0, count > 0 else { return all }
        return min(all, Int(count))
    }()

    private static let workersSlot = "liven.cores.workers"
    private static let floorsSlot = "liven.cores.ignores-floors"

    /// The workers a split started on this thread uses: `performance`, unless `splitting` set another for the
    /// length of its body. Kept per thread, so one load's setting reaches every split of that load and no other.
    /// Read on the calling thread before a split; a worker never reads it.
    public static var workers: Int {
        (Thread.current.threadDictionary[workersSlot] as? Int) ?? performance
    }

    /// Whether a split started on this thread ignores its floor, the count below which it runs on the calling
    /// thread alone: false, unless `splitting` set it, so a test can split work too small to split otherwise.
    public static var ignoresFloors: Bool {
        (Thread.current.threadDictionary[floorsSlot] as? Bool) ?? false
    }

    /// `body` with `workers` (at least 1) and `ignoringFloors` set for the splits started on this thread, each
    /// restored to what it was after.
    public static func splitting<T>(workers: Int, ignoringFloors: Bool = false, _ body: () throws -> T) rethrows -> T {
        let dictionary = Thread.current.threadDictionary
        let outerWorkers = dictionary[workersSlot]
        let outerFloors = dictionary[floorsSlot]
        dictionary[workersSlot] = max(1, workers)
        dictionary[floorsSlot] = ignoringFloors
        defer {
            if let outerWorkers { dictionary[workersSlot] = outerWorkers } else { dictionary.removeObject(forKey: workersSlot) }
            if let outerFloors { dictionary[floorsSlot] = outerFloors } else { dictionary.removeObject(forKey: floorsSlot) }
        }
        return try body()
    }

    /// `body(i)` for each `i` in `0..<count` across `workers` threads, each taking the next index as it finishes
    /// the last, so a slow index holds up no other; the results in index order. `workers <= 1` or `count <= 1`
    /// runs in order on the calling thread.
    static func each<T>(_ count: Int, workers: Int, _ body: (Int) -> T) -> [T] {
        let workers = shared(workers)
        guard workers > 1, count > 1 else { return (0..<count).map(body) }
        // The next index is claimed by one atomic add, with no lock; each result is written into its own slot of
        // memory made for them, which no other worker touches, so nothing guards them.
        let next = Atomic<Int>(0)
        let results = UnsafeMutablePointer<T?>.allocate(capacity: count)
        results.initialize(repeating: nil, count: count)
        defer {
            results.deinitialize(count: count)
            results.deallocate()
        }
        perform(min(workers, count), share: workers) { _ in
            while true {
                let i = next.wrappingAdd(1, ordering: .relaxed).oldValue
                guard i < count else { return }
                results[i] = body(i)
            }
        }
        return (0..<count).map { results[$0]! }
    }

    /// `body` of each contiguous range of `0..<count`, split into `min(workers, count)` ranges as even as they
    /// come, range `c` being `c * count / n ..< (c + 1) * count / n`, so none is empty and none starts past
    /// `count`; the results in order. `workers <= 1` or `count <= 1` runs `0..<count` on the calling thread.
    static func chunks<T>(_ count: Int, workers: Int, _ body: (Range<Int>) -> T) -> [T] {
        let workers = shared(workers)
        guard workers > 1, count > 1 else { return [body(0..<count)] }
        let n = min(workers, count)
        // Each range's result goes into its own slot of memory made for them, which no other worker touches.
        let results = UnsafeMutablePointer<T?>.allocate(capacity: n)
        results.initialize(repeating: nil, count: n)
        defer {
            results.deinitialize(count: n)
            results.deallocate()
        }
        perform(n, share: workers) { c in
            results[c] = body((c * count / n)..<((c + 1) * count / n))
        }
        return (0..<n).map { results[$0]! }
    }

    /// The lowest address this thread's stack may reach before work that nests is refused: the stack's base and an
    /// eighth of its size above it, kept back for what runs between two checks and for the refusal's unwinding. It is
    /// a share of the real stack and never a count of levels, so the same formula nests deeper on a thread with a
    /// larger stack, as it should. Worked out once a thread and kept in a pthread key: a thread's stack never moves,
    /// and every context and every node a compiler visits asks for it.
    @inlinable static func stackFloor() -> UInt {
        if let kept = pthread_getspecific(floorKey) { return UInt(bitPattern: kept) }
        let thread = pthread_self()
        let top = UInt(bitPattern: pthread_get_stackaddr_np(thread))
        let size = UInt(pthread_get_stacksize_np(thread))
        let floor = top - size + size / 8
        pthread_setspecific(floorKey, UnsafeRawPointer(bitPattern: floor))
        return floor
    }

    /// Each thread's `stackFloor`, its address as the key's value.
    @usableFromInline static let floorKey: pthread_key_t = {
        var k = pthread_key_t()
        pthread_key_create(&k, nil)
        return k
    }()

    /// Whether this thread's stack has grown down past `floor`, read from the address of a local.
    @inlinable static func stackBelow(_ floor: UInt) -> Bool {
        var mark: UInt8 = 0
        return withUnsafeMutablePointer(to: &mark) { UInt(bitPattern: $0) < floor }
    }

    /// Whether this thread's stack has grown down past its floor: what a walk of a formula's tree that keeps no floor
    /// of its own asks before it goes a level deeper, and answers in the way that is safe for it, a refusal, a yield
    /// to the tree or the answer that keeps nothing, rather than running out.
    @inlinable static func stackLow() -> Bool { stackBelow(stackFloor()) }

    /// The stack each worker runs on: a main thread's. A `frame` formula, a Bingo program or a pose read through
    /// other things' recurses as deep on a worker as on the thread that would have run it alone, and a dispatch
    /// worker's half a megabyte runs out where the main thread's eight do not.
    static let stackSize = 8 << 20

    /// `body` run on a stack of `stackSize`: here where this thread has one, else on a thread of its own, joined
    /// before the return. A movie read from a dispatch worker or a task's thread is read through it.
    /// `atLeast` is the stack this thread must have to run `body` here: `stackSize` for a load, and less for work
    /// that must stay on a thread that has nearly that, as a picture planned on the main thread does.
    ///
    /// A thread of its own takes this thread's switches with it, every `liven.` slot of its thread dictionary
    /// (`FrameKeeping`, `CageMorphing`, `LoadPhases`, `Cores.splitting` and the rest), so `body` runs under
    /// the choices it would have here. This thread waits meanwhile, so nothing is read by two at once.
    static func deep<T>(atLeast least: Int = stackSize, _ body: () throws -> T) throws -> T {
        if pthread_get_stacksize_np(pthread_self()) >= least { return try body() }
        let switches = Thread.current.threadDictionary.filter { ($0.key as? String)?.hasPrefix("liven.") == true }
        let carried = PassSlots.carried()
        var result: Result<T, Error>?
        perform(1, share: share) { _ in
            let dictionary = Thread.current.threadDictionary
            let before = switches.map { ($0.key, dictionary[$0.key]) }
            for (key, value) in switches { dictionary[key] = value }
            result = Result { try PassSlots.with(carried) { try body() } }
            for (key, value) in before { dictionary[key] = value }
        }
        return try result!.get()
    }

    /// The workers a split started on this thread may take: every core it is asked for on a thread no split made,
    /// and on a split's worker its share of the split's, the split's workers over its threads, at least 1. So a
    /// split nested in another divides the cores the outer one holds and makes no threads past them: twelve bodies
    /// split across twelve workers each work their own waves in order, where each making twelve threads of its own
    /// ran a hundred and forty-four at once and paid for their stacks, their scheduling and the cache lines they
    /// fought over. A body alone in its split still has every core.
    static var share: Int {
        let kept = Int(bitPattern: pthread_getspecific(shareKey))
        return kept > 0 ? kept : Int.max
    }

    /// `workers`, held to this thread's `share`.
    static func shared(_ workers: Int) -> Int { min(workers, share) }

    /// Each split's worker's `share`, its value the count; unset on a thread no split made.
    private static let shareKey: pthread_key_t = {
        var k = pthread_key_t()
        pthread_key_create(&k, nil)
        return k
    }()

    /// `body(i)` for each `i` in `0..<n` as `perform(_:_:)` runs it, each worker's `share` the `share` given over
    /// `n` threads.
    private static func perform(_ n: Int, share: Int, _ body: (Int) -> Void) {
        let each = max(1, share / max(1, n))
        perform(n) { i in
            pthread_setspecific(shareKey, UnsafeRawPointer(bitPattern: each))
            body(i)
        }
    }

    /// `body(i)` for each `i` in `0..<n`, each on a thread of its own with a stack of `stackSize`, returning when
    /// every one has: each thread is joined, so none holds `body` past the return. The load's stop installed on the
    /// calling thread (`LoadStop`) is installed on each, so a worker's loops stop with the load they work for.
    private static func perform(_ n: Int, _ body: (Int) -> Void) {
        withoutActuallyEscaping(body) { body in
            final class Work {
                let run: () -> Void
                init(_ run: @escaping () -> Void) { self.run = run }
            }
            var attributes = pthread_attr_t()
            pthread_attr_init(&attributes)
            defer { pthread_attr_destroy(&attributes) }
            pthread_attr_setstacksize(&attributes, stackSize)
            pthread_attr_set_qos_class_np(&attributes, qos_class_self(), 0)
            var threads: [pthread_t] = []
            let stop = LoadStop.current
            for i in 0..<n {
                let work = Unmanaged.passRetained(Work {
                    if let stop { LoadStop.during(stop) { body(i) } } else { body(i) }
                }).toOpaque()
                var thread: pthread_t?
                let made = pthread_create(&thread, &attributes, { context in
                    let work = Unmanaged<Work>.fromOpaque(context).takeRetainedValue()
                    work.run()
                    return nil
                }, work)
                if made == 0, let thread {
                    threads.append(thread)
                } else {
                    // No thread to be had: this index runs here, on the calling thread.
                    Unmanaged<Work>.fromOpaque(work).takeRetainedValue().run()
                }
            }
            for thread in threads { pthread_join(thread, nil) }
        }
    }
}
