import XCTest
import simd
import LivenEngine

/// The skeleton's math by numbers: a chain worked out against matrices multiplied by hand, a reach of two bones and a
/// look. It is the engine's public surface, so nothing here is `@testable`.
final class SkeletonTests: XCTestCase {
    private func assertEqual(_ a: Point3, _ b: Point3, accuracy: Double = 1e-9, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(a.x, b.x, accuracy: accuracy, "x", file: file, line: line)
        XCTAssertEqual(a.y, b.y, accuracy: accuracy, "y", file: file, line: line)
        XCTAssertEqual(a.z, b.z, accuracy: accuracy, "z", file: file, line: line)
    }

    private func assertEqual(_ a: Direction3, _ b: Direction3, accuracy: Double = 1e-9, file: StaticString = #filePath, line: UInt = #line) {
        assertEqual(.origin + a, .origin + b, accuracy: accuracy, file: file, line: line)
    }

    private func place(_ t: Transform3) -> Point3 { t.moved(.origin) }

    private let degree = Double.pi / 180

    // MARK: Forward

    func testAChainIsItsMatricesMultipliedInOrder() throws {
        // A shoulder, an elbow and a wrist, each with an offset from its parent and a turn about another axis.
        let skeleton = try XCTUnwrap(Skeleton(joints: [
            .init(parent: nil, offset: Direction3(10, 20, 0)),
            .init(parent: 0, offset: Direction3(0, -30, 0)),
            .init(parent: 1, offset: Direction3(0, -25, 5)),
        ]))
        let turns = [Turn3.z(30 * degree), Turn3.x(-40 * degree), Turn3.y(15 * degree)]
        let root = Transform3.move(Direction3(100, 0, -50)) * .turn(.y(90 * degree)) * .scale(2)
        let worlds = skeleton.worlds(root: root, turns: turns)

        let shoulder = root * .move(Direction3(10, 20, 0)) * .turn(turns[0])
        let elbow = shoulder * .move(Direction3(0, -30, 0)) * .turn(turns[1])
        let wrist = elbow * .move(Direction3(0, -25, 5)) * .turn(turns[2])
        for (got, want) in zip(worlds, [shoulder, elbow, wrist]) {
            for c in 0..<4 {
                for r in 0..<4 { XCTAssertEqual(got.matrix[c][r], want.matrix[c][r], accuracy: 1e-9) }
            }
        }
        // And by hand once more, the wrist's place: the root's scale and turn carry every offset below it.
        let elbowAt = place(root) + root.applied(to: Direction3(10, 20, 0) + turns[0].turned(Direction3(0, -30, 0)))
        assertEqual(place(worlds[1]), elbowAt)
        // A joint's base is its world before its own turn.
        let base = skeleton.base(of: 2, root: root, worlds: worlds)
        assertEqual(place(base), place(worlds[2]))
        assertEqual(place(base * .move(.up)), place(elbow * .move(Direction3(0, -24, 5))))
    }

    func testAParentAfterItsChildIsRefused() {
        XCTAssertNil(Skeleton(joints: [.init(parent: 1, offset: .up), .init(parent: nil, offset: .up)]))
        XCTAssertNil(Skeleton(joints: [.init(parent: 0, offset: .up)]))
        XCTAssertNotNil(Skeleton(joints: []))
    }

    func testTurnsPastTheListAreNoTurn() throws {
        let skeleton = try XCTUnwrap(Skeleton(joints: [.init(parent: nil, offset: .up), .init(parent: 0, offset: .right)]))
        let worlds = skeleton.worlds(root: .identity, turns: [.z(.pi / 2)])
        assertEqual(place(worlds[1]), Point3(0, 2, 0))
    }

    // MARK: Reach

    /// A leg: a hip at the root, a knee 40 below it and an ankle 36 below that.
    private let leg = Skeleton(joints: [
        .init(parent: nil, offset: .zero),
        .init(parent: 0, offset: Direction3(0, -40, 0)),
        .init(parent: 1, offset: Direction3(0, -36, 0)),
    ])!

    private func solved(root: Transform3, target: Point3, bend: Direction3 = .near,
                        own: [Turn3] = [.none, .none, .none]) -> [Transform3] {
        let first = leg.worlds(root: root, turns: own)
        let base = leg.base(of: 0, root: root, worlds: first)
        let (upper, lower) = Reach.solve(base: base, upperTurn: own[0], lowerTurn: own[1],
                                         lowerOffset: leg.joints[1].offset, endOffset: leg.joints[2].offset,
                                         target: target, bend: bend)
        return leg.worlds(root: root, turns: [upper, lower, own[2]])
    }

    func testAReachLandsItsEndOnATargetItCanReach() {
        let root = Transform3.move(Direction3(5, 100, -3)) * .turn(.y(0.7))
        for target in [Point3(20, 40, 10), Point3(-10, 50, -20), Point3(5, 30, -3), Point3(30, 95, 0)] {
            let worlds = solved(root: root, target: target)
            assertEqual(place(worlds[2]), target)
            // Each bone keeps its length.
            XCTAssertEqual(place(worlds[0]).distance(to: place(worlds[1])), 40, accuracy: 1e-9)
            XCTAssertEqual(place(worlds[1]).distance(to: place(worlds[2])), 36, accuracy: 1e-9)
        }
    }

    func testAReachUnderAScaledRootLandsInTheWorld() {
        let root = Transform3.move(Direction3(0, 200, 0)) * .scale(2.5)
        let target = Point3(40, 60, 30)
        let worlds = solved(root: root, target: target)
        assertEqual(place(worlds[2]), target)
        XCTAssertEqual(place(worlds[0]).distance(to: place(worlds[1])), 100, accuracy: 1e-9)
    }

    func testAnUnreachableTargetStraightensTheTwoTowardIt() {
        let target = Point3(0, -200, 50)
        let worlds = solved(root: .identity, target: target)
        let hip = place(worlds[0]), end = place(worlds[2])
        XCTAssertEqual(hip.distance(to: end), 76 - Reach.slack, accuracy: 1e-9)
        // On the line to the target.
        let way = (target - hip).unit!
        assertEqual((end - hip).unit!, way)
        // Nearly straight: the knee sits all but on that line.
        let knee = place(worlds[1])
        XCTAssertLessThan(((knee - hip) - way * (knee - hip).dot(way)).length, 0.5)
    }

    func testTheMiddleJointBendsTowardItsWay() {
        let target = Point3(0, -60, 0)
        for bend in [Direction3.near, -Direction3.near, Direction3.right] {
            let worlds = solved(root: .identity, target: target, bend: bend)
            let knee = place(worlds[1])
            // The knee stands off the hip-to-target line on the side `bend` gives, and only that way.
            XCTAssertGreaterThan((knee - .origin).dot(bend), 1)
            let square = bend.cross(.up)
            XCTAssertEqual((knee - .origin).dot(square), 0, accuracy: 1e-9)
            assertEqual(place(worlds[2]), target)
        }
    }

    func testAReachKeepsATwistItsBoneWasGiven() {
        // The upper bone twisted about its own length: the reach turns it the shortest way, so the twist stays.
        let twist = Turn3(about: Direction3(0, -1, 0), by: 0.6)
        let target = Point3(10, -50, 20)
        let worlds = solved(root: .identity, target: target, own: [twist, .none, .none])
        assertEqual(place(worlds[2]), target)
        let plain = solved(root: .identity, target: target)
        XCTAssertFalse(Turn3(simd_quatd(worlds[0].matrix)).isSame(as: Turn3(simd_quatd(plain[0].matrix)), tolerance: 1e-6))
    }

    // MARK: Look

    func testALookPointsForwardAtItsTargetAndKeepsUpUpright() {
        let base = Transform3.move(Direction3(10, 150, 0)) * .turn(.y(0.3))
        let forward = Direction3.near, up = Direction3.up
        for toward in [Point3(100, 160, 200), Point3(-50, 100, 40), Point3(10, 150, -80)] {
            let turn = Look.turn(base: base, own: .none, forward: forward, up: up, toward: toward)
            let world = base * .turn(turn)
            let pointed = world.applied(to: forward).unit!
            assertEqual(pointed, (toward - place(world)).unit!)
            // `up` stays in the plane of the parent's up and the way to the target: no roll.
            let worldUp = world.applied(to: up)
            let plane = base.applied(to: up).cross(pointed)
            XCTAssertEqual(worldUp.dot(plane), 0, accuracy: 1e-9)
            XCTAssertGreaterThan(worldUp.dot(base.applied(to: up)), 0)
        }
    }

    func testALookIsHeldToItsLimit() {
        let own = Turn3.none
        let toward = Point3(100, 0, 0)
        let free = Look.turn(base: .identity, own: own, forward: .near, up: .up, toward: toward)
        XCTAssertEqual(free.angle, .pi / 2, accuracy: 1e-9)
        let held = Look.turn(base: .identity, own: own, forward: .near, up: .up, toward: toward, limit: 30 * degree)
        XCTAssertEqual((own.inverse * held).angle, 30 * degree, accuracy: 1e-9)
        // Held the short way toward the free look: forward swings toward the target and no further.
        let pointed = held.turned(Direction3.near)
        XCTAssertEqual(pointed.x, sin(30 * degree), accuracy: 1e-9)
        XCTAssertEqual(pointed.z, cos(30 * degree), accuracy: 1e-9)
    }

    func testALookStraightUpTurnsTheShortestWay() {
        let turn = Look.turn(base: .identity, own: .none, forward: .near, up: .up, toward: Point3(0, 50, 0))
        assertEqual(turn.turned(Direction3.near), .up)
    }
}
