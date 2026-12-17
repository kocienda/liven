import XCTest
import simd
@testable import LivenEngine
@testable import LivenKit

/// A cast member's kept `let`s in the cache on disk (`KeptDisk`): every kind of value comes back as it was written,
/// bit for bit, and a load that reads them from disk keeps what a load with no cache works out, in a folder of the
/// test's own.
final class KeptDiskTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-kept-disk-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func testEveryValueRoundTrips() {
        var turn = Turn3.none
        turn.quaternion = simd_quatd(vector: SIMD4(0.1, -0.2, 0.3, 0.927))
        let transform = Transform3(simd_double4x4(rows: [SIMD4(1, 2, 3, 4), SIMD4(-5, 6.5, 7, 8), SIMD4(9, 10, 11, 1e-300), SIMD4(0, 0, 0, 1)]))
        let values: [Bingo.Value] = [
            .number(3.25), .number(-0.0), .number(.infinity), .number(.nan),
            .point(1.5, -2), .point3(0, 1e-12, -7),
            .word(""), .word("#e8c39e"), .word("sk\u{00FC}ll \u{1F480}"),
            .list([]), .list([.number(1), .word("a"), .list([.point(1, 2), .point3(3, 4, 5)])]),
            .turn(turn), .transform(transform),
        ]
        for value in values {
            let back = KeptDisk.decode(KeptDisk.encode(value))
            // Written out, so a NaN compares; and the payload again, so the bits compare.
            XCTAssertEqual(back.map { "\($0)" }, "\(value)")
            XCTAssertEqual(back.map(KeptDisk.encode), KeptDisk.encode(value))
        }
        XCTAssertEqual(KeptDisk.decode(KeptDisk.encode(.turn(turn))), .turn(turn), "a turn is not made unit again")
    }

    func testABrokenPayloadIsNoValue() {
        let good = KeptDisk.encode(.list([.number(1), .word("two")]))
        XCTAssertNil(KeptDisk.decode(Data()))
        XCTAssertNil(KeptDisk.decode(good.dropLast()))
        XCTAssertNil(KeptDisk.decode(good + Data([0])))
        XCTAssertNil(KeptDisk.decode(Data([9])))
        XCTAssertNil(KeptDisk.decode(Data([4, 0xFF, 0xFF, 0xFF, 0x7F])))
    }

    /// Three uses of one member that read a param, the light and a beat, so some values are shared and some are not.
    func writeDots() throws -> URL {
        try """
        bingo = \"\"\"
        let plain = 3 * 4
        let wide = $size * 2 + start
        let far = light_amount * 10
        let deep = wide + plain
        let tag = "dot"
        let pair = [wide, far]
        \"\"\"

        [params]
        size = 20

        [[shape]]
        kind = "disc"
        color = "red"
        size = "$size"
        at = ["= deep + far + pair[0] * 0", 0]
        frame.opacity = "= 0.5 + 0 * plain"
        """.write(to: scratch.appendingPathComponent("props/dot.toml"), atomically: true, encoding: .utf8)
        let movie = scratch.appendingPathComponent("dots.liven")
        try """
        size = [600, 400]
        fps = 10
        end = 1

        [beats]
        start = 0.2

        [light]
        sky = "#b9dfea"
        amount = 0.3

        [[shape]]
        cast-member = "dot"
        at = [100, 200]
        with = { size = 10 }

        [[shape]]
        cast-member = "dot"
        at = [300, 200]
        with = { size = 30 }

        [[shape]]
        cast-member = "dot"
        at = [500, 200]
        with = { size = 10 }
        """.write(to: movie, atomically: true, encoding: .utf8)
        return movie
    }

    func tables(_ movie: URL) throws -> [String: [String: String]] {
        KeptSharingTests.tables(try XCTUnwrap(try loadDrawing(scene: movie) as? Scene))
    }

    func testALoadFromTheDiskCacheKeepsWhatAColdLoadWorksOut() throws {
        let movie = try writeDots()
        let root = scratch.appendingPathComponent("cache", isDirectory: true)
        let before = DiskCache.shared
        defer { DiskCache.shared = before }

        DiskCache.shared = nil
        let cold = try tables(movie)
        XCTAssertGreaterThan(cold.values.reduce(0) { $0 + $1.count }, 0)

        let disk = DiskCache(root: root, build: "test")
        DiskCache.shared = disk
        XCTAssertEqual(try tables(movie), cold, "worked out and written")
        disk.flush()
        let folder = root.appendingPathComponent("test/\(KeptDisk.kind)", isDirectory: true)
        let entries = (FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil)?.allObjects as? [URL] ?? [])
            .filter { !$0.hasDirectoryPath }
        // `plain`, `tag` and `far` once, and `wide`, `deep` and `pair` once a size: nine values.
        XCTAssertEqual(entries.count, 9)

        XCTAssertEqual(try tables(movie), cold, "read from disk")

        // Each entry of a number made to hold another: a load reads it in the place of working the `let` out.
        for entry in entries {
            guard case .number? = DiskCache.unwrap(try Data(contentsOf: entry)).flatMap(KeptDisk.decode) else { continue }
            try DiskCache.wrap(KeptDisk.encode(.number(777))).write(to: entry)
        }
        let read = try tables(movie)
        XCTAssertTrue(read.values.contains { $0["plain"] == "\(Bingo.Value.number(777))" }, "\(read)")

        // A broken entry is a miss, worked out again.
        for entry in entries { try Data("broken".utf8).write(to: entry) }
        XCTAssertEqual(try tables(movie), cold, "worked out again")
    }

    func testAnEditedMemberMissesWhatItsOldTextWrote() throws {
        let movie = try writeDots()
        let root = scratch.appendingPathComponent("cache", isDirectory: true)
        let before = DiskCache.shared
        defer { DiskCache.shared = before }
        let disk = DiskCache(root: root, build: "test")
        DiskCache.shared = disk
        _ = try tables(movie)
        disk.flush()

        let member = scratch.appendingPathComponent("props/dot.toml")
        try (try String(contentsOf: member, encoding: .utf8)).replacingOccurrences(of: "3 * 4", with: "3 * 5")
            .write(to: member, atomically: true, encoding: .utf8)
        DiskCache.shared = nil
        let cold = try tables(movie)
        DiskCache.shared = disk
        XCTAssertEqual(try tables(movie), cold)
        XCTAssertTrue(cold.values.contains { $0["plain"] == "\(Bingo.Value.number(15))" }, "\(cold)")
    }
}
