import XCTest
import CoreGraphics
import LivenEngine
@testable import LivenKit

/// Art over a mesh takes `clip` and `op` among art at its own address: the outlines are combined in their flat plane
/// before the surface lifts them, and art at another address is refused.
final class MeshArtCombineTests: XCTestCase {
    /// An egg with one eye on its front: the eye an `op = "intersect"` of two hidden discs, painted `eye`, and an iris
    /// larger than it, painted `iris` and clipped to it.
    func member(eye: String, iris: String, irisAddress: String = "[0.6, 0]") -> String {
        """
        [group.head]
        joint = [0, 0, 0]

        [[shape]]
        in = "head"
        id = "egg"
        kind = "mesh"
        axis = [[0, -110, 0], [0, 110, 0]]
        rings = [
          { at = 0, size = [0, 0] },
          { at = 0.15, size = [150, 140] },
          { at = 0.45, size = [180, 170] },
          { at = 0.75, size = [150, 140] },
          { at = 1, size = [0, 0] },
        ]
        color = "cream"

        [[shape]]
        in = "head"
        id = "lid-a"
        kind = "disc"
        over = "egg"
        address = [0.6, 0]
        at = [-8, 0]
        size = [40, 40]
        color = "black"
        opacity = 0

        [[shape]]
        in = "head"
        id = "lid-b"
        kind = "disc"
        over = "egg"
        address = [0.6, 0]
        at = [8, 0]
        size = [40, 40]
        color = "black"
        opacity = 0

        [[shape]]
        in = "head"
        id = "eye"
        kind = "path"
        op = "intersect"
        of = ["lid-a", "lid-b"]
        over = "egg"
        address = [0.6, 0]
        color = "\(eye)"

        [[shape]]
        in = "head"
        id = "iris"
        kind = "disc"
        over = "egg"
        address = \(irisAddress)
        at = [0, 8]
        size = [30, 30]
        color = "\(iris)"
        clip = "eye"
        """
    }

    /// The member used at eight headings under a camera facing the frame.
    let movie: String = {
        var text = "size = [2400, 420]\nfps = 2\nend = 1\n\n[style]\nname = \"neomod\"\n\n[light]\nsky = \"#d9cdb4\"\nfrom = [-1, 0.3, 0.4]\n\n[camera]\n"
        for (k, heading) in [0, 45, 90, 135, 180, 225, 270, 315].enumerated() {
            text += "\n[[shape]]\ncast-member = \"eyed\"\nid = \"at-\(heading)\"\nat = [\(150 + 300 * k), 210]\nturn = [0, \(heading), 0]\n"
        }
        return text
    }()

    func draw(member text: String) throws -> LookBitmap {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("mesh-art-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        try text.write(to: folder.appendingPathComponent("props/eyed.toml"), atomically: true, encoding: .utf8)
        let url = folder.appendingPathComponent("eyed.liven")
        try movie.write(to: url, atomically: true, encoding: .utf8)
        guard let s = try loadDrawing(scene: url) as? Scene else { throw LivenError("not a scene") }
        return try LookBitmap(try s.image(at: 0, scale: 1, ground: true))
    }

    func testAnIrisClippedToAnEyeBuiltByOpShowsNothingOutsideTheEye() throws {
        let clipped = try draw(member: member(eye: "#ffffff", iris: "#ff0000"))
        let eyeAlone = try draw(member: member(eye: "#00ff00", iris: "#00000000"))
        XCTAssertEqual(clipped.width, eyeAlone.width)
        func pixel(_ b: LookBitmap, _ x: Int, _ y: Int) -> (Int, Int, Int) {
            let i = (y * b.width + x) * 4
            return (Int(b.bytes[i]), Int(b.bytes[i + 1]), Int(b.bytes[i + 2]))
        }
        func red(_ x: Int, _ y: Int) -> Bool { let (r, g, b) = pixel(clipped, x, y); return r > 200 && g < 80 && b < 80 }
        func green(_ x: Int, _ y: Int) -> Bool { let (r, g, b) = pixel(eyeAlone, x, y); return g > 120 && r < 160 && b < 160 }
        var shown = [Int](repeating: 0, count: 8), outside: [String] = []
        for y in 1..<(clipped.height - 1) {
            for x in 1..<(clipped.width - 1) where red(x, y) {
                shown[min(x / 300, 7)] += 1
                // Within a pixel of where the eye is drawn, its edge smoothed either way.
                let near = (-1...1).contains { dy in (-1...1).contains { dx in green(x + dx, y + dy) } }
                if !near, outside.count < 5 { outside.append("(\(x), \(y))") }
            }
        }
        XCTAssertEqual(outside, [], "iris pixels outside the eye")
        XCTAssertGreaterThan(shown[0], 50, "the iris shows facing the viewer")
        XCTAssertEqual(shown[4], 0, "the iris is hidden facing away")
    }

    func testArtAtAnotherAddressIsNotClippedByIt() throws {
        XCTAssertThrowsError(try draw(member: member(eye: "#ffffff", iris: "#ff0000", irisAddress: "[0.5, 0]"))) { error in
            XCTAssertTrue("\(error)".contains("same `address`"), "\(error)")
        }
    }
}
