import Foundation
import LivenEngine

/// The cache on disk that work which survives a relaunch is kept in, by content, under `~/Library/Caches/Liven/<build>/`
/// (the engine's `DiskCache`). A process has none until it asks: the command and the app turn it on, and the tests
/// never do, so no test reads what another run left. `LIVEN_DISK_CACHE` names another root, or `off` for none.
public enum DiskCaching {
    private nonisolated(unsafe) static var exitHooked = false

    /// Turns the standard cache on for this process and has it tidy its root, off the calling thread: another build's
    /// folder, its age and its cap. The writes still on their way when the process exits are finished first, so a
    /// command that draws and quits keeps what it worked out. Answers whether a cache is on.
    @discardableResult
    public static func useStandard() -> Bool {
        DiskCache.shared = DiskCache.standard()
        DiskCache.shared?.prepareSoon()
        if DiskCache.shared != nil, !exitHooked {
            exitHooked = true
            atexit { DiskCache.shared?.flush() }
        }
        return DiskCache.shared != nil
    }

    /// Waits for every write asked of the cache in use so far.
    public static func flush() { DiskCache.shared?.flush() }

    /// Where the cache in use keeps this build's entries, nil for none.
    public static var folder: URL? {
        DiskCache.shared.map { $0.root.appendingPathComponent($0.build, isDirectory: true) }
    }
}
