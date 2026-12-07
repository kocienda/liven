import XCTest
import LivenEngine
@testable import LivenKit

/// A member in depth in a movie: its parts' three-number joints, posed by `turn`, by a pose, by a go half-way and by
/// `frame.turn`, each joint worked out in the world against numbers; a flat pose's `tilt` read as a turn about z;
/// what is refused; and a member in depth held in a flat holder's part, which follows the part.
final class SkeletonSceneTests: XCTestCase {
    var package: URL { URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent() }
    var fixtures: URL { package.appendingPathComponent("Tests/LivenKitTests/Fixtures/skeleton") }
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-skeleton-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    /// A movie in the scratch folder, with the members given beside it.
    func scene(_ text: String, props: [String: String]) throws -> Scene {
        for (member, body) in props {
            try Data(body.utf8).write(to: scratch.appendingPathComponent("props/\(member).toml"))
        }
        let at = scratch.appendingPathComponent("s.liven")
        try Data(text.utf8).write(to: at)
        let drawing = try loadDrawing(scene: at)
        return try XCTUnwrap(drawing as? Scene)
    }

    func refusal(_ text: String, props: [String: String], line: UInt = #line) -> String {
        do {
            _ = try scene(text, props: props)
            XCTFail("not refused", line: line)
        } catch {
            return "\(error)"
        }
        return ""
    }

    func assertRefused(_ text: String, props: [String: String], says words: String, line: UInt = #line) {
        let said = refusal(text, props: props, line: line)
        XCTAssertTrue(said.contains(words), "refused with: \(said)", line: line)
    }

    /// The world place of the joint of `part` of the use `use` at `t`.
    func joint(_ s: Scene, _ use: String, _ part: String, at t: Double, line: UInt = #line) throws -> Point3 {
        guard case .group(let u)? = s.named[use], case .group(let g)? = s.named["\(use)/\(part)"] else {
            XCTFail("no use `\(use)` with a part `\(part)`", line: line)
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

    /// A shoulder 50 above the member's origin and an elbow 40 below it, in depth; `entry` is laid into the upper
    /// part's table and `more` after the member.
    func arm(upper entry: String = "", more: String = "") -> String {
        """
        height = 100

        [group.upper]
        joint = [0, 50, 0]
        \(entry)

        [group.lower]
        in = "upper"
        joint = [0, 10, 0]

        [[shape]]
        in = "lower"
        kind = "ball"
        radius = 5
        \(more)
        """
    }

    let movie = "size = [400, 400]\nfps = 24\nend = 2\n\n[[shape]]\ncast-member = \"arm\"\nid = \"a\"\nat = [200, 200]\n"

    func testJointsStandInTheWorldAboveTheUsesPlace() throws {
        let s = try scene(movie, props: ["arm": arm()])
        // The member's origin is the use's place, its y turned up: the frame is 400 tall, so the use stands at
        // (200, 200) in the world, and the shoulder 50 above it.
        assertNear(try joint(s, "a", "upper", at: 0), Point3(200, 250, 0))
        assertNear(try joint(s, "a", "lower", at: 0), Point3(200, 210, 0))
        XCTAssertEqual(s.useRigs.count, 1)
    }

    func testATurnTurnsWhatHangsBelow() throws {
        // A quarter turn about z swings the elbow, 40 below the shoulder, counter-clockwise to its right.
        let s = try scene(movie, props: ["arm": arm(upper: "turn = [0, 0, 90]")])
        assertNear(try joint(s, "a", "upper", at: 0), Point3(200, 250, 0))
        assertNear(try joint(s, "a", "lower", at: 0), Point3(240, 250, 0))
        // About x, a positive turn tips the elbow, below, away from the viewer.
        let x = try scene(movie, props: ["arm": arm(upper: "turn = [90, 0, 0]")])
        assertNear(try joint(x, "a", "lower", at: 0), Point3(200, 250, -40))
    }

    func testAUsesScaleAndTurnCarryItsSkeleton() throws {
        let text = "size = [400, 400]\nfps = 24\nend = 2\n\n[[shape]]\ncast-member = \"arm\"\nid = \"a\"\nat = [100, 300]\nsize = 200\nturn = [0, 90, 0]\n"
        let s = try scene(text, props: ["arm": arm(upper: "turn = [0, 0, 90]")])
        // Drawn twice its height: the shoulder 100 above (100, 100); the elbow 80 to its right, and the use's turn
        // about y swings right to away from the viewer.
        assertNear(try joint(s, "a", "upper", at: 0), Point3(100, 200, 0))
        assertNear(try joint(s, "a", "lower", at: 0), Point3(100, 200, -80))
    }

    func testAPoseAndAGoHalfWayTurnByTheShortWay() throws {
        let more = "\n[pose.bent]\nupper = { turn = [0, 0, 90] }\n"
        let s = try scene(movie + "\n[[go]]\nuse = \"a\"\nto = \"bent\"\nat = 0\ndur = 1\n", props: ["arm": arm(more: more)])
        // Half-way through the go, an eased curve's middle, the elbow has swung 45 degrees.
        let r = 40 / 2.0.squareRoot()
        assertNear(try joint(s, "a", "lower", at: 0.5), Point3(200 + r, 250 - r, 0))
        assertNear(try joint(s, "a", "lower", at: 1.5), Point3(240, 250, 0))
    }

    func testAFrameTurnTurnsInEachFrame() throws {
        let s = try scene(movie, props: ["arm": arm(upper: "frame.turn = \"= [0, 0, t * 90]\"")])
        assertNear(try joint(s, "a", "lower", at: 0), Point3(200, 210, 0))
        assertNear(try joint(s, "a", "lower", at: 1), Point3(240, 250, 0))
    }

    func testAFlatPosesTiltIsATurnAboutZ() throws {
        let s = try XCTUnwrap(try loadDrawing(scene: fixtures.appendingPathComponent("pose.liven")) as? Scene)
        for t in [0.0, 0.75, 1, 1.25, 2] {
            for part in ["upper", "lower"] {
                assertNear(try joint(s, "tilted", part, at: t), try joint(s, "turned", part, at: t), accuracy: 1e-9)
            }
        }
        // And the pose turns the arm at all: a tilt of 30 is clockwise on the frame.
        let shoulder = try joint(s, "tilted", "upper", at: 2), elbow = try joint(s, "tilted", "lower", at: 2)
        XCTAssertEqual(elbow.x - shoulder.x, -40 * sin(30 * .pi / 180), accuracy: 1e-9)
        // A tilt written on the part reads as the same turn.
        let written = try scene(movie, props: ["arm": arm(upper: "tilt = 90")])
        assertNear(try joint(written, "a", "lower", at: 0), Point3(160, 250, 0))
    }

    func testAPartInDepthStandsAtItsUsesOriginForTheFlatMachinery() throws {
        let s = try scene(movie, props: ["arm": arm(upper: "tilt = 90")])
        guard case .group(let g)? = s.named["a/lower"] else { return XCTFail("no part") }
        // The flat machinery sees the part at the use, untilted, whatever its joint and its turn.
        let (p, _) = try XCTUnwrap(s.groupPose(g, 0))
        XCTAssertEqual(p.x, 200, accuracy: 1e-9)
        XCTAssertEqual(p.y, 200, accuracy: 1e-9)
        XCTAssertEqual(p.tilt, 0, accuracy: 1e-9)
    }

    func testRefusals() throws {
        // Joints of two kinds.
        let mixed = arm().replacingOccurrences(of: "joint = [0, 10, 0]", with: "joint = [0, 10]")
        assertRefused(movie, props: ["arm": mixed], says: "`lower` gives two")
        let none = arm().replacingOccurrences(of: "joint = [0, 10, 0]\n", with: "")
        assertRefused(movie, props: ["arm": none], says: "`lower` gives none")
        // A turn on a flat part, a flat use or a flat group.
        let flat = arm(upper: "turn = [0, 0, 10]").replacingOccurrences(of: "[0, 50, 0]", with: "[0, 50]").replacingOccurrences(of: "[0, 10, 0]", with: "[0, 10]")
        assertRefused(movie, props: ["arm": flat], says: "this group is flat")
        let flatArm = arm().replacingOccurrences(of: "[0, 50, 0]", with: "[0, 50]").replacingOccurrences(of: "[0, 10, 0]", with: "[0, 10]")
        assertRefused(movie + "turn = [0, 10, 0]\n", props: ["arm": flatArm], says: "this group is flat")
        assertRefused(movie + "\n[group.g]\nat = [0, 0]\nturn = [0, 10, 0]\n", props: ["arm": arm()], says: "this group is flat")
        // A place, a scale or a skew on a part in depth.
        assertRefused(movie, props: ["arm": arm(upper: "at = [3, 4]")], says: "a part stands at its `joint`")
        assertRefused(movie, props: ["arm": arm(upper: "scale = 2")], says: "it takes no `scale`")
        assertRefused(movie, props: ["arm": arm(upper: "skew = [5, 0]")], says: "it takes no `skew`")
        // A state's turn on a flat thing.
        let state = "size = [400, 400]\nend = 1\n\n[[shape]]\nkind = \"disc\"\nid = \"d\"\nat = [1, 1]\nsize = [4, 4]\n\n[group.g]\nat = [0, 0]\n\n[state.s]\ng = { turn = [0, 0, 5] }\n"
        assertRefused(state, props: [:], says: "only a part or a use of a member in depth")
    }

    func testAMemberInDepthHeldInAFlatHoldersPartFollowsItsTilt() throws {
        let holder = """
        height = 100

        [group.arm]
        joint = [0, 0]
        tilt = 90

        [[shape]]
        in = "arm"
        kind = "rect"
        at = [0, 0]
        size = [20, 20]

        [[shape]]
        cast-member = "inner"
        id = "held"
        in = "arm"
        """
        let inner = """
        height = 100

        [group.root]
        joint = [0, 10, 0]

        [[shape]]
        in = "root"
        kind = "ball"
        radius = 2
        """
        let text = "size = [400, 400]\nfps = 24\nend = 1\n\n[[shape]]\ncast-member = \"holder\"\nid = \"h\"\nat = [200, 200]\n"
        let s = try scene(text, props: ["holder": holder, "inner": inner])
        // Ten up in the held member is ten up in the arm, which the arm's tilt of 90 turns clockwise to the right.
        assertNear(try joint(s, "h/held", "root", at: 0), Point3(210, 200, 0))
    }

    /// A member in depth held in a part of a member in depth stands at the part's joint moved by its `at`, written
    /// in the part's space as flat art is, x right and y down, and carried by the holder's drawn scale: the egg held
    /// at `[100, 0]` stands 200 px to the right of the one held at none in a holder drawn twice its height, and the
    /// two pictures differ.
    func testAHeldMemberInDepthIsMovedByItsAt() throws {
        let egg = try String(contentsOf: package.appendingPathComponent("Tests/LivenKitTests/Fixtures/mesh/props/egg.toml"), encoding: .utf8)
        func holder(_ at: String) -> String {
            """
            height = 100

            [group.skull]
            joint = [0, 50, 0]

            [[shape]]
            in = "skull"
            kind = "ball"
            radius = 4

            [[shape]]
            cast-member = "egg"
            id = "held"
            in = "skull"
            size = 50
            \(at)
            """
        }
        let text = "size = [800, 600]\nfps = 24\nend = 1\n\n[camera]\n\n[[shape]]\ncast-member = \"holder\"\nid = \"h\"\nat = [300, 400]\nsize = 200\n"
        func root(_ at: String) throws -> (Point3, CGImage) {
            let s = try scene(text, props: ["holder": holder(at), "egg": egg])
            guard case .group(let u)? = s.named["h/held"] else { throw LivenError("no held use") }
            let pose = try XCTUnwrap(s.skeleton(of: u, at: 0))
            return (pose.root.moved(.origin), try s.image(at: 0, scale: 1, ground: true))
        }
        let (none, nonePicture) = try root("")
        let (right, rightPicture) = try root("at = [100, 0]")
        let (down, _) = try root("at = [0, 80]")
        // The skull's joint is 50 up the holder at twice its height: (300, 200 + 100) in the world.
        assertNear(none, Point3(300, 300, 0), accuracy: 1e-6)
        assertNear(right, Point3(500, 300, 0), accuracy: 1e-6)
        assertNear(down, Point3(300, 140, 0), accuracy: 1e-6)
        XCTAssertNotEqual(nonePicture.dataProvider?.data as Data?, rightPicture.dataProvider?.data as Data?, "the held egg's `at` moves the picture")
    }

    /// A flat member held in a part of a member in depth stands where the camera draws that part's joint, with no
    /// camera and with one, and follows the part when the holder's root turns: the built-in `lock` held in the
    /// `hand-right` of a figure whose arm reaches out to its right and toward the viewer.
    func testAFlatMemberHeldInAPartOfAMemberInDepthFollowsThePart() throws {
        let figure = """
        height = 240

        [group.chest]
        joint = [0, 160, 0]

        [group.upper-right]
        in = "chest"
        joint = [30, 0, 0]
        turn = [0, 0, -60]

        [group.hand-right]
        in = "upper-right"
        joint = [0, -70, 20]

        [[shape]]
        in = "chest"
        kind = "ball"
        radius = 30

        [[shape]]
        cast-member = "lock"
        id = "held"
        in = "hand-right"
        at = [6, 4]
        size = 40
        """
        func movie(camera: Bool, turn: Double) -> String {
            "size = [1280, 720]\nfps = 24\nend = 1\n\n[style]\nname = \"neomod\"\n\(camera ? "\n[camera]\nat = [640, 500, 1400]\nlook = [640, 300, 0]\n" : "")\n[[shape]]\ncast-member = \"figure\"\nid = \"f\"\nat = [640, 600]\nsize = 240\nturn = [0, \(turn), 0]\n"
        }
        /// Where the held lock's own place is drawn, and where the camera draws the hand's joint moved by its `at`.
        func places(camera: Bool, turn: Double) throws -> (held: CGPoint, joint: CGPoint) {
            let s = try scene(movie(camera: camera, turn: turn), props: ["figure": figure])
            guard case .group(let u)? = s.named["f"], case .group(let hand)? = s.named["f/hand-right"],
                  case .group(let held)? = s.named["f/held"] else { throw LivenError("no figure, hand or held lock") }
            XCTAssertNotNil(s.heldFlat[held], "the lock is held flat in a part in depth")
            let pose = try XCTUnwrap(s.skeleton(of: u, at: 0.5))
            let joint = try XCTUnwrap(s.formLens(at: 0.5).seen(try XCTUnwrap(pose.world(ofGroup: hand)).moved(Point3(6, -4, 0)))).point
            let p = try XCTUnwrap(s.groupPose(held, 0.5)?.0)
            var shown = CGPoint(x: p.x, y: p.y)
            if let seen = s.seen(.group(held), at: 0.5) { shown = try XCTUnwrap(Scene.shown(shown, through: seen.plane)) }
            return (shown, joint)
        }
        for camera in [false, true] {
            let still = try places(camera: camera, turn: 0), turned = try places(camera: camera, turn: 60)
            for (name, p) in [("still", still), ("turned", turned)] {
                XCTAssertEqual(p.held.x, p.joint.x, accuracy: 1e-6, "\(name), camera \(camera): x")
                XCTAssertEqual(p.held.y, p.joint.y, accuracy: 1e-6, "\(name), camera \(camera): y")
            }
            XCTAssertGreaterThan(hypot(still.held.x - turned.held.x, still.held.y - turned.held.y), 5, "camera \(camera): the lock follows the hand as the root turns")
        }
    }

    func testTurnsWrittenAsDegreesReadBack() {
        for d in [[0.0, 0, 0], [10, 20, 30], [-45, 60, 170], [90, 0, -90]] {
            let back = Scene.degrees(of: Scene.turn(degrees: d))
            XCTAssertTrue(Scene.turn(degrees: back).isSame(as: Scene.turn(degrees: d), tolerance: 1e-12), "\(d) → \(back)")
        }
    }

    // MARK: Reaches and looks

    /// A hip 100 above the member's origin, a knee 50 below it and a foot 50 below that, in depth, with `more` after.
    func leg(_ more: String) -> String {
        """
        height = 100

        [group.thigh]
        joint = [0, 100, 0]

        [group.shin]
        in = "thigh"
        joint = [0, 50, 0]

        [group.foot]
        in = "shin"
        joint = [0, 0, 0]

        [group.head]
        joint = [0, 140, 0]

        [[shape]]
        in = "foot"
        kind = "ball"
        radius = 5
        \(more)
        """
    }

    /// The leg's use, carried right 20 px a second by a formula, so its root moves.
    let walking = "size = [400, 400]\nfps = 24\nend = 1\n\n[[shape]]\ncast-member = \"leg\"\nid = \"a\"\nat = [200, 200]\nframe.at = \"= [200 + t * 20, 200]\"\n"

    func testALegReachingAWorldTargetHoldsItsFootThereAsItsRootMoves() throws {
        let reach = "\n[reach.plant]\nbones = [\"thigh\", \"shin\", \"foot\"]\nspace = \"world\"\ntarget = [210, 230, 0]\n"
        let s = try scene(walking, props: ["leg": leg(reach)])
        for t in [0.0, 0.5, 1.0] {
            // The hip moves with the use, 300 up in the world; the foot stays planted.
            assertNear(try joint(s, "a", "thigh", at: t), Point3(200 + 20 * t, 300, 0))
            assertNear(try joint(s, "a", "foot", at: t), Point3(210, 230, 0), accuracy: 1e-6)
            // Each bone keeps its length, and the knee bends forward, toward the viewer.
            let hip = try joint(s, "a", "thigh", at: t), knee = try joint(s, "a", "shin", at: t)
            XCTAssertEqual((knee - hip).length, 50, accuracy: 1e-9)
            XCTAssertEqual((Point3(210, 230, 0) - knee).length, 50, accuracy: 1e-6)
            XCTAssertGreaterThan(knee.z, 0)
        }
    }

    func testATargetFormulaIsWorkedOutInEachFrame() throws {
        let reach = "\n[reach.plant]\nbones = [\"thigh\", \"shin\", \"foot\"]\nspace = \"world\"\nframe.target = \"= [210, 230 - t * 10, 0]\"\n"
        let s = try scene(walking, props: ["leg": leg(reach)])
        assertNear(try joint(s, "a", "foot", at: 0), Point3(210, 230, 0), accuracy: 1e-6)
        assertNear(try joint(s, "a", "foot", at: 1), Point3(210, 220, 0), accuracy: 1e-6)
    }

    func testHalfAnAmountSitsHalfWayFromTheLegsOwnTurns() throws {
        // A target in the member's own space, carried by the root.
        let reach = "\n[reach.plant]\nbones = [\"thigh\", \"shin\", \"foot\"]\ntarget = [10, 30, 0]\namount = 0.5\n"
        let s = try scene(movie.replacingOccurrences(of: "\"arm\"", with: "\"leg\""), props: ["leg": leg(reach)])
        // The same reach worked by the engine from the root at (200, 200): each bone's turn half-way from none.
        let root = Transform3.move(Direction3(200, 200, 0))
        let skeleton = try XCTUnwrap(Skeleton(joints: [
            .init(parent: nil, offset: Direction3(0, 100, 0)), .init(parent: 0, offset: Direction3(0, -50, 0)),
            .init(parent: 1, offset: Direction3(0, -50, 0)),
        ]))
        let solved = Reach.solve(base: skeleton.base(of: 0, root: root, worlds: skeleton.worlds(root: root, turns: [])),
                                 lowerOffset: Direction3(0, -50, 0), endOffset: Direction3(0, -50, 0),
                                 target: Point3(210, 230, 0), bend: .near)
        let half = skeleton.worlds(root: root, turns: [Turn3.none.mixed(with: solved.upper, by: 0.5), Turn3.none.mixed(with: solved.lower, by: 0.5)])
        assertNear(try joint(s, "a", "shin", at: 0), half[1].moved(.origin), accuracy: 1e-9)
        assertNear(try joint(s, "a", "foot", at: 0), half[2].moved(.origin), accuracy: 1e-9)
        // Half-way is not there: the whole reach lands the foot on the target.
        XCTAssertGreaterThan((half[2].moved(.origin) - Point3(210, 230, 0)).length, 1)
    }

    func testAHeadLooksAtAMovingPoint() throws {
        let look = "\n[look.watch]\npart = \"head\"\nspace = \"world\"\nframe.toward = \"= [200 + t * 100, 340, 100]\"\n"
        let s = try scene(movie.replacingOccurrences(of: "\"arm\"", with: "\"leg\""), props: ["leg": leg(look)])
        guard case .group(let u)? = s.named["a"], case .group(let g)? = s.named["a/head"] else { return XCTFail("no head") }
        for t in [0.0, 0.5, 1.0] {
            let world = try XCTUnwrap(s.skeleton(of: u, at: t)?.world(ofGroup: g))
            let forward = try XCTUnwrap(world.applied(to: Direction3.near).unit)
            let toward = try XCTUnwrap((Point3(200 + t * 100, 340, 100) - world.moved(.origin)).unit)
            XCTAssertEqual(forward.dot(toward), 1, accuracy: 1e-9, "at \(t)")
            // Its up is kept as upright as pointing allows: no lean to either side.
            XCTAssertEqual(world.applied(to: Direction3.right).y, 0, accuracy: 1e-9, "at \(t)")
        }
    }

    func testReachesAndLooksAreRefusedWhereTheyCannotTurn() {
        let movie = self.movie.replacingOccurrences(of: "\"arm\"", with: "\"leg\"")
        let bones = "bones = [\"thigh\", \"shin\", \"foot\"]\ntarget = [0, 0, 0]\n"
        assertRefused(movie, props: ["leg": leg("\n[reach.one]\n\(bones)\n[reach.two]\n\(bones)")],
                      says: "`thigh` is turned by the reach `one` and by the reach `two`")
        assertRefused(movie, props: ["leg": leg("\n[reach.one]\n\(bones)\n[look.see]\npart = \"shin\"\ntoward = [0, 0, 1]\n")],
                      says: "`shin` is turned by the reach `one` and by the look `see`")
        assertRefused(movie, props: ["leg": leg("\n[reach.one]\nbones = [\"thigh\", \"foot\", \"shin\"]\ntarget = [0, 0, 0]\n")],
                      says: "`foot` is not `in` `thigh`")
        assertRefused(movie, props: ["leg": leg("\n[reach.one]\nbones = [\"thigh\", \"shin\", \"toe\"]\ntarget = [0, 0, 0]\n")],
                      says: "names `toe`, which is no part")
        assertRefused(movie, props: ["leg": leg("\n[reach.one]\nbones = [\"thigh\", \"shin\", \"foot\"]\n")],
                      says: "needs `target`")
        assertRefused(movie, props: ["leg": leg("\n[reach.one]\n\(bones)amount = 2\n")], says: "from 0 to 1")
        // A target that reads a part its own reach moves would hang on where it lands.
        assertRefused(movie, props: ["leg": leg("\n[reach.one]\nbones = [\"thigh\", \"shin\", \"foot\"]\nframe.target = \"= [at('foot')[0], 0, 0]\"\n")],
                      says: "reads `foot`, which the reach `one` moves")
        // A target is a point in depth.
        assertRefused(movie, props: ["leg": leg("\n[reach.one]\nbones = [\"thigh\", \"shin\", \"foot\"]\nframe.target = \"= [1, 2]\"\n")],
                      says: "a point in depth")
        // A part cannot take the name.
        assertRefused(movie, props: ["leg": "height = 100\n\n[group.reach]\njoint = [0, 0, 0]\n"], says: "already a name")
        // A flat member has nothing to turn in depth.
        assertRefused(self.movie, props: ["arm": "height = 100\n\n[group.upper]\njoint = [0, 50]\n\n[reach.one]\nbones = [\"upper\", \"upper\", \"upper\"]\ntarget = [0, 0, 0]\n"],
                      says: "a member in depth")
        // A formula that gives the wrong kind only later in the movie is refused when the movie is read, with the moment.
        assertRefused(walking, props: ["leg": leg("\n[reach.one]\nbones = [\"thigh\", \"shin\", \"foot\"]\nframe.target = \"= if t < 0.5 then [210, 230, 0] else [210, 230]\"\n")],
                      says: "a point in depth, `[x, y, z]`, for it, not a point ([210, 230]) at t = 0.50 s (frame 12)")
    }
}
