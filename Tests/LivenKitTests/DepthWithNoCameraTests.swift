import XCTest
import LivenEngine
@testable import LivenKit

/// A movie that holds a member in depth and states no camera is seen as it is under a bare `[camera]`: one path for
/// every member in depth, its surfaces settled by the depth buffer and its forms by their sheets, so adding `[camera]`
/// changes nothing and a neck never covers the face of the head it holds up.
final class DepthWithNoCameraTests: XCTestCase {
    var package: URL { URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent() }
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-no-camera-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    /// `text` with its `[camera]` table taken out, the header and every line under it to the next blank line.
    func withoutCamera(_ text: String) -> String {
        var out: [Substring] = []
        var skipping = false
        for line in text.split(separator: "\n", omittingEmptySubsequences: false) {
            if line.hasPrefix("[camera") { skipping = true; continue }
            if skipping, line.trimmingCharacters(in: .whitespaces).isEmpty { skipping = false }
            if !skipping { out.append(line) }
        }
        return out.joined(separator: "\n")
    }

    func load(_ text: String, in folder: URL, as name: String) throws -> Scene {
        let at = folder.appendingPathComponent(name)
        try Data(text.utf8).write(to: at)
        return try XCTUnwrap(try loadDrawing(scene: at) as? Scene)
    }

    func testEachDepthFixtureWithNoCameraIsItselfUnderABareOne() throws {
        let fixtures: [(folder: String, movie: String)] = [
            ("Tests/LivenKitTests/Fixtures/skeleton", "pose.liven"),
            ("Tests/LivenKitTests/Fixtures/skeleton", "turnaround.liven"),
            ("Tests/LivenKitTests/Fixtures/mesh", "egg.liven"),
            ("Tests/LivenKitTests/Fixtures/mesh", "turning.liven"),
        ]
        for (k, f) in fixtures.enumerated() {
            let folder = scratch.appendingPathComponent("f\(k)")
            try FileManager.default.copyItem(at: package.appendingPathComponent(f.folder), to: folder)
            let none = withoutCamera(try String(contentsOf: folder.appendingPathComponent(f.movie), encoding: .utf8))
            let bare = none + "\n[camera]\n"
            let a = try load(none, in: folder, as: "none.liven")
            let b = try load(bare, in: folder, as: "bare.liven")
            XCTAssertFalse(a.statesCamera, f.movie)
            XCTAssertTrue(a.hasCamera, "\(f.movie): a member in depth is seen by a camera")
            XCTAssertEqual(a.planeNotes, b.planeNotes, f.movie)
            let end = a.until
            for t in [0, end / 2, end] {
                let one = try LookBitmap(try a.image(at: t, scale: 1, ground: true))
                let two = try LookBitmap(try b.image(at: t, scale: 1, ground: true))
                XCTAssertTrue(LookComparison.compare(one, two).passes, "\(f.movie) at \(t): no camera differs from a bare one")
            }
        }
    }

    /// A flat movie with no member in depth is still flat: it states no camera and is seen by none.
    func testAFlatMovieIsSeenByNoCamera() throws {
        let s = try load("size = [200, 200]\n\n[[shape]]\nkind = \"disc\"\nat = [100, 100]\nsize = [40, 40]\n", in: scratch, as: "flat.liven")
        XCTAssertFalse(s.hasCamera)
        XCTAssertNil(s.camera(at: 0))
    }

    /// A head held in a part of a member in depth, the mesh fixture's egg with its eyes and mouth, on a neck limb that
    /// runs up into it from the shoulders: the face shows as it does with no neck at every heading the face is turned
    /// toward the viewer, with no camera stated, as under a bare one.
    func testANeckNeverCoversTheFaceOfTheHeadItHoldsUp() throws {
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
        let member = """
        [group.chest]
        joint = [0, 0, 0]

        [group.head]
        in = "chest"
        joint = [0, 120, 0]

        [[shape]]
        in = "chest"
        id = "neck"
        kind = "limb"
        from = "chest"
        to = "head"
        width = [70, 60]
        color = "bakelite"

        [[shape]]
        cast-member = "egg"
        id = "held"
        in = "head"
        size = 160
        """
        try Data(member.utf8).write(to: scratch.appendingPathComponent("props/bust.toml"))
        try FileManager.default.copyItem(at: package.appendingPathComponent("Tests/LivenKitTests/Fixtures/mesh/props/egg.toml"), to: scratch.appendingPathComponent("props/egg.toml"))
        // The same head with no neck under it.
        let bare = member.replacingOccurrences(of: "[[shape]]\nin = \"chest\"\nid = \"neck\"\nkind = \"limb\"\nfrom = \"chest\"\nto = \"head\"\nwidth = [70, 60]\ncolor = \"bakelite\"\n\n", with: "")
        XCTAssertNotEqual(bare, member)
        try Data(bare.utf8).write(to: scratch.appendingPathComponent("props/head.toml"))
        for heading in [-40, 0, 40] {
            func picture(_ name: String) throws -> CGImage {
                let s = try load("""
                size = [400, 400]

                [style]
                name = "neomod"

                [[shape]]
                cast-member = "\(name)"
                id = "b"
                at = [200, 280]
                turn = [0, \(heading), 0]
                """, in: scratch, as: "\(name)\(heading + 100).liven")
                XCTAssertFalse(s.statesCamera)
                return try s.image(at: 0, scale: 1, ground: true)
            }
            // The face, the head's whole width over the eye's height: the same with the neck as without it.
            let face = CGRect(x: 110, y: 120, width: 180, height: 70)
            let with = try picture("bust"), without = try picture("head")
            XCTAssertGreaterThan(darkPixels(with, in: face), 100, "heading \(heading): the eye is on the face")
            XCTAssertTrue(LookComparison.compare(try LookBitmap(with.cropping(to: face)!), try LookBitmap(without.cropping(to: face)!)).passes, "heading \(heading): the neck covers the face")
        }
    }

    func darkPixels(_ image: CGImage, in rect: CGRect) -> Int {
        let w = image.width, h = image.height
        var bytes = [UInt8](repeating: 0, count: w * h * 4)
        let context = CGContext(data: &bytes, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        var n = 0
        for y in max(0, Int(rect.minY))..<min(h, Int(rect.maxY.rounded(.up))) {
            for x in max(0, Int(rect.minX))..<min(w, Int(rect.maxX.rounded(.up))) {
                let i = (y * w + x) * 4
                if Int(bytes[i]) + Int(bytes[i + 1]) + Int(bytes[i + 2]) < 120 { n += 1 }
            }
        }
        return n
    }
}
