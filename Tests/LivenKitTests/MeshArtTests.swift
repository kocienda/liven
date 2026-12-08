import XCTest
import CoreGraphics
import LivenEngine
@testable import LivenKit

/// Flat art laid on a mesh by its address: it turns with the surface, narrows toward its edge, and is hidden where
/// the surface turns it away, under the flat camera and under a camera.
final class MeshArtTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-mesh-art-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func scene(_ text: String, member: String) throws -> Scene {
        try Data(member.utf8).write(to: scratch.appendingPathComponent("props/egg-head.toml"))
        let at = scratch.appendingPathComponent("s.liven")
        try Data(text.utf8).write(to: at)
        let drawing = try loadDrawing(scene: at)
        return try XCTUnwrap(drawing as? Scene)
    }

    func assertRefused(_ member: String, says words: String, line: UInt = #line) {
        do {
            _ = try scene(movie(), member: member)
            XCTFail("not refused, wanting \(words)", line: line)
        } catch {
            XCTAssertTrue("\(error)".contains(words), "refused with: \(error), wanting \(words)", line: line)
        }
    }

    /// A movie of one use of the egg head at the frame's middle on a white ground, under a camera straight in front of
    /// it or none.
    func movie(camera: Bool = false) -> String {
        """
        size = [400, 400]
        end = 1

        [style.ground]
        color = "#ffffff"

        \(camera ? "[camera]\nat = [200, 200, 800]\nlook = [200, 200, 0]\nlens = 50\n" : "")
        [[shape]]
        cast-member = "egg-head"
        id = "f"
        at = [200, 200]
        """
    }

    /// An egg, green all over, its part turned by `turn` about y, and whatever `more` lays on it.
    func member(turn: String = "turn = [0, 0, 0]", more: String) -> String {
        """
        about = "An egg in depth."

        [group.body]
        joint = [0, 0, 0]
        \(turn)

        [[shape]]
        in = "body"
        id = "egg"
        kind = "mesh"
        axis = [[0, -80, 0], [0, 80, 0]]
        rings = [{ at = 0, size = [0, 0] }, { at = 0.5, size = [100, 120] }, { at = 1, size = [0, 0] }]
        color = "#00ff00"
        lit = 1
        \(more)
        """
    }

    /// A black disc `across` px wide laid on the egg at `address`.
    func eye(_ address: String = "[0.6, 0]", across: Double = 20, more: String = "") -> String {
        "\n[[shape]]\nin = \"body\"\nid = \"eye\"\nkind = \"disc\"\nover = \"egg\"\naddress = \(address)\nat = [0, 0]\nsize = [\(across), \(across)]\ncolor = \"#000000\"\n\(more)"
    }

    func head(_ heading: Double, camera: Bool = false) throws -> Scene {
        try scene(movie(camera: camera), member: member(turn: "turn = [0, \(heading), 0]", more: eye()))
    }

    /// The frame's pixels, `(r, g, b)` by row.
    func pixels(_ d: Drawing, at t: Double = 0) throws -> (width: Int, at: (Int, Int) -> (Int, Int, Int)) {
        let image = try d.image(at: t, panels: [])
        var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
        let context = try XCTUnwrap(CGContext(data: &bytes, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
                                              space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        let w = image.width
        return (w, { x, y in let i = (y * w + x) * 4; return (Int(bytes[i]), Int(bytes[i + 1]), Int(bytes[i + 2])) })
    }

    /// The egg's loft, and where an address on it lies on the picture.
    func seen(_ s: Scene, _ address: SurfaceAddress) throws -> CGPoint {
        let egg = try XCTUnwrap(s.actors.indices.first { s.actors[$0].shape is MeshShape })
        let place = try XCTUnwrap(s.formPlaces[egg])
        let part = try XCTUnwrap(s.skeleton(of: place.use, at: 0)).worlds[place.part]
        let loft = try XCTUnwrap(try XCTUnwrap(s.actors[egg].shape as? MeshShape).loft)
        return try XCTUnwrap(s.formLens(at: 0).seen(part.moved(loft.point(at: address)))).point
    }

    func isBlack(_ p: (Int, Int, Int)) -> Bool { p.1 < 128 }

    /// The black run across row `y` through column `x`: its first and last column.
    func run(_ s: Scene, through at: CGPoint) throws -> (Int, Int)? {
        let px = try pixels(s)
        let x = Int(at.x), y = Int(at.y)
        guard isBlack(px.at(x, y)) else { return nil }
        var first = x, last = x
        while first > 0, isBlack(px.at(first - 1, y)) { first -= 1 }
        while last + 1 < px.width, isBlack(px.at(last + 1, y)) { last += 1 }
        return (first, last)
    }

    /// The black pixels joined to `at`, the egg's green all round them.
    func blackPatch(_ s: Scene, from at: CGPoint) throws -> Int {
        let px = try pixels(s)
        var seen = Set<Int>(), todo = [(Int(at.x), Int(at.y))]
        while let (x, y) = todo.popLast() {
            guard x >= 0, y >= 0, x < px.width, y < px.width, !seen.contains(y * px.width + x), isBlack(px.at(x, y)) else { continue }
            seen.insert(y * px.width + x)
            todo += [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]
        }
        return seen.count
    }

    func testAnEyeOnTheFrontShowsAtZeroAndIsHiddenAtOneEighty() throws {
        for camera in [false, true] {
            let front = try head(0, camera: camera)
            let at = try seen(front, SurfaceAddress(0.6, 0))
            let p = try pixels(front).at(Int(at.x), Int(at.y))
            XCTAssertTrue(p.0 < 40 && p.1 < 40 && p.2 < 40, "camera \(camera): the eye at heading 0 is \(p)")
            let back = try head(180, camera: camera)
            let behind = try seen(back, SurfaceAddress(0.6, 0))
            let q = try pixels(back).at(Int(behind.x), Int(behind.y))
            XCTAssertTrue(q.1 > 200 && q.0 < 60, "camera \(camera): behind the egg at heading 180 is \(q)")
        }
    }

    func testAnEyeNarrowsAsTheHeadTurns() throws {
        for camera in [false, true] {
            let ahead = try head(0, camera: camera), turned = try head(70, camera: camera)
            let a = try XCTUnwrap(try run(ahead, through: try seen(ahead, SurfaceAddress(0.6, 0))), "camera \(camera): no eye at heading 0")
            let b = try XCTUnwrap(try run(turned, through: try seen(turned, SurfaceAddress(0.6, 0))), "camera \(camera): no eye at heading 70")
            XCTAssertLessThan(b.1 - b.0, a.1 - a.0, "camera \(camera): the eye at 70 is \(b), at 0 \(a)")
            let middleAhead = Double(a.0 + a.1) / 2, middleTurned = Double(b.0 + b.1) / 2
            XCTAssertGreaterThan(abs(middleTurned - 200), abs(middleAhead - 200) + 20, "camera \(camera): the eye's middle at 70 is \(middleTurned), at 0 \(middleAhead)")
        }
    }

    func testAnEyeOnACurveLosesNoPixel() throws {
        // Under an orthographic camera, the flat lens's own projection.
        let s = try scene(movie() + "\n[camera]\nkind = \"orthographic\"\n", member: member(turn: "turn = [0, 70, 0]", more: eye()))
        let egg = try XCTUnwrap(s.actors.indices.first { s.actors[$0].shape is MeshShape })
        let loft = try XCTUnwrap(try XCTUnwrap(s.actors[egg].shape as? MeshShape).loft)
        let place = try XCTUnwrap(s.formPlaces[egg])
        let part = try XCTUnwrap(s.skeleton(of: place.use, at: 0)).worlds[place.part]
        // The disc's rim carried onto the surface by the surface's own lengths at the address, stood off it by the
        // art's lift as the art is, and onto the picture.
        let address = SurfaceAddress(0.6, 0)
        let ways = loft.tangents(at: address)
        let rim = try (0 ..< 720).map { k -> CGPoint in
            let a = Double(k) / 720 * 2 * Double.pi
            let x = 10 * cos(a), y = 10 * sin(a)
            let (p, normal) = loft.pointAndNormal(at: SurfaceAddress(address.along - y / ways.perShare, address.around + x / ways.perDegree))
            return try XCTUnwrap(s.formLens(at: 0).seen(part.moved(Point3(p + SurfaceArt.lift * normal)))).point
        }
        let outline = CGMutablePath()
        outline.addLines(between: rim)
        outline.closeSubpath()
        /// How far a point stands from the rim.
        func off(_ q: CGPoint) -> Double {
            zip(rim, rim.dropFirst() + [rim[0]]).map { a, b in
                let d = CGPoint(x: b.x - a.x, y: b.y - a.y), l = max(1e-12, d.x * d.x + d.y * d.y)
                let u = max(0, min(1, ((q.x - a.x) * d.x + (q.y - a.y) * d.y) / l))
                return hypot(q.x - a.x - u * d.x, q.y - a.y - u * d.y)
            }.min()!
        }
        // Where the cut lost a piece, a pixel well inside the outline shows the surface, and where it strayed, a pixel
        // well outside shows the eye. The rim's own pixels, within half a px of it, are the painter's rasterization.
        let px = try pixels(s)
        let box = outline.boundingBoxOfPath.insetBy(dx: -3, dy: -3)
        var inside = 0, lost: [CGPoint] = [], strayed: [CGPoint] = []
        for y in Int(box.minY) ... Int(box.maxY) {
            for x in Int(box.minX) ... Int(box.maxX) {
                let q = CGPoint(x: Double(x) + 0.5, y: Double(y) + 0.5), within = outline.contains(q), black = isBlack(px.at(x, y))
                if within { inside += 1 }
                guard off(q) > 0.5 else { continue }
                if within, !black { lost.append(q) }
                if !within, black { strayed.append(q) }
            }
        }
        XCTAssertGreaterThan(inside, 50, "the eye's outline encloses \(inside) pixels")
        XCTAssertEqual(lost, [], "pixels inside the eye's outline that show no eye")
        XCTAssertEqual(strayed, [], "pixels outside the eye's outline that show the eye")
    }

    func testWhatAMarkOverAMeshIsRefused() {
        assertRefused(member(more: eye(more: "side = \"front\"\n")), says: "a mark over a mesh is flat art laid on its surface at its `address`, and takes no `side`")
        assertRefused(member(more: eye().replacingOccurrences(of: "address = [0.6, 0]\n", with: "")), says: "lies on a mesh: give it `address = [along, around]`")
        assertRefused(member(more: eye(more: "stroke = \"#ffffff\"\ndraw = { at = 0, dur = 0.5 }\n")), says: "a stroke over a mesh is lifted onto it whole, and takes no `draw`")
        assertRefused(member(more: eye(more: "toned = 1\n")), says: "is true or false")
        assertRefused(member(more: eye("[2, 0]")), says: "is `[along, around]`")
        let gradient = eye().replacingOccurrences(of: "color = \"#000000\"", with: "color = { from = \"#000000\", to = \"#ffffff\" }")
        assertRefused(member(more: gradient), says: "a mark over a mesh is flat art in one color, and takes no gradient")
        let ball = "\n[[shape]]\nin = \"body\"\nid = \"nose\"\nkind = \"ball\"\nat = [0, 0, 70]\nradius = 20\n"
        let onBall = "\n[[shape]]\nin = \"body\"\nkind = \"disc\"\nover = \"nose\"\naddress = [0.5, 0]\nat = [0, 0]\nsize = [10, 10]\n"
        assertRefused(member(more: ball + onBall), says: "an `address` places art on a mesh")
    }

    func testArtThatRestsIsLiftedOnce() throws {
        let s = try scene(movie(), member: member(turn: "frame.turn = \"= [0, t * 180, 0]\"", more: eye()))
        _ = try s.image(at: 0, panels: [])
        let made = SurfaceCache.shared.made
        for k in 1 ..< 20 { _ = try s.image(at: Double(k) / 20, panels: []) }
        XCTAssertEqual(SurfaceCache.shared.made, made, "a turning egg and its eye are lofted and lifted once")
    }
}
