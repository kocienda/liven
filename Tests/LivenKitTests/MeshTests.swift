import XCTest
import CoreGraphics
import LivenEngine
@testable import LivenKit

/// The `mesh` kind: a surface lofted from rings in a part of a member in depth, drawn at its true place with its
/// depth written as it paints, in two tones stepped by the light, under the flat camera and under a camera.
final class MeshTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-mesh-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func scene(_ text: String, props: [String: String]) throws -> Scene {
        for (member, body) in props {
            try Data(body.utf8).write(to: scratch.appendingPathComponent("props/\(member).toml"))
        }
        let at = scratch.appendingPathComponent("s.liven")
        try Data(text.utf8).write(to: at)
        let drawing = try loadDrawing(scene: at)
        return try XCTUnwrap(drawing as? Scene)
    }

    func assertRefused(_ text: String, props: [String: String], says words: String, line: UInt = #line) {
        do {
            _ = try scene(text, props: props)
            XCTFail("not refused, wanting \(words)", line: line)
        } catch {
            XCTAssertTrue("\(error)".contains(words), "refused with: \(error), wanting \(words)", line: line)
        }
    }

    /// The color at a pixel of a frame, `(r, g, b)`.
    func pixel(_ d: Drawing, _ x: Int, _ y: Int, at t: Double = 0) throws -> (UInt8, UInt8, UInt8) {
        let image = try d.image(at: t, panels: [])
        var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
        let context = try XCTUnwrap(CGContext(data: &bytes, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
                                              space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        let i = (y * image.width + x) * 4
        return (bytes[i], bytes[i + 1], bytes[i + 2])
    }

    /// A camera straight in front of the frame's middle, far enough back to see it.
    let camera = """
    [camera]
    at = [200, 200, 800]
    look = [200, 200, 0]
    lens = 50

    """

    func light(_ from: String, amount: Double? = nil) -> String {
        "\n[light]\nsky = \"#b9dfea\"\nfrom = \(from)\n" + (amount.map { "amount = \($0)\n" } ?? "")
    }

    /// A movie of one use of `member` at the frame's middle.
    func movie(_ member: String = "solid", camera: Bool = false, more: String = "") -> String {
        """
        size = [400, 400]
        end = 1
        \(camera ? self.camera : "")
        [[shape]]
        cast-member = "\(member)"
        id = "f"
        at = [200, 200]
        \(more)
        """
    }

    /// Rings along a circle of `radius`: nine stations, each as wide and deep as the circle is across at its height.
    func sphereRings(_ radius: Double) -> String {
        let rings = (0...8).map { k -> String in
            let size = 2 * radius * sin(Double.pi * Double(k) / 8)
            return "{ at = \(Double(k) / 8), size = [\(size), \(size)] }"
        }
        return "rings = [\n" + rings.joined(separator: ",\n") + "\n]"
    }

    /// A member in depth of one part holding a mesh written by `mesh` and whatever `more` adds, the part turned by
    /// `heading` about y.
    func member(heading: Double = 0, mesh: String, more: String = "") -> String {
        """
        about = "A mesh in depth."

        [group.body]
        joint = [0, 0, 0]
        turn = [0, \(heading), 0]

        [[shape]]
        in = "body"
        id = "egg"
        kind = "mesh"
        \(mesh)
        \(more)
        """
    }

    /// A sphere of radius 80 about the part's joint, lofted from rings along a circle.
    var sphere: String {
        "axis = [[0, -80, 0], [0, 80, 0]]\n" + sphereRings(80) + "\nsteps = 8\naround = 64"
    }

    /// The first column on the center row, from `from` rightward, where blue outweighs red: from inside the sphere,
    /// which under the camera is about 61 px in radius, so the sky's blue is not read.
    func split(_ s: Scene, from: Int = 160, to: Int = 240) throws -> Int? {
        for x in from...to {
            let p = try pixel(s, x, 200)
            if p.2 > p.0 { return x }
        }
        return nil
    }

    // MARK: Refusals

    func testAMeshOutsideAPartInDepthIsRefused() {
        assertRefused("size = [400, 400]\n\n[[shape]]\nkind = \"mesh\"\n" + sphere + "\n", props: [:],
                      says: "a `mesh` in depth stands in a part of a cast member whose joints give three numbers")
    }

    func testWhatAMeshIsRefused() {
        let cases: [(String, String)] = [
            (sphere + "\nstroke = \"red\"", "takes no `stroke`"),
            (sphere + "\nat = [0, 0]", "takes no `at`"),
            (sphere + "\nclip = \"x\"", "takes no `clip`"),
            (sphere + "\nframe.radius = \"= 2\"", "its `frame` takes color, opacity, z"),
            (sphere + "\nlit = 2", "from 0 to 1"),
            (sphere + "\ncolor = { from = \"#000000\", to = \"#ffffff\" }", "takes no gradient"),
            (sphere + "\nfill = false", "which is always filled"),
            (sphere.replacingOccurrences(of: "around = 64", with: "around = 7.5"), "is a whole number"),
            (sphere.replacingOccurrences(of: "around = 64", with: "around = 300"), "around must be from 8 to 256"),
            (sphere.replacingOccurrences(of: "steps = 8", with: "steps = 0"), "steps must be from 1 to 64"),
            (sphereRings(80) + "\n", "needs `axis`"),
            ("axis = [[0, 0, 0], [0, 1, 0]]\n", "needs `rings`"),
            ("axis = [[0, 0, 0]]\n" + sphereRings(80), "2 or more axis points"),
            ("axis = [[0, 0, 0], [0, 0, 0]]\n" + sphereRings(80), "axis has no length"),
            ("axis = [[0, 0], [0, 1, 0]]\n" + sphereRings(80), "is a point of three numbers"),
            ("axis = [[0, 0, 0], [0, 1, 0]]\nrings = [{ at = 0, size = [1, 1] }]", "2 or more rings"),
            ("axis = [[0, 0, 0], [0, 1, 0]]\nrings = [{ at = 0.1, size = [1, 1] }, { at = 1, size = [1, 1] }]", "first ring must stand at 0"),
            ("axis = [[0, 0, 0], [0, 1, 0]]\nrings = [{ at = 0, size = [1, 1] }, { at = 0.5, size = [1, 1] }]", "last ring must stand at 1"),
            ("axis = [[0, 0, 0], [0, 1, 0]]\nrings = [{ at = 0, size = [1, 1] }, { at = 0, size = [1, 1] }, { at = 1, size = [1, 1] }]", "increasing shares"),
            ("axis = [[0, 0, 0], [0, 1, 0]]\nrings = [{ at = 0, size = [-1, 1] }, { at = 1, size = [1, 1] }]", "negative size"),
            ("axis = [[0, 0, 0], [0, 1, 0]]\nrings = [{ at = 0, radii = [1, -1, 1] }, { at = 1, size = [1, 1] }]", "negative radius"),
            ("axis = [[0, 0, 0], [0, 1, 0]]\nrings = [{ at = 0, radii = [1, 1] }, { at = 1, size = [1, 1] }]", "3 or more radii"),
            ("axis = [[0, 0, 0], [0, 1, 0]]\nrings = [{ at = 0 }, { at = 1, size = [1, 1] }]", "needs `size = [w, d]` or `radii"),
            ("axis = [[0, 0, 0], [0, 1, 0]]\nrings = [{ at = 0, size = [1, 1], radii = [1, 1, 1] }, { at = 1, size = [1, 1] }]", "not both"),
            ("axis = [[0, 0, 0], [0, 1, 0]]\nrings = [{ at = 0, size = [1, 1], wide = 2 }, { at = 1, size = [1, 1] }]", "is not a key here"),
            ("axis = [[0, 0, 0], [0, 1, 0]]\nrings = [{ size = [1, 1] }, { at = 1, size = [1, 1] }]", "at` is missing"),
        ]
        for (mesh, words) in cases {
            assertRefused(movie(), props: ["solid": member(mesh: mesh)], says: words)
        }
    }

    func testWhatAMeshUnderAClipIsRefused() {
        let mask = "\n[[shape]]\nid = \"mask\"\nkind = \"rect\"\nat = [200, 200]\nsize = [100, 100]\n"
        let line = "\n[[shape]]\nid = \"line\"\nkind = \"line\"\nfrom = [0, 0]\nto = [400, 400]\n"
        for (group, shape) in [("clip = \"mask\"", mask), ("trace = \"line\"", line)] {
            let text = "size = [400, 400]\nend = 1\n\n[group.g]\nat = [0, 0]\n\(group)\n" + shape + "\n[[shape]]\ncast-member = \"solid\"\nid = \"f\"\nin = \"g\"\nat = [200, 200]\n"
            assertRefused(text, props: ["solid": member(mesh: sphere)], says: "a mesh is drawn by its surface and is not cut by a `clip` or a `trace` yet")
        }
    }

    func testTheMeshKindIsListedAndTakesOnlyItsFrameKeys() {
        XCTAssertTrue(ShapeKinds.listing.contains("mesh "))
        XCTAssertTrue(ShapeKinds.inDepth.contains("mesh"))
        XCTAssertEqual(Scene.frameKeys(group: false, kind: "mesh"), ["opacity", "color", "z", "press", "points"])
    }

    // MARK: Drawing

    /// A sphere lofted from rings along a circle and a ball of its radius, both lit in two tones from the left,
    /// turn from color to shade at the same column on the center row.
    func testALoftedSphereIsLitAsABallIs() throws {
        let paint = "color = \"#ff0000\"\nshade = \"#0000ff\"\nlit = 0.5"
        let ball = """
        about = "A ball in depth."

        [group.body]
        joint = [0, 0, 0]

        [[shape]]
        in = "body"
        id = "ball"
        kind = "ball"
        radius = 80
        \(paint)
        """
        for withCamera in [false, true] {
            let lofted = try split(try scene(movie(camera: withCamera, more: light("[-1, 0, 0]")), props: ["solid": member(mesh: sphere + "\n" + paint)]))
            let round = try split(try scene(movie(camera: withCamera, more: light("[-1, 0, 0]")), props: ["solid": ball]))
            let a = try XCTUnwrap(lofted, "camera \(withCamera): the mesh turns to shade"), b = try XCTUnwrap(round, "camera \(withCamera): the ball turns to shade")
            XCTAssertLessThanOrEqual(abs(a - b), 1, "camera \(withCamera): the mesh at \(a), the ball at \(b)")
            XCTAssertLessThanOrEqual(abs(a - 200), 2, "camera \(withCamera): at the middle, square to the light")
        }
    }

    /// A ball standing behind a mesh in another part of the same use is hidden by it at the mesh's middle.
    func testAMeshHidesWhatStandsBehindIt() throws {
        let behind = """
        [group.back]
        joint = [0, 0, -150]

        [[shape]]
        in = "back"
        id = "ball"
        kind = "ball"
        radius = 30
        color = "#0000ff"
        """
        let solid = member(mesh: sphere + "\ncolor = \"#ff0000\"\nlit = 1", more: "\n" + behind)
        for withCamera in [false, true] {
            let p = try pixel(try scene(movie(camera: withCamera), props: ["solid": solid]), 200, 200)
            XCTAssertTrue(p.0 > 200 && p.2 < 60, "camera \(withCamera): the mesh at its middle, not the ball behind: \(p)")
        }
    }

    /// A mesh past its `far` behind its use's root joint takes the deeper tone, and short of it its own.
    func testAMeshTakesItsFarTone() throws {
        func behind(far: Int) -> String {
            """
            about = "A mesh behind its root."

            [group.body]
            joint = [0, 0, 0]

            [[shape]]
            in = "body"
            id = "back"
            kind = "mesh"
            axis = [[0, -10, -100], [0, 10, -100]]
            \(sphereRings(10))
            color = "#ff0000"
            lit = 1
            far = \(far)
            """
        }
        for withCamera in [false, true] {
            let past = try pixel(try scene(movie(camera: withCamera), props: ["solid": behind(far: 50)]), 200, 200)
            let before = try pixel(try scene(movie(camera: withCamera), props: ["solid": behind(far: 95)]), 200, 200)
            XCTAssertTrue(before.0 > 240, "camera \(withCamera): its own color short of its distance: \(before)")
            XCTAssertTrue(past.0 < before.0 - 20 && past.1 < 60, "camera \(withCamera): a step deeper past it: \(past) against \(before)")
        }
    }

    /// A mesh that names no shade is shaded in its color's shade at the light's amount.
    func testTheDefaultShadeIsTheColorsShadeAtTheLightsAmount() throws {
        let s = try scene(movie(more: light("[-1, 0, 0]", amount: 0.6)), props: ["solid": member(mesh: sphere + "\ncolor = \"#ff0000\"")])
        let hex = try Shade.of("#ff0000", depth: 0.6, style: s.env.style)
        let digits = Array(hex.dropFirst())
        let want = (0..<3).map { Int(String(digits[2 * $0 ..< 2 * $0 + 2]), radix: 16)! }
        let got = try pixel(s, 240, 200)
        for (k, (g, w)) in zip([Int(got.0), Int(got.1), Int(got.2)], want).enumerated() {
            XCTAssertLessThanOrEqual(abs(g - w), 3, "channel \(k): \(got) against \(hex)")
        }
    }

    /// An egg with a small ball poking out of its front: face on the ball shows at the middle, and turned about
    /// the egg hides it.
    func testAMeshTurnedWithItsUseShowsItsOtherSide() throws {
        let egg = "axis = [[0, -80, 0], [0, 80, 0]]\nrings = [{ at = 0, size = [0, 0] }, { at = 0.5, size = [100, 120] }, { at = 1, size = [0, 0] }]\ncolor = \"#00ff00\"\nlit = 1"
        let ball = "\n[[shape]]\nin = \"body\"\nid = \"nose\"\nkind = \"ball\"\nat = [0, 0, 70]\nradius = 20\ncolor = \"#ff0000\""
        for withCamera in [false, true] {
            let front = try pixel(try scene(movie(camera: withCamera), props: ["solid": member(heading: 0, mesh: egg, more: ball)]), 200, 200)
            XCTAssertTrue(front.0 > 200 && front.1 < 60, "camera \(withCamera): the ball at heading 0: \(front)")
            let back = try pixel(try scene(movie(camera: withCamera), props: ["solid": member(heading: 180, mesh: egg, more: ball)]), 200, 200)
            XCTAssertTrue(back.1 > 200 && back.0 < 60, "camera \(withCamera): the egg at heading 180: \(back)")
        }
    }

    // MARK: Locks

    let egg = "axis = [[0, -80, 0], [0, 80, 0]]\nrings = [{ at = 0, size = [0, 0] }, { at = 0.5, size = [100, 120] }, { at = 1, size = [0, 0] }]"

    /// A lock of part `part` named `id`, grown from `over` at `address`, with `axis` written in its root's frame.
    func lock(_ id: String, over: String = "egg", address: String = "[0.9, 0]", axis: String = "[[0, 0, 0], [0, 0, 30]]", part: String = "body") -> String {
        "\n[[shape]]\nin = \"\(part)\"\nid = \"\(id)\"\nkind = \"mesh\"\nover = \"\(over)\"\naddress = \(address)\naxis = \(axis)\nrings = [{ at = 0, size = [10, 10] }, { at = 1, size = [0, 0] }]\n"
    }

    func testALockStartsOnItsHost() throws {
        let s = try scene(movie(), props: ["solid": member(mesh: egg, more: lock("lock"))])
        let n = try XCTUnwrap(s.actors.indices.first { (s.actors[$0].shape as? MeshShape)?.over != nil })
        let host = try XCTUnwrap(s.formPlaces[n]?.root)
        XCTAssertNil(s.formPlaces[n]?.over, "a lock is drawn as a mesh, not as a mark")
        let place = try XCTUnwrap(s.formPlaces[n])
        let part = try XCTUnwrap(s.skeleton(of: place.use, at: 0)).worlds[place.part]
        let lens = s.formLens(at: 0)
        let rooted = try XCTUnwrap(try XCTUnwrap(s.rootedMeshes[n]).loft)
        let middle = Point3((rooted.point(at: SurfaceAddress(0, 0)).vector + rooted.point(at: SurfaceAddress(0, 180)).vector) / 2)
        let start = try XCTUnwrap(lens.seen(part.moved(middle))).point
        let eggLoft = try XCTUnwrap(try XCTUnwrap(s.actors[host].shape as? MeshShape).loft)
        let on = try XCTUnwrap(lens.seen(part.moved(eggLoft.point(at: SurfaceAddress(0.9, 0))))).point
        XCTAssertLessThanOrEqual(hypot(start.x - on.x, start.y - on.y), 0.5, "the lock's first ring's middle at \(start), the egg's address at \(on)")
    }

    func testWhatALockIsRefused() {
        let ball = "\n[[shape]]\nin = \"body\"\nid = \"nose\"\nkind = \"ball\"\nat = [0, 0, 70]\nradius = 20\n"
        let other = "\n[group.other]\njoint = [0, 40, 0]\nin = \"body\"\n\n[[shape]]\nin = \"other\"\nid = \"far-egg\"\nkind = \"mesh\"\n" + egg + "\n"
        let cases: [(String, String)] = [
            ("\n[[shape]]\nin = \"body\"\nid = \"stray\"\nkind = \"mesh\"\naddress = [0.5, 0]\n" + egg + "\n", "an `address` places a mesh grown from another"),
            (lock("lock", address: "[1.5, 0]"), "is `[along, around]`"),
            (lock("lock").replacingOccurrences(of: "address = [0.9, 0]\n", with: ""), "give it `address = [along, around]`"),
            (ball + lock("lock", over: "nose"), "a mesh grows only from a mesh lofted from rings"),
            (other + lock("lock", over: "far-egg"), "no mesh's `id` in the lock's own part"),
            (lock("a", over: "b") + lock("b", over: "a"), "in a loop"),
            (lock("lock", axis: "[[0, 0, 5], [0, 0, 30]]"), "from `[0, 0, 0]`"),
        ]
        for (more, words) in cases {
            assertRefused(movie(), props: ["solid": member(mesh: egg, more: more)], says: words)
        }
    }
}
