import XCTest
import CoreGraphics
import LivenEngine
@testable import LivenKit

/// A mesh extruded from a path: what it refuses, where it stands and how big it is drawn as it turns, a hole seen
/// through it, and a mark on its face that hides as its face turns away.
final class SlabTests: XCTestCase {
    /// A plate 200 by 120 with a square hole 60 across at its middle, 60 thick, standing in the part `body`.
    let plate = """
        [[shape]]
        in = "body"
        id = "slab"
        kind = "mesh"
        d = "M -100 -60 L 100 -60 L 100 60 L -100 60 Z M -30 -30 L 30 -30 L 30 30 L -30 30 Z"
        rule = "evenodd"
        thick = 60
        color = "#cc2222"
        lit = 1
        """

    /// The member: its part, then `shapes`.
    func member(_ shapes: String) -> String {
        "[group.body]\njoint = [0, 0, 0]\n\n" + shapes
    }

    /// A movie of the member used at `headings`, each turned about y, 300 px apart, under a camera facing the frame
    /// and a light from the viewer.
    func movie(_ headings: [Int], width: Int? = nil) -> String {
        let w = width ?? 300 * headings.count
        var text = "size = [\(w), 420]\nfps = 2\nend = 1\n\n[style]\nname = \"neomod\"\n\n[light]\nsky = \"#d9cdb4\"\nfrom = [0, 0, 1]\n\n[camera]\n"
        for (k, heading) in headings.enumerated() {
            let x = headings.count == 1 ? w / 2 : 150 + 300 * k
            text += "\n[[shape]]\ncast-member = \"slabbed\"\nid = \"at-\(heading)\"\nat = [\(x), 210]\nturn = [0, \(heading), 0]\n"
        }
        return text
    }

    func scene(_ movie: String, member: String) throws -> Scene {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("slab-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        try member.write(to: folder.appendingPathComponent("props/slabbed.toml"), atomically: true, encoding: .utf8)
        let url = folder.appendingPathComponent("slabbed.liven")
        try movie.write(to: url, atomically: true, encoding: .utf8)
        guard let s = try loadDrawing(scene: url) as? Scene else { throw LivenError("not a scene") }
        return s
    }

    func assertRefused(_ member: String, says words: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertThrowsError(try scene(movie([0]), member: member), file: file, line: line) { error in
            XCTAssertTrue("\(error)".contains(words), "\(error)", file: file, line: line)
        }
    }

    func testWhatASlabRefuses() {
        assertRefused(member(plate + "\nrings = [{ at = 0, size = [1, 1] }, { at = 1, size = [1, 1] }]"),
                      says: "a `mesh` is lofted from `rings` along an `axis` or extruded from a path `d` by `thick`, not both")
        assertRefused(member(plate.replacingOccurrences(of: "thick = 60\n", with: "")), says: "is extruded from `d`: give it `thick`")
        assertRefused(member(plate.replacingOccurrences(of: "thick = 60", with: "thick = 0")), says: "is the slab's whole thickness in px, more than 0")
        assertRefused(member(plate + "\npattern = { kind = \"stripes\", count = 4, color = \"cream\" }"),
                      says: "a `mesh` extruded from a path `d` takes no `pattern`; lay marks on its faces instead")
        assertRefused(member(plate + "\nside = \"sideways\""), says: "is the way the slab's front face looks, front, back, left, right, top or bottom, not `sideways`")
        assertRefused(member(plate + "\nat = [0, 0]"), says: "at` must be a list of 3 numbers")
        assertRefused(member(plate + "\nframe.at = \"[0, 0]\""), says: "so its `frame` takes color, opacity, z")
        assertRefused(member(plate + "\nsize = [10, 10]"), says: "a `mesh` is drawn by its surface where its part stands, and takes no `size`")
        // A loft takes none of a slab's keys.
        let egg = "[[shape]]\nin = \"body\"\nid = \"egg\"\nkind = \"mesh\"\naxis = [[0, 0, 0], [0, 100, 0]]\nrings = [{ at = 0, size = [40, 40] }, { at = 1, size = [40, 40] }]\n"
        assertRefused(member(egg + "thick = 10\n"), says: "`thick` stands a `mesh` extruded from a path `d`; one lofted from `rings` takes none")
        // A lock grows only from a loft.
        assertRefused(member(plate + "\n\n[[shape]]\nin = \"body\"\nkind = \"mesh\"\nover = \"slab\"\naddress = [0.5, 0]\naxis = [[0, 0, 0], [0, 20, 0]]\nrings = [{ at = 0, size = [5, 5] }, { at = 1, size = [5, 5] }]\n"),
                      says: "a mesh grows only from a mesh lofted from rings")
        // A mark lies on the front or the back face, never on the wall, and takes no address.
        let mark = "\n\n[[shape]]\nin = \"body\"\nover = \"slab\"\nkind = \"disc\"\nat = [60, 0]\nsize = [30, 30]\ncolor = \"#000000\"\n"
        assertRefused(member(plate + mark + "side = \"left\"\n"), says: "is `front` or `back`, the face of the slab the mark lies on: a mark on its wall is not offered")
        assertRefused(member(plate + mark + "address = [0.5, 0]\n"), says: "a mark on a mesh extruded from `d` lies on its front or back face, which its `side` names; it takes no `address`")
    }

    /// The slab's eight corners in the world at the use, as the scene stands it there.
    func corners(_ s: Scene, _ n: Int) throws -> [Point3] {
        let place = try XCTUnwrap(s.formPlaces[n])
        let part = try XCTUnwrap(s.skeleton(of: place.use, at: 0)).worlds[place.part]
        var out: [Point3] = []
        for x in [-100.0, 100] { for y in [-60.0, 60] { for z in [-30.0, 30] { out.append(part.moved(Point3(x, y, z))) } } }
        return out
    }

    func testASlabsBoxAndNearnessAtEightHeadings() throws {
        let headings = [0, 45, 90, 135, 180, 225, 270, 315]
        let s = try scene(movie(headings), member: member(plate))
        let lens = s.formLens(at: 0)
        var widths: [Int: Double] = [:]
        for heading in headings {
            guard case .group(let use)? = s.named["at-\(heading)"] else { return XCTFail("no use at \(heading)") }
            let n = try XCTUnwrap(s.actors.indices.first { s.formPlaces[$0]?.use == use && s.actors[$0].shape is MeshShape })
            let p = try XCTUnwrap(s.framePose(s.actors[n], 0)).0
            let drawn = try XCTUnwrap(s.formDrawn(n, p, at: 0, lens: lens), "heading \(heading)")
            // Its box and nearness are its eight corners', as the slab stands in its part.
            let seen = try corners(s, n).map { try XCTUnwrap(lens.seen($0)) }
            let x0 = seen.map(\.point.x).min()!, x1 = seen.map(\.point.x).max()!, y0 = seen.map(\.point.y).min()!, y1 = seen.map(\.point.y).max()!
            XCTAssertEqual(drawn.w, x1 - x0, accuracy: 1e-6, "heading \(heading): its width")
            XCTAssertEqual(drawn.h, y1 - y0, accuracy: 1e-6, "heading \(heading): its height")
            XCTAssertEqual(drawn.near, seen.map(\.w).min()!, accuracy: 1e-6, "heading \(heading): its nearness")
            widths[heading] = drawn.w
        }
        // Face on it is its path's width across, and edge on about its thickness: 200 to 60, less what perspective
        // shows of a face edge on.
        let ratio = try XCTUnwrap(widths[0]) / XCTUnwrap(widths[90])
        XCTAssertTrue((2.2 ... 3.6).contains(ratio), "face on against edge on: \(ratio)")
    }

    func pixel(_ b: LookBitmap, _ p: CGPoint) -> (Int, Int, Int) {
        let i = (Int(p.y) * b.width + Int(p.x)) * 4
        return (Int(b.bytes[i]), Int(b.bytes[i + 1]), Int(b.bytes[i + 2]))
    }

    func testAHoleIsSeenThrough() throws {
        let s = try scene(movie([0], width: 600), member: member(plate))
        let b = try LookBitmap(try s.image(at: 0, scale: 1, ground: true))
        func red(_ p: CGPoint) -> Bool { let (r, g, bl) = pixel(b, p); return r > 150 && g < 90 && bl < 90 }
        XCTAssertFalse(red(CGPoint(x: 300, y: 210)), "the hole's middle shows what is behind the slab")
        XCTAssertTrue(red(CGPoint(x: 300 + 65, y: 210)), "the plate beside the hole is the slab")
        XCTAssertTrue(red(CGPoint(x: 300, y: 210 - 45)), "the plate over the hole is the slab")
    }

    /// Where a mark's middle lies on the picture for the use at `heading`: on the front face, or the back.
    func markMiddle(_ s: Scene, heading: Int, back: Bool) throws -> CGPoint {
        guard case .group(let use)? = s.named["at-\(heading)"] else { throw LivenError("no use at \(heading)") }
        let n = try XCTUnwrap(s.actors.indices.first { s.formPlaces[$0]?.use == use && s.actors[$0].shape is MeshShape })
        let place = try XCTUnwrap(s.formPlaces[n])
        let part = try XCTUnwrap(s.skeleton(of: place.use, at: 0)).worlds[place.part]
        return try XCTUnwrap(s.formLens(at: 0).seen(part.moved(back ? Point3(-60, 0, -30) : Point3(60, 0, 30)))).point
    }

    func testAMarkOnAFaceHidesAsItsFaceTurnsAway() throws {
        let front = "\n\n[[shape]]\nin = \"body\"\nid = \"lamp\"\nover = \"slab\"\nkind = \"disc\"\nat = [60, 0]\nsize = [30, 30]\ncolor = \"#000000\"\n"
        // The back mark is written at the other end of the path, so turned about it stands where the front one did not.
        let back = front.replacingOccurrences(of: "\"lamp\"", with: "\"tail\"").replacingOccurrences(of: "[60, 0]", with: "[-60, 0]") + "side = \"back\"\n"
        let headings = [0, 45, 135, 180, 225, 315]
        let s = try scene(movie(headings), member: member(plate + front + back))
        let b = try LookBitmap(try s.image(at: 0, scale: 1, ground: true))
        func dark(_ p: CGPoint) -> Bool { let (r, g, bl) = pixel(b, p); return r + g + bl < 3 * 64 }
        for heading in [0, 45, 315] {
            XCTAssertTrue(dark(try markMiddle(s, heading: heading, back: false)), "heading \(heading): the front mark shows")
        }
        for heading in [135, 180, 225] {
            XCTAssertFalse(dark(try markMiddle(s, heading: heading, back: false)), "heading \(heading): the front mark is hidden")
            XCTAssertTrue(dark(try markMiddle(s, heading: heading, back: true)), "heading \(heading): the back mark shows")
        }
        for heading in [0, 45, 315] {
            XCTAssertFalse(dark(try markMiddle(s, heading: heading, back: true)), "heading \(heading): the back mark is hidden")
        }
        // The slab drawn again to mark where its art may be painted lands on the depth it wrote: with nothing over
        // its marks, marking them changes no pixel inside the slab's outline.
        let moved = try ArtHostTests.markMoves(try s.plan(at: 0, scale: 1, ground: true))
        XCTAssertGreaterThan(moved.art, 0)
        XCTAssertEqual(moved.pixels, 0, "pixels the mark changes on a slab's faces")
    }

    func testASlabStandsInItsPartByAtAndSide() throws {
        // Turned to face right and moved, its front face's middle is where `at` and `side` put it.
        let turned = plate + "\nat = [10, 20, 30]\nside = \"right\""
        let s = try scene(movie([0]), member: member(turned))
        let n = try XCTUnwrap(s.actors.indices.first { s.actors[$0].shape is MeshShape })
        let shape = try XCTUnwrap(s.actors[n].shape as? MeshShape)
        let place = try XCTUnwrap(shape.place)
        let middle = place.moved(Point3(0, 0, 30))
        XCTAssertEqual(middle.x, 40, accuracy: 1e-9, "the front face stands its half thickness to the right of `at`")
        XCTAssertEqual(middle.y, 20, accuracy: 1e-9)
        XCTAssertEqual(middle.z, 30, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(shape.thick), 60)
        XCTAssertNil(shape.loft)
    }
}
