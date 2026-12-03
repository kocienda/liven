// Watching the files a scene is drawn from, by path: an editor that saves by writing a new file and renaming it over
// the old one replaces the file a descriptor would have held, so the watch reads each path afresh every time it
// looks. A handful of `stat`s a few times a second costs nothing, and it sees a change whichever way it was made.

import Foundation

/// What a file is, as far as telling a change goes: which file sits at the path, how long it is, when it was last
/// written. Nil for a path with nothing at it.
public struct FileSignature: Equatable {
    public let inode: UInt64
    public let size: Int64
    public let modified: timespec

    public init(inode: UInt64, size: Int64, modified: timespec) {
        self.inode = inode
        self.size = size
        self.modified = modified
    }

    public static func of(_ url: URL) -> FileSignature? {
        var st = stat()
        guard stat(url.path, &st) == 0 else { return nil }
        return FileSignature(inode: UInt64(st.st_ino), size: Int64(st.st_size), modified: st.st_mtimespec)
    }

    public static func == (a: FileSignature, b: FileSignature) -> Bool {
        a.inode == b.inode && a.size == b.size && a.modified.tv_sec == b.modified.tv_sec && a.modified.tv_nsec == b.modified.tv_nsec
    }
}

/// Tells a change to a set of files from the readings of a watch. A change is reported once it has held for two
/// readings running, so a file caught half written, or between an editor's delete and its rename, is not read.
public struct ChangeDetector {
    public typealias Reading = [URL: FileSignature?]

    /// The files as they were when last reported (or when watching began).
    public private(set) var settled: Reading
    private var pending: Reading?

    public init(_ reading: Reading) {
        settled = reading
    }

    /// The files as they are now, for `urls`.
    public static func read(_ urls: [URL]) -> Reading {
        Dictionary(urls.map { ($0, FileSignature.of($0)) }, uniquingKeysWith: { a, _ in a })
    }

    /// One reading. Answers true when the files differ from the settled ones and the reading before said the same.
    public mutating func observe(_ now: Reading) -> Bool {
        if now == settled {
            pending = nil
            return false
        }
        if now == pending {
            settled = now
            pending = nil
            return true
        }
        pending = now
        return false
    }
}

/// Watches files by path on the main run loop and calls `changed` when one of them changes.
public final class PathWatcher {
    public static let interval: TimeInterval = 0.2

    public private(set) var urls: [URL]
    private var detector: ChangeDetector
    private var timer: Timer?
    private let changed: () -> Void

    public init(_ urls: [URL], interval: TimeInterval = PathWatcher.interval, changed: @escaping () -> Void) {
        self.urls = urls
        self.changed = changed
        detector = ChangeDetector(ChangeDetector.read(urls))
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in self?.look() }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    /// Watches `urls` from now on, taking them as they are now as unchanged.
    public func watch(_ urls: [URL]) {
        self.urls = urls
        detector = ChangeDetector(ChangeDetector.read(urls))
    }

    public func stop() {
        timer?.invalidate()
        timer = nil
    }

    deinit { timer?.invalidate() }

    private func look() {
        if detector.observe(ChangeDetector.read(urls)) { changed() }
    }
}

/// What a reload does to the playhead: the time it was at is kept, a time past the new end goes to the end, and
/// whether it was playing is kept. The time is kept rather than the frame, since the rate may have changed too.
public enum Reload {
    public static func playhead(frame: Int, playing: Bool, from old: Timeline, to new: Timeline) -> (frame: Int, playing: Bool) {
        (new.frame(at: old.time(of: frame)), playing)
    }

    /// Whether a reload scrolls the Script to the word at the playhead: only where the playhead now stands a frame or
    /// more from the time it stood at, as a reload that cut the movie short moves it. A save of an edit keeps the
    /// playhead's time, so it leaves the Script where it was scrolled rather than pulling it back to the playhead's
    /// word. A first drawing, with nothing shown before it (`old` nil), shows its place.
    public static func revealsScript(from old: Double?, to new: Double, fps: Double) -> Bool {
        guard let old else { return true }
        return abs(new - old) >= 1 / max(fps, 1) - 1e-9
    }

    /// The files to watch: those the last good drawing was made from, and always the scene file itself and the files
    /// it is opened with (`also`), so a scene that has never opened is still watched and comes up when it is mended.
    public static func watched(scene: URL, sources: [URL]?, also: [URL] = []) -> [URL] {
        var urls = [scene]
        for u in also + (sources ?? []) where !urls.contains(where: { $0.standardizedFileURL == u.standardizedFileURL }) {
            urls.append(u)
        }
        return urls
    }
}
