import CryptoKit
import Foundation

/// Work that survives a relaunch, kept on disk by content: one file an entry under `<root>/<build>/<kind>/`, named by a
/// digest of everything the entry was worked out from, so an entry is never stale, only missed.
///
/// Every write goes to a temporary file in the same folder and is renamed into place, and a read takes a missing,
/// short or unreadable entry as a miss, so the app, the command and the tests may share one root at once. A read sets
/// the entry's modification date, its last use. After a write takes the root past its cap the least recently used
/// entries are removed until it stands at three quarters of the cap, and entries unused for `age` go in the same
/// sweep; another build's folder goes once it has been unused for `otherBuildGrace`, so two builds run side by side,
/// the app and its own `liven`, do not empty each other's. The sweep runs on the cache's own queue, never a load's.
/// A build's folder is known by its `.used` stamp, and the cache reads, counts and removes nothing else under its root:
/// the root may share its folder with what is not the cache's, as `~/Library/Caches/Liven/` is `liven/` on a volume
/// that ignores case, where the looks check keeps its references.
///
/// No process has one unless it asks: `shared` is nil until the command or the app sets it, so a test never reads
/// what another run left (`DiskCache.standard()`, `LIVEN_DISK_CACHE`).
package final class DiskCache: @unchecked Sendable {
    /// The cache the process's work reads and writes, nil for none.
    package nonisolated(unsafe) static var shared: DiskCache?

    package let root: URL
    package let build: String
    package let cap: Int
    package let age: TimeInterval
    package let otherBuildGrace: TimeInterval
    private let queue = DispatchQueue(label: "liven.disk-cache", qos: .utility)
    /// The disk taken under `root`, by blocks, as last counted and added to since, nil before the first count; read on
    /// `queue` alone.
    private var held: Int?
    private var prepared = false

    package static let defaultCap = 2 << 30
    package static let defaultAge: TimeInterval = 30 * 24 * 3600
    package static let defaultGrace: TimeInterval = 24 * 3600
    /// The layout of an entry, changed whenever it changes, so no build reads another layout's bytes.
    static let format: UInt32 = 1
    private static let magic: UInt32 = 0x4C56_4331 // "LVC1"
    private static let stamp = ".used"

    package init(root: URL, build: String, cap: Int = DiskCache.defaultCap, age: TimeInterval = DiskCache.defaultAge,
                 otherBuildGrace: TimeInterval = DiskCache.defaultGrace) {
        self.root = root
        self.build = build
        self.cap = max(0, cap)
        self.age = age
        self.otherBuildGrace = otherBuildGrace
    }

    /// The cache a command or the app uses: `~/Library/Caches/Liven/<build>/`, or the root `LIVEN_DISK_CACHE` names, or
    /// none where it says `off`.
    package static func standard(environment: [String: String] = ProcessInfo.processInfo.environment) -> DiskCache? {
        let named = environment["LIVEN_DISK_CACHE"]
        if let named, ["off", "0", "none", "no"].contains(named.lowercased()) { return nil }
        let root: URL
        if let named, !named.isEmpty {
            root = URL(fileURLWithPath: (named as NSString).expandingTildeInPath, isDirectory: true)
        } else {
            guard let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first else { return nil }
            root = caches.appendingPathComponent("Liven", isDirectory: true)
        }
        return DiskCache(root: root, build: currentBuild())
    }

    /// The build this process is: a digest of its executable's size and modification date, and the entry layout.
    package static func currentBuild() -> String {
        var text = "format \(format)"
        if let url = Bundle.main.executableURL,
           let values = try? url.resolvingSymlinksInPath().resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey]) {
            text += " \(url.lastPathComponent) \(values.fileSize ?? 0) \(values.contentModificationDate?.timeIntervalSince1970 ?? 0)"
        }
        return String(hex(SHA256.hash(data: Data(text.utf8))).prefix(16))
    }

    /// The name of an entry whose key is written as `key`.
    package static func name(_ key: Data) -> String { hex(SHA256.hash(data: key)) }

    private static func hex<D: Sequence>(_ bytes: D) -> String where D.Element == UInt8 {
        bytes.map { String(format: "%02x", $0) }.joined()
    }

    private var folder: URL { root.appendingPathComponent(build, isDirectory: true) }

    package func url(kind: String, name: String) -> URL {
        folder.appendingPathComponent(kind, isDirectory: true)
            .appendingPathComponent(String(name.prefix(2)), isDirectory: true)
            .appendingPathComponent(name)
    }

    // MARK: - Entries

    /// The payload kept under `kind` and `name`, nil for a miss: missing, short, of another layout or not what was
    /// written. A hit is marked used.
    package func read(kind: String, name: String) -> Data? {
        let file = url(kind: kind, name: name)
        guard let data = try? Data(contentsOf: file, options: .mappedIfSafe), let payload = Self.unwrap(data) else { return nil }
        queue.async { try? FileManager.default.setAttributes([.modificationDate: Date()], ofItemAtPath: file.path) }
        return payload
    }

    /// Keeps `payload` under `kind` and `name`, off the caller's thread. A failure to write is a miss later, never an
    /// error now.
    package func write(kind: String, name: String, payload: Data) {
        let file = url(kind: kind, name: name)
        let data = Self.wrap(payload)
        queue.async { [self] in
            prepare()
            let dir = file.deletingLastPathComponent()
            let fm = FileManager.default
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
            let temp = dir.appendingPathComponent(".\(file.lastPathComponent).\(UUID().uuidString).tmp")
            guard (try? data.write(to: temp)) != nil else { return }
            if rename(temp.path, file.path) != 0 {
                try? fm.removeItem(at: temp)
                return
            }
            held = (held ?? 0) + Self.taken(file, written: data.count)
            if (held ?? 0) > cap { sweep() }
        }
    }

    /// Waits for every write and sweep asked for so far.
    package func flush() { queue.sync {} }

    /// Sweeps the root now, on the cache's queue, and waits for it.
    package func sweepNow() { queue.sync { prepare(); sweep() } }

    /// Removes old builds and counts the root, once, on the cache's queue; the app asks for it at launch.
    package func prepareSoon() { queue.async { [self] in prepare() } }

    // MARK: - The layout of an entry

    static func wrap(_ payload: Data) -> Data {
        var data = Data(capacity: payload.count + 24)
        func put<T: FixedWidthInteger>(_ value: T) { withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) } }
        put(magic)
        put(format)
        put(UInt64(payload.count))
        data.append(payload)
        put(check(payload))
        return data
    }

    static func unwrap(_ data: Data) -> Data? {
        guard data.count >= 24 else { return nil }
        func word<T: FixedWidthInteger>(_ at: Int, _: T.Type) -> T {
            var value: T = 0
            withUnsafeMutableBytes(of: &value) { $0.copyBytes(from: data[data.startIndex + at ..< data.startIndex + at + MemoryLayout<T>.size]) }
            return T(littleEndian: value)
        }
        guard word(0, UInt32.self) == magic, word(4, UInt32.self) == format else { return nil }
        let count = word(8, UInt64.self)
        guard count <= UInt64(data.count - 24) else { return nil }
        let n = Int(count)
        guard data.count == 24 + n else { return nil }
        let payload = data.subdata(in: data.startIndex + 16 ..< data.startIndex + 16 + n)
        guard word(16 + n, UInt64.self) == check(payload) else { return nil }
        return payload
    }

    /// FNV-1a over the payload, enough to find a torn or altered entry.
    static func check(_ payload: Data) -> UInt64 {
        var h: UInt64 = 0xcbf2_9ce4_8422_2325
        payload.withUnsafeBytes { for b in $0 { h = (h ^ UInt64(b)) &* 0x0000_0100_0000_01b3 } }
        return h
    }

    // MARK: - Bounds

    /// Marks this build used, removes other builds unused for the grace, and counts what the root holds.
    private func prepare() {
        guard !prepared else { return }
        prepared = true
        let fm = FileManager.default
        try? fm.createDirectory(at: folder, withIntermediateDirectories: true)
        fm.createFile(atPath: folder.appendingPathComponent(Self.stamp).path, contents: nil)
        let now = Date()
        for other in builds() where other.lastPathComponent != build {
            guard let used = (try? fm.attributesOfItem(atPath: other.appendingPathComponent(Self.stamp).path))?[.modificationDate] as? Date else { continue }
            if now.timeIntervalSince(used) > otherBuildGrace { try? fm.removeItem(at: other) }
        }
        held = entries().reduce(0) { $0 + $1.size }
        if (held ?? 0) > cap { sweep() }
    }

    /// The build folders under the root: each folder that holds a `.used` stamp, which only `prepare` writes.
    private func builds() -> [URL] {
        let fm = FileManager.default
        return ((try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: [.isDirectoryKey])) ?? []).filter {
            (try? $0.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true
                && fm.fileExists(atPath: $0.appendingPathComponent(Self.stamp).path)
        }
    }

    private struct Entry {
        var url: URL
        var size: Int
        var used: Date
    }

    /// Every entry file in the root's build folders, the stamps and the temporaries of a write in flight left out.
    private func entries() -> [Entry] {
        let keys: [URLResourceKey] = [.isRegularFileKey, .fileSizeKey, .totalFileAllocatedSizeKey, .contentModificationDateKey]
        var found: [Entry] = []
        for folder in builds() {
            guard let walk = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: keys) else { continue }
            for case let url as URL in walk {
                guard let values = try? url.resourceValues(forKeys: Set(keys)), values.isRegularFile == true,
                      !url.lastPathComponent.hasPrefix(".") else { continue }
                let size = values.totalFileAllocatedSize ?? values.fileSize ?? 0
                found.append(Entry(url: url, size: size, used: values.contentModificationDate ?? .distantPast))
            }
        }
        return found
    }

    /// The disk an entry takes, its blocks and not its bytes: a cache of many small entries takes several times its bytes
    /// on disk, and the cap bounds what the folder takes there. Its bytes where its blocks cannot be read.
    private static func taken(_ file: URL, written: Int) -> Int {
        (try? file.resourceValues(forKeys: [.totalFileAllocatedSizeKey]))?.totalFileAllocatedSize ?? written
    }

    /// Removes entries unused for `age`, then the least recently used until the root stands at three quarters of the
    /// cap. A file already gone is passed over.
    private func sweep() {
        let now = Date()
        var total = 0
        var kept: [Entry] = []
        for entry in entries() {
            if now.timeIntervalSince(entry.used) > age {
                try? FileManager.default.removeItem(at: entry.url)
            } else {
                kept.append(entry)
                total += entry.size
            }
        }
        let goal = cap / 4 * 3
        if total > cap {
            for entry in kept.sorted(by: { $0.used < $1.used }) where total > goal {
                try? FileManager.default.removeItem(at: entry.url)
                total -= entry.size
            }
        }
        held = total
    }
}

/// How a key is written for `DiskCache.name`: each value's bits in order, little-endian.
package struct DiskKey {
    package private(set) var data = Data()

    package init(_ kind: String) { text(kind) }

    package mutating func int(_ v: Int) { withUnsafeBytes(of: Int64(v).littleEndian) { data.append(contentsOf: $0) } }
    package mutating func word(_ v: UInt64) { withUnsafeBytes(of: v.littleEndian) { data.append(contentsOf: $0) } }
    package mutating func number(_ v: Double) { word((v + 0).bitPattern) }
    package mutating func text(_ s: String) {
        int(s.utf8.count)
        data.append(contentsOf: Array(s.utf8))
    }

    package var name: String { DiskCache.name(data) }
}
