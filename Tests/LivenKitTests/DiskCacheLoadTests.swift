import XCTest
@testable import LivenEngine
@testable import LivenKit

/// A load whose occlusion is read from the cache on disk draws the picture a load with no cache draws, in a folder of
/// the test's own (`Fixtures/occlusion/`, the bowl ball).
final class DiskCacheLoadTests: XCTestCase {
    let movie = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/occlusion/bowl.liven")

    func picture() throws -> Data {
        let scene = try XCTUnwrap(try loadDrawing(scene: movie) as? Scene)
        let image = try scene.image(at: 0, scale: 1, ground: true)
        return Data(try LookBitmap(image).bytes)
    }

    func testALoadFromTheDiskCacheDrawsWhatOneWithoutDraws() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("liven-disk-load-\(UUID().uuidString)", isDirectory: true)
        let before = DiskCache.shared
        defer {
            DiskCache.shared = before
            SurfaceCache.shared.forgetOpens()
            try? FileManager.default.removeItem(at: root)
        }

        DiskCache.shared = nil
        SurfaceCache.shared.forgetOpens()
        let none = try picture()

        let disk = DiskCache(root: root, build: "test")
        DiskCache.shared = disk
        SurfaceCache.shared.forgetOpens()
        XCTAssertEqual(try picture(), none, "cast and written")
        disk.flush()
        let written = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil)?.allObjects.count ?? 0
        XCTAssertGreaterThan(written, 0)

        SurfaceCache.shared.forgetOpens()
        XCTAssertEqual(try picture(), none, "read from disk")
    }
}
