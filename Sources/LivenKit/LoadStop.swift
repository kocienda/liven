import Foundation

/// A load's stop: one flag, set from any thread, that the load it is installed for reads and ends on. Installed on the
/// loading thread for the length of a body (`during`), or for the rest of a thread's life (`install`), and carried to
/// every worker a split of the load starts (`Cores`), so a load stops wherever its work is.
///
/// A load reads it at each loop's back edge, every `interval` turns (a `sum`, a `list` on the tree and in both compiled
/// forms, a sampled grid's rows), at each copy an `each` makes, between the waves of kept `let`s and between its phases,
/// and ends by throwing `LoadStopped`. Bingo has no recursion and no open loop, so every formula ends: what a stop is for
/// is a load nobody wants any more, a stale one in the app or one a person interrupts at the command line, and never a
/// deadline. A stop that some reader swallowed on the way still ends the load, since a load asks again at its end
/// (`loadDrawing`), so a stopped load never hands back a drawing.
public final class LoadStop: @unchecked Sendable {
    private var lock = os_unfair_lock()
    private var stopped = false

    public init() {}

    /// Stops the load this is installed for, from any thread. Stopping twice is stopping once.
    public func stop() {
        os_unfair_lock_lock(&lock)
        stopped = true
        os_unfair_lock_unlock(&lock)
    }

    /// Whether `stop()` has been called.
    public var isStopped: Bool {
        os_unfair_lock_lock(&lock)
        defer { os_unfair_lock_unlock(&lock) }
        return stopped
    }

    /// How many turns of a loop run between two readings of the flag, a power of two: a reading is a thread-local load
    /// and a lock, a few nanoseconds, and the compiled forms count turns down to it rather than convert their index, so
    /// it costs nothing measurable even in the bare compiler's loop (an arithmetic `sum` there ran 6.1 ns a turn with it
    /// and 6.9 without, within the runs' spread), and a stopped loop of the tree's, about 95 ns a turn, ends within half
    /// a millisecond.
    public static let interval = 4096

    /// Whether turn `j` of a loop is one the flag is read at.
    @inline(__always) static func due(_ j: Int) -> Bool { j & (interval - 1) == 0 }

    /// The stop installed on this thread, or nil. Kept in a pthread key rather than the thread dictionary, since a loop
    /// reads it.
    public static var current: LoadStop? {
        pthread_getspecific(key).map { Unmanaged<LoadStop>.fromOpaque($0).takeUnretainedValue() }
    }

    /// Whether the stop installed on this thread has been stopped.
    static var stopping: Bool { current?.isStopped ?? false }

    /// Throws `LoadStopped` where the stop installed on this thread has been stopped.
    public static func check() throws {
        if stopping { throw LoadStopped() }
    }

    /// `body` with `stop` installed on this thread, what was installed before put back after. The caller holds `stop`
    /// for the length of the body, so the key holds it unretained.
    public static func during<T>(_ stop: LoadStop, _ body: () throws -> T) rethrows -> T {
        let outer = pthread_getspecific(key)
        pthread_setspecific(key, Unmanaged.passUnretained(stop).toOpaque())
        defer { pthread_setspecific(key, outer) }
        return try body()
    }

    /// `stop` installed on this thread for the rest of its life: the command's, which an interrupt stops. Held retained,
    /// since no body holds it.
    public static func install(_ stop: LoadStop) {
        pthread_setspecific(key, Unmanaged.passRetained(stop).toOpaque())
    }

    /// A load's `body` run under `stop`, or under the stop already installed where it is nil: what it gives, or
    /// `LoadStopped` wherever the stop was set by its end, whether the body threw that, another error a reader made of
    /// it, or a result some reader on the way worked out without it.
    static func stoppable<T>(_ stop: LoadStop?, _ body: () throws -> T) throws -> T {
        func run() throws -> T {
            do {
                let made = try body()
                try check()
                return made
            } catch {
                if stopping { throw LoadStopped() }
                throw error
            }
        }
        guard let stop else { return try run() }
        return try during(stop, run)
    }

    private static let key: pthread_key_t = {
        var key = pthread_key_t()
        pthread_key_create(&key, nil)
        return key
    }()
}

/// What a stopped load throws: no error of the movie's, but the load's own end, which a caller takes as "nothing to
/// show" rather than as a refusal to report.
public struct LoadStopped: Error, CustomStringConvertible {
    public init() {}
    public var description: String { "the load was stopped" }
}
