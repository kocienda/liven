import XCTest
import CoreGraphics
import LivenEngine
@testable import LivenKit

/// Art over a mesh takes a `stroke`, `toned = true` and a written `scale`: a stroke is cut flat at the art's scale and
/// lifted as a fill is, toned art takes the mesh's two tones, and a written `scale` places the art as `frame.scale`
/// does.
final class MeshArtPaintTests: XCTestCase {
    /// An egg with `art` laid on it: one or more `[[shape]]` tables over `egg`.
    func member(_ art: String, egg: String = "cream") -> String {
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
        color = "\(egg)"
        lit = 0.55
        \(art)
        """
    }

    /// The member used at eight headings, 45° apart, 300 px apart, under a camera facing the frame.
    let movie: String = {
        var text = "size = [2400, 420]\nfps = 2\nend = 1\n\n[style]\nname = \"neomod\"\n\n[light]\nsky = \"#d9cdb4\"\nfrom = [-1, 0.3, 0.4]\n\n[camera]\n"
        for (k, heading) in [0, 45, 90, 135, 180, 225, 270, 315].enumerated() {
            text += "\n[[shape]]\ncast-member = \"egged\"\nid = \"at-\(heading)\"\nat = [\(150 + 300 * k), 210]\nturn = [0, \(heading), 0]\n"
        }
        return text
    }()

    func draw(member text: String) throws -> LookBitmap {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("mesh-art-paint-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        try text.write(to: folder.appendingPathComponent("props/egged.toml"), atomically: true, encoding: .utf8)
        let url = folder.appendingPathComponent("egged.liven")
        try movie.write(to: url, atomically: true, encoding: .utf8)
        guard let s = try loadDrawing(scene: url) as? Scene else { throw LivenError("not a scene") }
        return try LookBitmap(try s.image(at: 0, scale: 1, ground: true))
    }

    func pixel(_ b: LookBitmap, _ x: Int, _ y: Int) -> (Int, Int, Int) {
        let i = (y * b.width + x) * 4
        return (Int(b.bytes[i]), Int(b.bytes[i + 1]), Int(b.bytes[i + 2]))
    }

    /// The red pixels of each heading's cell: their count and their span across.
    func reds(_ b: LookBitmap) -> [(count: Int, width: Int)] {
        var count = [Int](repeating: 0, count: 8), lo = [Int](repeating: Int.max, count: 8), hi = [Int](repeating: Int.min, count: 8)
        for y in 0..<b.height {
            for x in 0..<b.width {
                let (r, g, bl) = pixel(b, x, y)
                guard r > 200, g < 80, bl < 80 else { continue }
                let k = min(x / 300, 7)
                count[k] += 1
                lo[k] = min(lo[k], x)
                hi[k] = max(hi[k], x)
            }
        }
        return (0..<8).map { (count[$0], count[$0] > 0 ? hi[$0] - lo[$0] + 1 : 0) }
    }

    func testAStrokedArcNarrowsAtNinetyAndIsHiddenAtOneEighty() throws {
        let arc = """

        [[shape]]
        in = "head"
        id = "smile"
        kind = "path"
        over = "egg"
        address = [0.4, 0]
        box = [60, 20]
        at = [0, 0]
        size = [60, 20]
        d = "M 0 0 Q 30 30 60 0"
        fill = false
        stroke = "#ff0000"
        stroke_width = 5
        """
        let seen = reds(try draw(member: member(arc)))
        XCTAssertGreaterThan(seen[0].count, 100, "the stroke shows facing the viewer")
        XCTAssertGreaterThan(seen[0].width, 50, "the arc is its width across facing the viewer")
        XCTAssertLessThan(seen[2].width, seen[0].width / 2, "the arc narrows turned 90°: \(seen[2].width) against \(seen[0].width)")
        XCTAssertEqual(seen[4].count, 0, "the stroke is hidden facing away")
    }

    func testATonedPatchOfTheMeshColorIsInvisible() throws {
        let patch = """

        [[shape]]
        in = "head"
        id = "patch"
        kind = "rect"
        over = "egg"
        address = [0.5, 60]
        at = [0, 0]
        size = [90, 60]
        color = "cream"
        toned = true
        """
        let bare = try draw(member: member(""))
        let patched = try draw(member: member(patch))
        // A patch left untoned shows on the shade side; toned, it is the egg's two tones and is not seen.
        let untoned = try draw(member: member(patch.replacingOccurrences(of: "toned = true", with: "")))
        var where_: [String] = []
        func differing(_ a: LookBitmap, _ b: LookBitmap, noting: Bool = false) -> [Int] {
            var out = [Int](repeating: 0, count: 8)
            for y in 0..<a.height {
                for x in 0..<a.width {
                    let (r0, g0, b0) = pixel(a, x, y), (r1, g1, b1) = pixel(b, x, y)
                    if max(abs(r0 - r1), abs(g0 - g1), abs(b0 - b1)) > 24 {
                        out[min(x / 300, 7)] += 1
                        if noting, where_.count < 12 { where_.append("(\(x), \(y)) \(r0),\(g0),\(b0) against \(r1),\(g1),\(b1)") }
                    }
                }
            }
            return out
        }
        let shown = differing(bare, untoned).reduce(0, +)
        XCTAssertGreaterThan(shown, 200, "an untoned patch shows where the egg is shaded")
        // Toned, at most a line a pixel wide where its edge crosses the egg's rim or its step, the art standing a
        // quarter px off the surface: never more than the patch is tall, nor a tenth of what the untoned one shows.
        let toned = differing(bare, patched, noting: true)
        XCTAssertTrue(toned.allSatisfy { $0 <= 80 }, "a toned patch in the egg's color shows: \(toned) at \(where_)")
        XCTAssertLessThan(toned.reduce(0, +) * 10, shown, "a toned patch shows a tenth as much as an untoned one: \(toned) against \(shown)")
    }

    func testAWrittenScaleIsTheFrameScale() throws {
        func flag(_ scale: String) -> String {
            """

            [[shape]]
            in = "head"
            id = "flag"
            kind = "path"
            over = "egg"
            address = [0.5, 0]
            box = [60, 40]
            at = [10, 0]
            size = [60, 40]
            d = "M 0 0 L 60 0 L 0 40 Z"
            color = "#ff0000"
            \(scale)
            """
        }
        let written = try draw(member: member(flag("scale = [-1, 1]")))
        let framed = try draw(member: member(flag("frame.scale = \"= [-1, 1]\"")))
        let plain = try draw(member: member(flag("")))
        XCTAssertEqual(written.bytes, framed.bytes, "a written scale draws as the same scale by formula")
        XCTAssertNotEqual(written.bytes, plain.bytes, "the flip is seen")
    }
}
