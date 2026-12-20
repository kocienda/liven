import XCTest
import simd
@testable import LivenEngine

/// The cache on disk, each test in a folder of its own: an entry round-trips, a broken one is a miss, the sweep holds
/// the root to its cap by last use and to its age, another build's folder goes once it has been unused, and a surface's
/// open shares are read back from disk equal to those cast.
final class DiskCacheTests: XCTestCase {
    var root: URL!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory.appendingPathComponent("liven-disk-cache-\(UUID().uuidString)", isDirectory: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root)
    }

    func cache(build: String = "b1", cap: Int = DiskCache.defaultCap, age: TimeInterval = DiskCache.defaultAge) -> DiskCache {
        DiskCache(root: root, build: build, cap: cap, age: age)
    }

    func files(under url: URL) -> [URL] {
        let walk = FileManager.default.enumerator(at: url, includingPropertiesForKeys: nil)
        return (walk?.allObjects as? [URL] ?? []).filter { (try? $0.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true }
    }

    func testAnEntryRoundTripsAndLeavesNoTemporary() {
        let c = cache()
        let payload = Data((0 ..< 1000).map { UInt8($0 % 251) })
        XCTAssertNil(c.read(kind: "k", name: "aa11"))
        c.write(kind: "k", name: "aa11", payload: payload)
        c.flush()
        XCTAssertEqual(c.read(kind: "k", name: "aa11"), payload)
        XCTAssertEqual(c.read(kind: "other", name: "aa11"), nil, "a kind is a namespace")
        XCTAssertFalse(files(under: root).contains { $0.lastPathComponent.hasSuffix(".tmp") })
        // An empty payload is an entry too.
        c.write(kind: "k", name: "bb22", payload: Data())
        c.flush()
        XCTAssertEqual(c.read(kind: "k", name: "bb22"), Data())
    }

    func testABrokenEntryIsAMiss() throws {
        let c = cache()
        let payload = Data(repeating: 7, count: 64)
        c.write(kind: "k", name: "cc33", payload: payload)
        c.flush()
        let file = c.url(kind: "k", name: "cc33")
        let whole = try Data(contentsOf: file)

        try whole.prefix(whole.count - 3).write(to: file)
        XCTAssertNil(c.read(kind: "k", name: "cc33"), "a short entry")
        var flipped = whole
        flipped[30] ^= 0xff
        try flipped.write(to: file)
        XCTAssertNil(c.read(kind: "k", name: "cc33"), "an altered payload")
        var layout = whole
        layout[4] = 99
        try layout.write(to: file)
        XCTAssertNil(c.read(kind: "k", name: "cc33"), "another layout")
        try Data("not an entry".utf8).write(to: file)
        XCTAssertNil(c.read(kind: "k", name: "cc33"))
        try whole.write(to: file)
        XCTAssertEqual(c.read(kind: "k", name: "cc33"), payload)
    }

    /// Past the cap the least recently used go until three quarters of it remain; a read is a use.
    func testTheSweepKeepsTheMostRecentlyUsedUnderTheCap() throws {
        // Each entry one 4 KB block whole, its 24 bytes of frame and its payload, so its bytes and its blocks agree.
        let entry = 4096 - 24
        let c = cache(cap: 10 * 4096)
        let fm = FileManager.default
        for i in 0 ..< 10 {
            c.write(kind: "k", name: String(format: "%02d", i), payload: Data(repeating: UInt8(i), count: entry))
        }
        c.flush()
        // Ages from oldest (0) to newest (9), then 0 read again, so 1 is the oldest.
        for i in 0 ..< 10 {
            try fm.setAttributes([.modificationDate: Date(timeIntervalSinceNow: Double(i - 100))], ofItemAtPath: c.url(kind: "k", name: String(format: "%02d", i)).path)
        }
        XCTAssertNotNil(c.read(kind: "k", name: "00"))
        c.flush()
        c.write(kind: "k", name: "10", payload: Data(repeating: 10, count: entry))
        c.flush()
        let kept = (0 ... 10).filter { fm.fileExists(atPath: c.url(kind: "k", name: String(format: "%02d", $0)).path) }
        XCTAssertEqual(kept.count, 7, "three quarters of a cap of ten")
        XCTAssertEqual(Set(kept), [0, 5, 6, 7, 8, 9, 10])
    }

    /// An entry is counted by the blocks it takes on disk, so many small entries reach the cap their bytes never would.
    func testSmallEntriesAreCountedByTheirBlocks() throws {
        let c = cache(cap: 10 * 4096)
        for i in 0 ..< 11 {
            c.write(kind: "k", name: String(format: "%02d", i), payload: Data([UInt8(i)]))
        }
        c.flush()
        let kept = (0 ... 10).filter { FileManager.default.fileExists(atPath: c.url(kind: "k", name: String(format: "%02d", $0)).path) }
        XCTAssertLessThanOrEqual(kept.count, 10, "eleven one-block entries are past a cap of ten blocks")
    }

    func testTheSweepRemovesWhatIsUnusedForItsAge() throws {
        let c = cache(age: 3600)
        c.write(kind: "k", name: "old1", payload: Data([1]))
        c.write(kind: "k", name: "new1", payload: Data([2]))
        c.flush()
        try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSinceNow: -7200)], ofItemAtPath: c.url(kind: "k", name: "old1").path)
        c.sweepNow()
        XCTAssertNil(c.read(kind: "k", name: "old1"))
        XCTAssertEqual(c.read(kind: "k", name: "new1"), Data([2]))
    }

    /// Another build's folder is never read, and goes once unused for the grace; one used within it stays, so two
    /// builds run side by side keep their own.
    func testAnotherBuildIsNeverReadAndGoesOnceUnused() throws {
        let fm = FileManager.default
        let old = cache(build: "old"), near = cache(build: "near")
        old.write(kind: "k", name: "dd44", payload: Data([3]))
        near.write(kind: "k", name: "dd44", payload: Data([4]))
        old.flush()
        near.flush()
        let stale = Date(timeIntervalSinceNow: -2 * DiskCache.defaultGrace)
        try fm.setAttributes([.modificationDate: stale], ofItemAtPath: root.appendingPathComponent("old/.used").path)

        let now = cache(build: "now")
        XCTAssertNil(now.read(kind: "k", name: "dd44"))
        now.write(kind: "k", name: "ee55", payload: Data([5]))
        now.flush()
        XCTAssertFalse(fm.fileExists(atPath: root.appendingPathComponent("old").path))
        XCTAssertTrue(fm.fileExists(atPath: root.appendingPathComponent("near").path))
        XCTAssertEqual(near.read(kind: "k", name: "dd44"), Data([4]))
    }

    /// A folder under the root that is no build's, as the looks check's references stand beside the cache on a volume
    /// that ignores case, is never removed, swept or counted, however old it is and however far past its cap the root.
    func testAFolderThatIsNoBuildsIsLeftAlone() throws {
        let fm = FileManager.default
        let looks = root.appendingPathComponent("looks", isDirectory: true)
        try fm.createDirectory(at: looks, withIntermediateDirectories: true)
        let picture = looks.appendingPathComponent("hello.png")
        try Data(repeating: 9, count: 8 * 4096).write(to: picture)
        let long = Date(timeIntervalSinceNow: -400 * 24 * 3600)
        try fm.setAttributes([.modificationDate: long], ofItemAtPath: picture.path)
        try fm.setAttributes([.modificationDate: long], ofItemAtPath: looks.path)

        let c = cache(cap: 4 * 4096, age: 3600)
        c.write(kind: "k", name: "ff66", payload: Data([6]))
        c.flush()
        c.sweepNow()
        XCTAssertTrue(fm.fileExists(atPath: picture.path), "a folder with no `.used` stamp is not a build's")
        XCTAssertEqual(c.read(kind: "k", name: "ff66"), Data([6]), "its files count nothing toward the cap")
    }

    func testTheStandardCacheHonorsItsVariable() {
        XCTAssertNil(DiskCache.standard(environment: ["LIVEN_DISK_CACHE": "off"]))
        let named = DiskCache.standard(environment: ["LIVEN_DISK_CACHE": root.path])
        XCTAssertEqual(named?.root.standardizedFileURL.path, root.standardizedFileURL.path)
        XCTAssertEqual(DiskCache.standard(environment: [:])?.root.lastPathComponent, "Liven")
        XCTAssertEqual(DiskCache.currentBuild(), DiskCache.currentBuild())
    }

    // MARK: - Occlusion

    /// A ball resting in a bowl, with the ball's own surface as the one cast.
    func ballInBowl() -> (surface: SurfaceMesh, sources: [WrapSource]) {
        func band(_ center: SIMD3<Double>, _ r: Double, _ from: Double, _ to: Double, _ rings: Int, _ around: Int) -> ([SIMD3<Double>], [UInt32]) {
            var points: [SIMD3<Double>] = [], indices: [UInt32] = []
            for i in 0 ... rings {
                for j in 0 ..< around {
                    let p = from + (to - from) * Double(i) / Double(rings), a = 2 * Double.pi * Double(j) / Double(around)
                    points.append(center + r * SIMD3(sin(p) * cos(a), cos(p), sin(p) * sin(a)))
                }
            }
            for i in 0 ..< rings {
                for j in 0 ..< around {
                    let a = UInt32(i * around + j), b = UInt32((i + 1) * around + j)
                    let c = UInt32((i + 1) * around + (j + 1) % around), d = UInt32(i * around + (j + 1) % around)
                    indices += [a, b, d, b, c, d]
                }
            }
            return (points, indices)
        }
        let center = SIMD3<Double>(0, -68, 0)
        let ball = band(center, 50, 0, .pi, 12, 24), bowl = band(.zero, 120, .pi / 2, .pi, 8, 24)
        let surface = SurfaceMesh(positions: ball.0.map { SIMD3<Float>($0) }, normals: ball.0.map { SIMD3<Float>(($0 - center) / 50) },
                                  indices: ball.1)
        return (surface, [WrapSource(positions: ball.0, indices: ball.1, depth: 0), WrapSource(positions: bowl.0, indices: bowl.1, depth: 0)])
    }

    /// Cast once with a cache on disk, the shares read back by a fresh process's surface cache are those cast, and
    /// cast by none; a broken entry is cast again and written whole.
    func testOpenSharesAreReadBackFromDisk() throws {
        let (surface, sources) = ballInBowl()
        let key = OcclusionKey(surface: surface, sources: sources, own: 0, reach: 60)
        let before = DiskCache.shared
        defer { DiskCache.shared = before }

        DiskCache.shared = nil
        let cast = SurfaceCache().open(for: key, surface: surface) { sources }
        XCTAssertEqual(cast.count, surface.positions.count)

        let disk = cache()
        DiskCache.shared = disk
        XCTAssertEqual(SurfaceCache().open(for: key, surface: surface) { sources }, cast)
        disk.flush()
        let file = disk.url(kind: "occlusion", name: key.diskName)
        XCTAssertTrue(FileManager.default.fileExists(atPath: file.path))

        var asked = false
        XCTAssertEqual(SurfaceCache().open(for: key, surface: surface) { asked = true; return sources }, cast)
        XCTAssertFalse(asked, "read from disk, not cast")

        try Data("broken".utf8).write(to: file)
        XCTAssertEqual(SurfaceCache().open(for: key, surface: surface) { asked = true; return sources }, cast)
        XCTAssertTrue(asked, "a broken entry is cast again")
        disk.flush()
        XCTAssertNotNil(disk.read(kind: "occlusion", name: key.diskName))

        let other = OcclusionKey(surface: surface, sources: sources, own: 0, reach: 61)
        XCTAssertNotEqual(other.diskName, key.diskName)
    }
}
