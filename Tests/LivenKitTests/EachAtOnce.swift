import Foundation

/// Runs `body` for every item at once across the cores, and throws the first error any of them threw once all have
/// ended. A test that walks every example does it this way, so it is not the one shard left running long after the
/// others: it fills the cores they leave idle. XCTest takes an assertion from any thread.
///
/// The work runs on threads of its own with the main thread's 8 MB stack, never on GCD's workers: loading a movie
/// recurses deeper than their 512 KB stack holds, and a test process that overflows one dies with no word.
func eachAtOnce<T>(_ items: [T], _ body: (T) throws -> Void) throws {
    // Every thread has ended before this returns, so the body never outlives the call.
    try withoutActuallyEscaping(body) { body in try eachAtOnce(items, escaping: body) }
}

private func eachAtOnce<T>(_ items: [T], escaping body: @escaping (T) throws -> Void) throws {
    let lock = NSLock()
    var next = 0
    var failure: Error?
    let work: () -> Void = {
        while true {
            lock.lock()
            let i = next
            next += 1
            lock.unlock()
            guard i < items.count else { return }
            do {
                try body(items[i])
            } catch {
                lock.lock()
                if failure == nil { failure = error }
                lock.unlock()
            }
        }
    }
    // pthreads, joined before this returns, so nothing holds `body` once it does: a `Thread` keeps its block a
    // moment past its last line, which `withoutActuallyEscaping` traps on.
    var attributes = pthread_attr_t()
    pthread_attr_init(&attributes)
    defer { pthread_attr_destroy(&attributes) }
    pthread_attr_setstacksize(&attributes, 8 << 20)
    var threads: [pthread_t] = []
    for _ in 0 ..< min(items.count, ProcessInfo.processInfo.activeProcessorCount) {
        let context = Unmanaged.passRetained(Box(work)).toOpaque()
        var thread: pthread_t?
        let made = pthread_create(&thread, &attributes, { context in
            Unmanaged<Box>.fromOpaque(context).takeRetainedValue().work()
            return nil
        }, context)
        if made == 0, let thread { threads.append(thread) } else { Unmanaged<Box>.fromOpaque(context).release() }
    }
    if threads.isEmpty { work() }
    for thread in threads { pthread_join(thread, nil) }
    if let failure { throw failure }
}

private final class Box {
    let work: () -> Void
    init(_ work: @escaping () -> Void) { self.work = work }
}
