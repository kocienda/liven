import XCTest
import LivenEngine
@testable import LivenKit

/// Bingo's turns and transforms, and its readers of a joint: `turning` read as a part's `turn` is, `*` composing
/// with the one on the right done first, `inverse` undoing either, `moved` carrying a point; `joint`, `joint_turn`
/// and `joint_frame` against the scene's skeleton, `joint_seen` where the flat camera draws a joint; and what is
/// refused, arithmetic and comparison on turns, a transform on a key, and a read of a joint a skeleton hangs on.
final class BingoTurnValueTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-turn-values-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func value(_ text: String) throws -> Bingo.Value {
        try Bingo.evaluate(text, in: Bingo.Scope())
    }

    func point3(_ text: String, line: UInt = #line) throws -> Point3 {
        guard case .point3(let x, let y, let z) = try value(text) else {
            XCTFail("`\(text)` gives no point in depth", line: line)
            throw LivenError("no point")
        }
        return Point3(x, y, z)
    }

    func assertNear(_ a: Point3, _ b: Point3, accuracy: Double = 1e-9, line: UInt = #line) {
        XCTAssertEqual(a.x, b.x, accuracy: accuracy, "x", line: line)
        XCTAssertEqual(a.y, b.y, accuracy: accuracy, "y", line: line)
        XCTAssertEqual(a.z, b.z, accuracy: accuracy, "z", line: line)
    }

    func refusal(_ text: String, line: UInt = #line) -> String {
        do {
            let v = try value(text)
            XCTFail("`\(text)` gives \(v)", line: line)
        } catch {
            return "\(error)"
        }
        return ""
    }

    // MARK: - Turns and transforms

    func testTurningAQuarterAboutYTurnsTheViewersWayOntoTheRight() throws {
        assertNear(try point3("= turned(turning([0, 90, 0]), [0, 0, 1])"), Point3(1, 0, 0))
        // About an axis given as a point in depth, the same.
        assertNear(try point3("= turned(turning([0, 1, 0], 90), [0, 0, 1])"), Point3(1, 0, 0))
        // As a part's `turn` reads three degrees.
        guard case .turn(let q) = try value("= turning([10, 20, 30])") else { return XCTFail("no turn") }
        XCTAssertTrue(q.isSame(as: Scene.turn(degrees: [10, 20, 30]), tolerance: 1e-12))
    }

    func testATurnWrittenAsDegreesIsTheSameTurnEvenAtAQuarterAboutY() throws {
        // A quarter about y lets x and z turn about one axis: the degrees written back must still give the turn.
        let cases: [[Double]] = [[10, 90, 0], [0, 90, 0], [35, -90, 20], [10, 20, 30], [-170, 45, 160], [90, 89.99999, -90]]
        for d in cases {
            let q = Scene.turn(degrees: d)
            let back = Scene.turn(degrees: Scene.degrees(of: q))
            for axis in [Direction3.right, .up, .near] {
                XCTAssertEqual((q.turned(axis) - back.turned(axis)).length, 0, accuracy: 1e-6, "\(d)")
            }
        }
        assertNear(try point3("= turned(turning([0, 90, 0]) * turning([10, 0, 0]), [0, 1, 0])"),
                   try point3("= turned(\(try value("= turning([0, 90, 0]) * turning([10, 0, 0])").description), [0, 1, 0])"), accuracy: 1e-9)
    }

    func testTheOldTurnStillGivesDegreesOfAShare() throws {
        XCTAssertEqual(try value("= turn(0.25)"), .number(90))
    }

    func testStarComposesWithTheRightDoneFirst() throws {
        // A quarter about x takes up to the viewer, which a quarter about z leaves where it is.
        assertNear(try point3("= turned(turning([0, 0, 90]) * turning([90, 0, 0]), [0, 1, 0])"), Point3(0, 0, 1))
        // The other order: about z first takes up to the left, which about x leaves where it is.
        assertNear(try point3("= turned(turning([90, 0, 0]) * turning([0, 0, 90]), [0, 1, 0])"), Point3(-1, 0, 0))
        // `turned` of a turn composes as `*` does.
        XCTAssertEqual(try value("= turned(turning([0, 0, 90]), turning([90, 0, 0]))"), try value("= turning([0, 0, 90]) * turning([90, 0, 0])"))
        // Transforms: the turn on the right first, then the move on the left.
        assertNear(try point3("= moved(transform([10, 0, 0], turning([0, 0, 0])) * transform([0, 0, 0], turning([0, 0, 90])), [1, 0, 0])"), Point3(10, 1, 0))
    }

    func testMovedCarriesAPointByATurnThenAMove() throws {
        assertNear(try point3("= moved(transform([1, 2, 3], turning([0, 0, 90])), [1, 0, 0])"), Point3(1, 3, 3))
    }

    func testInverseUndoesATurnAndATransform() throws {
        assertNear(try point3("= turned(turning([10, 20, 30]) * inverse(turning([10, 20, 30])), [4, 5, 6])"), Point3(4, 5, 6), accuracy: 1e-12)
        let m = "transform([1, 2, 3], turning([10, 20, 30]))"
        assertNear(try point3("= moved(inverse(\(m)), moved(\(m), [4, 5, 6]))"), Point3(4, 5, 6), accuracy: 1e-12)
    }

    func testTurnsAndTransformsAreWrittenAsBingoWritesThem() throws {
        XCTAssertEqual(try value("= turning([0, 0, 90])").description, "turning([0, 0, 90])")
        XCTAssertEqual(try value("= transform([1, 2, 3], turning([0, 90, 0]))").description, "transform([1, 2, 3], turning([0, 90, 0]))")
        XCTAssertEqual(ValueText.short(try value("= turning([0, 0, 33.333])")), "turning([0, 0, 33.33])")
        // A turn's value as a table holds one is its three degrees, as a part's `turn` is written.
        let degrees = try XCTUnwrap(try value("= turning([0, 0, 90])").tomlValue as? [Double])
        XCTAssertEqual(degrees[2], 90, accuracy: 1e-9)
    }

    func testArithmeticButStarAndComparisonAreRefused() {
        XCTAssertTrue(refusal("= turning([0, 0, 90]) + turning([0, 0, 90])").contains("takes no arithmetic but `*`"))
        XCTAssertTrue(refusal("= turning([0, 0, 90]) * 2").contains("takes no arithmetic but `*`"))
        XCTAssertTrue(refusal("= turning([0, 0, 90]) * transform([0, 0, 0], turning([0, 0, 0]))").contains("takes no arithmetic but `*`"))
        XCTAssertTrue(refusal("= turning([0, 0, 1]) == turning([0, 0, 1])").contains("not compared"))
        XCTAssertTrue(refusal("= -turning([0, 0, 1])").contains("`inverse` undoes one"))
        XCTAssertTrue(refusal("= turning([0, 0, 1])[0]").contains("to take a part of"))
        XCTAssertTrue(refusal("= turning([0, 0, 0], 90)").contains("an axis that is not `[0, 0, 0]`"))
        XCTAssertTrue(refusal("= moved(turning([0, 0, 1]), [1, 0, 0])").contains("a transform and a point in depth"))
    }

    // MARK: - A member in depth

    /// A shoulder 50 above the member's origin, its upper part turned a quarter about z, and an elbow 40 below it;
    /// `more` is laid in after the member.
    func arm(lower: String = "", more: String = "") -> String {
        """
        height = 100

        [group.upper]
        joint = [0, 50, 0]
        turn = [0, 0, 90]

        [group.lower]
        in = "upper"
        joint = [0, 10, 0]
        turn = [30, 0, 0]
        \(lower)

        [[shape]]
        in = "lower"
        kind = "ball"
        radius = 5
        \(more)
        """
    }

    func movie(_ more: String = "") -> String {
        "size = [400, 400]\nfps = 24\nend = 2\n\n[[shape]]\ncast-member = \"arm\"\nid = \"a\"\nat = [200, 200]\nframe.at = \"= [200 + t * 20, 200]\"\n" + more
    }

    func scene(_ text: String, arm: String) throws -> Scene {
        try Data(arm.utf8).write(to: scratch.appendingPathComponent("props/arm.toml"))
        let at = scratch.appendingPathComponent("s.liven")
        try Data(text.utf8).write(to: at)
        let drawing = try loadDrawing(scene: at)
        return try XCTUnwrap(drawing as? Scene)
    }

    func refused(_ text: String, arm: String, line: UInt = #line) -> String {
        do {
            _ = try scene(text, arm: arm)
            XCTFail("not refused", line: line)
        } catch {
            return "\(error)"
        }
        return ""
    }

    func world(_ s: Scene, _ part: String, at t: Double, line: UInt = #line) throws -> Transform3 {
        guard case .group(let u)? = s.named["a"], case .group(let g)? = s.named["a/\(part)"] else {
            XCTFail("no part `\(part)`", line: line)
            throw LivenError("no part")
        }
        return try XCTUnwrap(try XCTUnwrap(s.skeleton(of: u, at: t), line: line).world(ofGroup: g), line: line)
    }

    func read(_ s: Scene, _ what: String, _ part: String, local: [Double]? = nil, at t: Double) throws -> Bingo.Value {
        guard case .group(let g)? = s.named["a/\(part)"] else { throw LivenError("no part") }
        return try s.jointValue(Bingo.Read(what: what, name: "a/\(part)", copy: nil, offset: 0, local: local), .group(g), parent: nil, at: t)
    }

    func shape(_ s: Scene, _ id: String) throws -> Scene.Actor {
        guard case .shape(let n)? = s.named[id] else { throw LivenError("no shape `\(id)`") }
        return s.actors[n]
    }

    func testJointReadsThePartsJointOffTheSkeleton() throws {
        let s = try scene(movie(), arm: arm())
        for t in [0.0, 0.5, 1.0] {
            for part in ["upper", "lower"] {
                let w = try world(s, part, at: t)
                let p = w.moved(.origin)
                XCTAssertEqual(try read(s, "joint", part, at: t), .point3(p.x, p.y, p.z))
                XCTAssertEqual(try read(s, "world", part, at: t), .point3(p.x, p.y, p.z), "where a part stands in the world is its joint")
                XCTAssertEqual(try read(s, "joint_frame", part, at: t), .transform(w))
                guard case .turn(let q) = try read(s, "joint_turn", part, at: t) else { return XCTFail("no turn") }
                // Its turn takes each of the part's axes where its world takes it, made unit.
                for axis in [Direction3.right, .up, .near] {
                    let along = try XCTUnwrap(w.applied(to: axis).unit)
                    XCTAssertEqual((q.turned(axis) - along).length, 0, accuracy: 1e-12)
                }
            }
        }
        // The elbow swung a quarter to the shoulder's right, moving with the use.
        XCTAssertEqual(try read(s, "joint", "lower", at: 1), .point3(260, 250, 0))
    }

    func testAFormulaReadsAJointByItsScopedNameAndInItsMemberByItsOwn() throws {
        // In the movie, `<use>/<part>`; in the member, the part's own name: both read the same joint.
        let dot = "\n[[shape]]\nid = \"dot\"\nkind = \"rect\"\nat = [0, 0]\nsize = [4, 4]\nframe.opacity = \"= joint('a/lower')[0] / 1000\"\n"
        let mark = "\n[[shape]]\nid = \"mark\"\nkind = \"rect\"\nat = [0, 0]\nsize = [4, 4]\nframe.opacity = \"= joint('lower')[0] / 1000\"\n"
        let s = try scene(movie(dot), arm: arm(more: mark))
        for t in [0.0, 1.0] {
            let elbow = try world(s, "lower", at: t).moved(.origin)
            let fromMovie = try XCTUnwrap(s.framePose(try shape(s, "dot"), t)).0.alpha
            let fromMember = try XCTUnwrap(s.framePose(try shape(s, "a/mark"), t)).0.alpha
            XCTAssertEqual(fromMovie, elbow.x / 1000, accuracy: 1e-12)
            XCTAssertEqual(fromMember, elbow.x / 1000, accuracy: 1e-12)
        }
    }

    func testCompiledAndTreeGiveTheSameJointsAndTurns() throws {
        let dot = "\n[[shape]]\nid = \"dot\"\nkind = \"rect\"\nat = [0, 0]\nsize = [4, 4]\nframe.at = \"= joint_seen('a/lower', turned(joint_turn('a/upper') * turning([0, 0, t * 10]), [0, -10, 0]))\"\nframe.opacity = \"= moved(joint_frame('a/lower'), [0, 0, 1])[2] / 10 + 0.5\"\n"
        let arm = arm(lower: "frame.turn = \"= turning([t * 20, 0, 0]) * turning([0, 5, 0])\"")
        let tree = try FrameKeeping.withheld { try BingoCompiling.withheld { try scene(movie(dot), arm: arm) } }
        let compiled = try BingoCompiling.forced { try scene(movie(dot), arm: arm) }
        for t in [0.0, 0.5, 1.0, 1.5] {
            let a = try XCTUnwrap(tree.framePose(try shape(tree, "dot"), t)).0
            let b = try XCTUnwrap(compiled.framePose(try shape(compiled, "dot"), t)).0
            XCTAssertEqual(a.x, b.x, accuracy: 1e-9)
            XCTAssertEqual(a.y, b.y, accuracy: 1e-9)
            XCTAssertEqual(a.alpha, b.alpha, accuracy: 1e-12)
            XCTAssertNotEqual(a.x, 0)
        }
    }

    func testJointSeenUnderTheFlatCameraIsTheJointsPlaceInTheFrame() throws {
        // A movie with a member in depth and no camera is seen by a bare one, a perspective lens; an orthographic
        // camera projects as the flat lens does, so it is what holds the flat camera's answer.
        let dot = "\n[[shape]]\nid = \"dot\"\nkind = \"rect\"\nat = [0, 0]\nsize = [4, 4]\nframe.at = \"= joint_seen('a/lower')\"\n\n[camera]\nkind = \"orthographic\"\n"
        let s = try scene(movie(dot), arm: arm())
        func near(_ v: Bingo.Value, _ x: Double, _ y: Double, line: UInt = #line) {
            guard case .point(let a, let b) = v else { return XCTFail("\(v) is no point", line: line) }
            XCTAssertEqual(a, x, accuracy: 1e-9, line: line)
            XCTAssertEqual(b, y, accuracy: 1e-9, line: line)
        }
        for t in [0.0, 0.5, 1.0] {
            // The flat world stands the frame on its plane with y up: the frame's place is the joint's x and 400 − y.
            let elbow = try world(s, "lower", at: t).moved(.origin)
            near(try read(s, "joint_seen", "lower", at: t), elbow.x, 400 - elbow.y)
            let p = try XCTUnwrap(s.framePose(try shape(s, "dot"), t)).0
            XCTAssertEqual(p.x, elbow.x, accuracy: 1e-9)
            XCTAssertEqual(p.y, 400 - elbow.y, accuracy: 1e-9)
            // A point of the part's space, carried by its world first.
            let below = try world(s, "lower", at: t).moved(Point3(0, -10, 0))
            near(try read(s, "joint_seen", "lower", local: [0, -10, 0], at: t), below.x, 400 - below.y)
        }
    }

    func testAFrameTurnTakesATurn() throws {
        let written = try scene(movie(), arm: arm(lower: "frame.turn = \"= [30, 0, 0]\""))
        let turned = try scene(movie(), arm: arm(lower: "frame.turn = \"= turning([1, 0, 0], 30)\""))
        XCTAssertTrue(try world(written, "lower", at: 1).moved(Point3(0, -10, 0)).distance(to: try world(turned, "lower", at: 1).moved(Point3(0, -10, 0))) < 1e-9)
    }

    func testAReachWhoseTargetReadsItsOwnEndJointIsRefused() {
        let leg = """
        height = 100

        [group.thigh]
        joint = [0, 100, 0]

        [group.shin]
        in = "thigh"
        joint = [0, 50, 0]

        [group.foot]
        in = "shin"
        joint = [0, 0, 0]

        [[shape]]
        in = "foot"
        kind = "ball"
        radius = 5

        [reach.plant]
        bones = ["thigh", "shin", "foot"]
        space = "world"
        frame.target = "= joint('foot') + [0, -1, 0]"
        """
        let said = refused(movie(), arm: leg)
        XCTAssertTrue(said.contains("reads `foot`, which the reach `plant` moves"), said)
    }

    func testAPartReadingAJointOfItsOwnUseIsRefusedAsALoop() {
        let said = refused(movie(), arm: arm(lower: "frame.turn = \"= turning([0, 0, joint('upper')[0]])\""))
        XCTAssertTrue(said.contains("read") && said.contains("lower"), said)
    }

    func testAJointOfNoPartIsRefused() {
        let dot = "\n[[shape]]\nid = \"dot\"\nkind = \"rect\"\nat = [0, 0]\nsize = [4, 4]\nframe.opacity = \"= joint('dot2')[0]\"\n[[shape]]\nid = \"dot2\"\nkind = \"rect\"\nat = [0, 0]\nsize = [4, 4]\n"
        XCTAssertTrue(refused(movie(dot), arm: arm()).contains("is no part of a use of a member in depth"))
    }

    func testATransformOnAKeyIsRefused() {
        let dot = "\n[[shape]]\nid = \"dot\"\nkind = \"rect\"\nat = \"= transform([0, 0, 0], turning([0, 0, 0]))\"\nsize = [4, 4]\n"
        XCTAssertTrue(refused(movie(dot), arm: arm()).contains("is taken by no key"))
    }
}
