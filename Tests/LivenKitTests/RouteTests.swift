import XCTest
import LivenEngine
@testable import LivenKit

/// A use of a member in depth on a route: it stands on the route's point at its `travel`, headed along it, on its
/// stretches and on the arcs its corners are rounded into; `ahead` reads the heading further on; a `move` of
/// `travel` carries it; `route_at` and `route_heading` read the route its root stands on; a `let` reading `travel`
/// changes with it frame to frame, kept and worked out alike; and what is refused.
final class RouteSceneTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-route-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func scene(_ text: String, arm: String = RouteSceneTests.arm()) throws -> Scene {
        try Data(arm.utf8).write(to: scratch.appendingPathComponent("props/arm.toml"))
        let at = scratch.appendingPathComponent("s.liven")
        try Data(text.utf8).write(to: at)
        let drawing = try loadDrawing(scene: at)
        return try XCTUnwrap(drawing as? Scene)
    }

    func assertRefused(_ text: String, arm: String = RouteSceneTests.arm(), says words: String, line: UInt = #line) {
        do {
            _ = try scene(text, arm: arm)
            XCTFail("not refused", line: line)
        } catch {
            XCTAssertTrue("\(error)".contains(words), "refused with: \(error)", line: line)
        }
    }

    /// A shoulder 50 above the member's origin, its upper part turned a quarter about z so the elbow, 40 below it,
    /// stands 40 along the member's own x: where the elbow stands says which way the use heads.
    static func arm(lower: String = "", more: String = "") -> String {
        """
        height = 100
        \(more)

        [group.upper]
        joint = [0, 50, 0]
        turn = [0, 0, 90]

        [group.lower]
        in = "upper"
        joint = [0, 10, 0]
        \(lower)

        [[shape]]
        in = "lower"
        kind = "ball"
        radius = 5
        """
    }

    /// A square on the floor, 200 a side, from the origin along +x and then away from the viewer, each corner rounded
    /// by 50: a stretch of 150, an arc of 25π, a stretch of 100, an arc, and a stretch of 150.
    static let square = """
    [[shape]]
    kind = "route"
    id = "sq"
    through = [[0, 0, 0], [200, 0, 0], [200, 0, -200], [0, 0, -200]]
    radius = 50

    """

    func movie(_ use: String) -> String {
        "size = [400, 400]\nfps = 24\nend = 2\n\n" + Self.square + "[[shape]]\ncast-member = \"arm\"\nid = \"a\"\nroute = \"sq\"\n" + use + "\n"
    }

    func joint(_ s: Scene, _ part: String, at t: Double, line: UInt = #line) throws -> Point3 {
        guard case .group(let u)? = s.named["a"], case .group(let g)? = s.named["a/\(part)"] else {
            XCTFail("no use `a` with a part `\(part)`", line: line)
            throw LivenError("no part")
        }
        let pose = try XCTUnwrap(s.skeleton(of: u, at: t), "no skeleton", line: line)
        return try XCTUnwrap(pose.world(ofGroup: g), line: line).moved(.origin)
    }

    func assertNear(_ a: Point3, _ b: Point3, accuracy: Double = 1e-9, line: UInt = #line) {
        XCTAssertEqual(a.x, b.x, accuracy: accuracy, "x", line: line)
        XCTAssertEqual(a.y, b.y, accuracy: accuracy, "y", line: line)
        XCTAssertEqual(a.z, b.z, accuracy: accuracy, "z", line: line)
    }

    /// Where the elbow stands for a root at `p` headed `h` degrees about y: 40 along the member's x turned by `h`.
    func elbow(_ p: Point3, heading h: Double) -> Point3 {
        let r = h * .pi / 180
        return Point3(p.x + 40 * cos(r), p.y + 50, p.z - 40 * sin(r))
    }

    func testAUseStandsOnItsRouteHeadedAlongIt() throws {
        let s = try scene(movie("travel = 100"))
        // On the first stretch, headed along +x, a heading of 90 degrees: the member's own x turns away from the viewer.
        assertNear(try joint(s, "upper", at: 0), Point3(100, 50, 0))
        assertNear(try joint(s, "lower", at: 0), Point3(100, 50, -40))
    }

    func testOnACornersArcItStandsOnTheArcAndHeadsAlongIt() throws {
        // Half-way round the first corner's arc, which starts 150 along with its center 50 toward -z.
        let travel = 150 + 25 * Double.pi / 2
        let s = try scene(movie("travel = \(travel)"))
        let c = 0.5.squareRoot()
        let p = Point3(150 + 50 * c, 0, -50 + 50 * c)
        assertNear(try joint(s, "upper", at: 0), Point3(p.x, 50, p.z))
        assertNear(try joint(s, "lower", at: 0), elbow(p, heading: 135))
        guard case .group(let u)? = s.named["a"] else { return XCTFail("no use") }
        XCTAssertEqual(Scene.heading(of: try XCTUnwrap(s.groups[u].route).route, at: travel), 135, accuracy: 1e-9)
    }

    func testAheadReadsTheHeadingFurtherOn() throws {
        // At 100 with its heading read 100 further on, a rad into the corner's arc: it turns before it gets there.
        let s = try scene(movie("travel = 100\nahead = 100"))
        let h = atan2(cos(1.0), -sin(1.0)) * 180 / .pi
        assertNear(try joint(s, "upper", at: 0), Point3(100, 50, 0))
        assertNear(try joint(s, "lower", at: 0), elbow(Point3(100, 0, 0), heading: h))
    }

    func testAMoveOfTravelCarriesItAlongTheRoute() throws {
        // Into the middle of the second stretch, headed away from the viewer, 180 degrees.
        let travel = 200 + 25 * Double.pi
        let s = try scene(movie("travel = 0\nmove = { at = 0, dur = 1, travel = \(travel) }"))
        assertNear(try joint(s, "upper", at: 0), Point3(0, 50, 0))
        assertNear(try joint(s, "upper", at: 1.5), Point3(200, 50, -100))
        assertNear(try joint(s, "lower", at: 1.5), elbow(Point3(200, 0, -100), heading: 180), accuracy: 1e-9)
    }

    func testAFrameTravelMovesItInEachFrame() throws {
        let s = try scene(movie("frame.travel = \"= t * 100\""))
        assertNear(try joint(s, "upper", at: 0.5), Point3(50, 50, 0))
        assertNear(try joint(s, "upper", at: 1), Point3(100, 50, 0))
    }

    func testALooksFormulaReadsItsOwnUsesRoute() throws {
        // A look is the use's own, so its formula reads the route the use rides and its travel there: at 100 its aim is
        // 200 along, a rad into the first corner's arc.
        let look = "[look.ahead]\npart = \"lower\"\nspace = \"world\"\nframe.toward = \"= route_at(travel + 100) + [0, 50, 0]\""
        let s = try scene(movie("travel = 0\nmove = { at = 0, dur = 1, travel = 100 }"), arm: Self.arm(more: look))
        guard case .group(let u)? = s.named["a"], case .group(let g)? = s.named["a/lower"] else { return XCTFail("no use") }
        for (t, ahead) in [(0.0, Point3(100, 50, 0)), (1.5, Point3(150 + 50 * sin(1.0), 50, -50 + 50 * cos(1.0)))] {
            let world = try XCTUnwrap(s.skeleton(of: u, at: t)?.world(ofGroup: g))
            let forward = try XCTUnwrap(world.applied(to: Direction3.near).unit)
            let toward = try XCTUnwrap((ahead - world.moved(.origin)).unit)
            XCTAssertEqual((forward - toward).length, 0, accuracy: 1e-6, "at \(t)")
        }
    }

    func testRouteAtReadsThePointTheRootStandsOn() throws {
        let s = try scene(movie("travel = 0\nmove = { at = 0, dur = 1, travel = 300 }"))
        guard case .group(let part)? = s.named["a/lower"] else { return XCTFail("no part") }
        for t in [0.0, 0.4, 0.7, 1.5] {
            let root = try joint(s, "upper", at: t)
            let travel = try s.readRoute(Bingo.Read(what: "travel", name: "", copy: nil, offset: 0), parent: part, at: t)
            guard case .number(let d) = travel else { return XCTFail("travel is \(travel)") }
            let at = try s.readRoute(Bingo.Read(what: "route_at", name: "", copy: nil, offset: 0, share: d), parent: part, at: t)
            let named = try s.readRoute(Bingo.Read(what: "route_at", name: "sq", copy: nil, offset: 0, share: d), parent: nil, at: t)
            guard case .point3(let x, let y, let z) = at else { return XCTFail("route_at is \(at)") }
            assertNear(Point3(x, y, z), Point3(root.x, root.y - 50, root.z))
            XCTAssertEqual(named, at)
        }
    }

    /// A `let` of the member's that reads `travel` turns the elbow by it: worked out in each frame, never kept as
    /// still, and the same with the keeping and the compiling withheld.
    func testALetReadingTravelChangesWithIt() throws {
        let arm = Self.arm(lower: "frame.turn = \"= [0, 0, spin]\"", more: "bingo = \"let spin = travel / 10\"")
        let text = movie("travel = 0\nmove = { at = 0, dur = 1, travel = 300 }")
        func elbows(_ s: Scene) throws -> [Point3] { try [0.0, 0.25, 0.5, 1.5].map { try joint(s, "lower", at: $0) } }
        let kept = try elbows(try scene(text, arm: arm))
        let worked = try elbows(try FrameKeeping.withheld { try BingoCompiling.withheld { try scene(text, arm: arm) } })
        let compiled = try elbows(try BingoCompiling.forced { try scene(text, arm: arm) })
        for (k, w) in zip(kept, worked) { assertNear(k, w, accuracy: 1e-9) }
        for (k, c) in zip(kept, compiled) { assertNear(k, c, accuracy: 1e-9) }
        // The spin is the elbow's turn about z against the shoulder: a tenth of the travel at each time.
        let s = try scene(text, arm: arm)
        guard case .group(let u)? = s.named["a"], case .group(let upper)? = s.named["a/upper"], case .group(let lower)? = s.named["a/lower"] else { return XCTFail("no part") }
        let spins = try [0.0, 0.5, 1.5].map { t -> Double in
            let pose = try XCTUnwrap(s.skeleton(of: u, at: t))
            let up = try XCTUnwrap(pose.world(ofGroup: upper)), low = try XCTUnwrap(pose.world(ofGroup: lower))
            let v = try XCTUnwrap(up.inverse).applied(to: low.applied(to: Direction3.right))
            return atan2(v.y, v.x) * 180 / .pi
        }
        XCTAssertEqual(spins[0], 0, accuracy: 1e-9)
        XCTAssertGreaterThan(spins[1], 0)
        XCTAssertEqual(spins[2], 30, accuracy: 1e-9)
    }

    /// A `frame` formula that reads `travel`, bare and through a `fn`, runs on the flat program with its travel read
    /// in, and every swept pose is the tree's to the bit, with the keeping and the compiling each withheld.
    func testAFormulaReadingTravelRunsFlatAsTheTreeGivesIt() throws {
        let arm = Self.arm(lower: "frame.turn = \"= [0, 0, travel / 10 + spun(travel)]\"", more: "bingo = \"fn spun(d) = sin(d / 40) * 5\"")
        let text = movie("travel = 0\nmove = { at = 0, dur = 1.5, travel = 300 }")
        let reference = BingoCompiledTests.sweep(try FrameKeeping.withheld { try BingoCompiling.withheld { try scene(text, arm: arm) } })
        XCTAssertFalse(reference.isEmpty)
        for (way, s) in [("flat", try BingoCompiling.forced { try scene(text, arm: arm) }), ("flat, withheld", try FrameKeeping.withheld { try BingoCompiling.forced { try scene(text, arm: arm) } })] {
            XCTAssertEqual(BingoCompiledTests.sweep(s), reference, way)
        }
        // Its routine reads the travel the frame carries, and runs with no instruction that yields.
        let s = try BingoCompiling.forced { try scene(text, arm: arm) }
        guard case .group(let g)? = s.named["a/lower"] else { return XCTFail("no part") }
        let link = try XCTUnwrap(s.groups[g].frame["turn"]?.last?.flat)
        XCTAssertTrue(link.routine.code.contains { if case .travel = $0 { return true } else { return false } })
        XCTAssertFalse(link.routine.code.contains { if case .yield = $0 { return true } else { return false } })
    }

    func testGuidesDrawARouteWithATickEvery100() throws {
        let s = try scene(movie("travel = 0"))
        let course = try XCTUnwrap(s.guides(at: 0).courses.first { $0.points.count > 1 && $0.address != nil && s.routes["sq"] != nil })
        let length = try XCTUnwrap(s.routes["sq"]).length
        XCTAssertEqual(course.ticks, Int(length / 100) + 1 + (length.truncatingRemainder(dividingBy: 100) > 1e-9 ? 1 : 0))
    }

    /// A use that walks far away from the viewer on a route, in a movie with no set, stays inside the camera's
    /// limits all the way to the route's far end: the world's box takes in the route and its rider along it, so the
    /// far limit is never nearer than the rider.
    func testAFigureWalkingAwayWithNoSetIsWholeAtItsFarEnd() throws {
        let text = """
            size = [400, 400]
            fps = 24
            end = 2

            [camera]

            [[shape]]
            kind = "route"
            id = "away"
            through = [[200, 0, -100], [200, 0, -9000]]

            [[shape]]
            cast-member = "arm"
            id = "a"
            route = "away"
            frame.travel = "= t * 4500"

            """
        let s = try scene(text)
        guard case .group(let u)? = s.named["a"] else { return XCTFail("no use `a`") }
        let last = Double(s.frames - 1) / s.env.fps
        for t in [0, 1, last] {
            let camera = try XCTUnwrap(s.camera(at: t))
            let forward = camera.axes.forward
            let pose = try XCTUnwrap(s.skeleton(of: u, at: t))
            for w in pose.worlds + [pose.root] {
                let p = w.moved(.origin)
                let depth = (p - camera.eye).dot(forward)
                XCTAssertGreaterThan(depth, camera.near, "a joint at \(t) s stands nearer than the near limit")
                XCTAssertLessThan(depth, camera.far, "a joint at \(t) s stands past the far limit")
            }
        }
        // It did walk far: past where the frame alone would have set the far limit.
        XCTAssertLessThan(try joint(s, "upper", at: last).z, -8000)
    }

    func testRefusals() throws {
        assertRefused(movie("travel = 0\nat = [10, 10]"), says: "beside `route`")
        assertRefused(movie("depth = 5"), says: "beside `route`")
        assertRefused(movie("").replacingOccurrences(of: "route = \"sq\"", with: "route = \"nope\""), says: "names `nope`, which is no route's `id` (there are: sq)")
        let flat = "size = [400, 400]\nend = 1\n\n" + Self.square + "[group.g]\nat = [0, 0]\ntravel = 4\n"
        assertRefused(flat, says: "give it `route`")
        let flatRoute = "size = [400, 400]\nend = 1\n\n" + Self.square + "[group.g]\nat = [0, 0]\nroute = \"sq\"\n"
        assertRefused(flatRoute, says: "a use of a member in depth rides a route")
        let twoNumbers = "size = [400, 400]\nend = 1\n\n[[shape]]\nkind = \"route\"\nid = \"r\"\nthrough = [[0, 0], [1, 1]]\n"
        assertRefused(twoNumbers, says: "is a point of three numbers")
        let one = "size = [400, 400]\nend = 1\n\n[[shape]]\nkind = \"route\"\nid = \"r\"\nthrough = [[0, 0, 0], [0, 0, 0]]\n"
        assertRefused(one, says: "fewer than two distinct points")
        // `travel` read where no use rides a route.
        assertRefused(movie("travel = 0\n") + "\n[[shape]]\nkind = \"disc\"\nat = [10, 10]\nsize = [4, 4]\nframe.opacity = \"= travel\"\n", says: "`travel` is the travel of the use on a route")
    }
}
