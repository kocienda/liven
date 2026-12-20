import XCTest
import simd
import LivenEngine
@testable import LivenKit

/// `Scene.restBetween`: the rest place from one mesh's part to another's, inside one use and across held uses.
final class HeldSourcesTests: XCTestCase {
    private func rig(_ use: Int, parts: [Int], joints: [Skeleton.Joint]) -> Scene.UseRig {
        Scene.UseRig(use: use, parts: parts, skeleton: Skeleton(joints: joints)!)
    }

    private func assertEqual(_ a: Transform3, _ b: Transform3, accuracy: Double = 1e-12, file: StaticString = #filePath, line: UInt = #line) {
        for c in 0 ..< 4 {
            for r in 0 ..< 4 {
                XCTAssertEqual(a.matrix[c][r], b.matrix[c][r], accuracy: accuracy, "column \(c), row \(r)", file: file, line: line)
            }
        }
    }

    /// Two meshes of one use are placed by the use's rest skeleton alone, exactly as `restPlaced` placed them before
    /// a place could reach across uses.
    func testOneUseIsTheRestSkeletonAlone() throws {
        let joints = [Skeleton.Joint(parent: nil, offset: Direction3(0, 10, 0)),
                      Skeleton.Joint(parent: 0, offset: Direction3(20, 5, -3)),
                      Skeleton.Joint(parent: 1, offset: Direction3(0, -40, 7))]
        let rigs = [4: rig(4, parts: [5, 6, 7], joints: joints)]
        let rest = rigs[4]!.skeleton.worlds(root: .identity, turns: [])
        for (m, n) in [(0, 2), (2, 0), (1, 1), (2, 1)] {
            let between = try XCTUnwrap(Scene.restBetween(Scene.FormPlace(use: 4, part: m), into: Scene.FormPlace(use: 4, part: n), useRigs: rigs))
            XCTAssertTrue(between.uniform)
            XCTAssertEqual(between.place.matrix, (rest[n].inverse! * rest[m]).matrix)
        }
    }

    /// A mesh of a holder two levels up is set down in a held mesh's part space through each rest skeleton and each
    /// held use's group as written, the same chain `workedSkeleton` stands the held use on.
    func testHeldChainComposesThroughEachHolder() throws {
        // The outer use 1 holds use 10 in its part group 3; use 10 holds use 20 in its part group 12.
        var outer = rig(1, parts: [2, 3], joints: [Skeleton.Joint(parent: nil, offset: Direction3(0, 0, 0)),
                                                   Skeleton.Joint(parent: 0, offset: Direction3(0, 50, 10))])
        outer.holder = nil
        var middle = rig(10, parts: [11, 12], joints: [Skeleton.Joint(parent: nil, offset: Direction3(1, 2, 3)),
                                                       Skeleton.Joint(parent: 0, offset: Direction3(4, 0, 0))])
        middle.holder = (use: 1, part: 3)
        middle.heldRoot = .move(Direction3(7, -9, 0)) * .scale(2, 2, 2) * .turn(.y(0.4))
        var inner = rig(20, parts: [21], joints: [Skeleton.Joint(parent: nil, offset: Direction3(0, 0, 5))])
        inner.holder = (use: 10, part: 12)
        inner.heldRoot = .move(Direction3(-3, 1, 0)) * .turn(.x(-0.2))
        let rigs = [1: outer, 10: middle, 20: inner]
        func rest(_ u: Int) -> [Transform3] { rigs[u]!.skeleton.worlds(root: .identity, turns: []) }
        let innerInOuter = rest(1)[1] * middle.heldRoot * rest(10)[1] * inner.heldRoot * rest(20)[0]
        let between = try XCTUnwrap(Scene.restBetween(Scene.FormPlace(use: 1, part: 0), into: Scene.FormPlace(use: 20, part: 0), useRigs: rigs))
        assertEqual(between.place, innerInOuter.inverse! * rest(1)[0])
        XCTAssertTrue(between.uniform)
        // And the other way: the held mesh set down in the holder's part space.
        let back = try XCTUnwrap(Scene.restBetween(Scene.FormPlace(use: 20, part: 0), into: Scene.FormPlace(use: 1, part: 1), useRigs: rigs))
        assertEqual(back.place, rest(1)[1].inverse! * innerInOuter)
        // A held use scaled differently across and down is not uniform, and a loft is read through it by its triangles.
        var stretched = rigs
        stretched[10]!.heldUniform = false
        XCTAssertEqual(Scene.restBetween(Scene.FormPlace(use: 1, part: 0), into: Scene.FormPlace(use: 20, part: 0), useRigs: stretched)?.uniform, false)
        // Two uses no holder joins share no place.
        let apart = [1: outer, 30: rig(30, parts: [31], joints: [Skeleton.Joint(parent: nil, offset: Direction3(0, 0, 0))])]
        XCTAssertNil(Scene.restBetween(Scene.FormPlace(use: 30, part: 0), into: Scene.FormPlace(use: 1, part: 0), useRigs: apart))
    }
}
