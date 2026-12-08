import XCTest
@testable import LivenKit

/// The anticipating curves, `anticipate` and `anticipate-back`: back by a share of the trip over the first quarter of
/// the time, then out and eased to rest; their table form, its refusals, how each is written back, and a share of 0
/// the plain ease each winds from.
final class AnticipateTests: XCTestCase {
    let steps = (0...2000).map { Double($0) / 2000 }

    /// The least value a curve takes and the time it takes it.
    func least(_ c: Curve) -> (u: Double, v: Double) {
        steps.map { ($0, c.value($0)) }.min { $0.1 < $1.1 }!
    }

    func testTheNamedOnesWindBackByTheLawsShareAtAQuarterOfTheTime() throws {
        for name in ["anticipate", "anticipate-back"] {
            let c = try XCTUnwrap(Curve.named(name))
            let (u, v) = least(c)
            XCTAssertEqual(v, -0.08, accuracy: 1e-9, "`\(name)` goes back by 0.08 of the trip")
            XCTAssertEqual(u, 0.25, accuracy: 1e-9, "`\(name)` is deepest at a quarter of its time")
            XCTAssertEqual(c.value(0), 0)
            XCTAssertEqual(c.value(1), 1, accuracy: 1e-12, "`\(name)` ends on its mark")
        }
    }

    func testTheWindStopsAtItsDeepestAndThenGoesOut() {
        let c = Curve.anticipate(share: 0.08, back: false)
        XCTAssertEqual(c.value(0.249) - c.value(0.25), 0, accuracy: 1e-5, "still at the bottom of the wind")
        XCTAssertGreaterThan(c.value(0.3), c.value(0.25) + 0.05, "and then away fast")
        XCTAssertLessThan(c.value(0.01), 0, "it goes back from the very start")
    }

    func testAnticipateEasesToRestAndTheBackOnePassesItsMark() {
        let plain = Curve.anticipate(share: 0.08, back: false), back = Curve.anticipate(share: 0.08, back: true)
        XCTAssertLessThanOrEqual(steps.map { plain.value($0) }.max()!, 1 + 1e-12, "`anticipate` never passes its mark")
        let most = steps.map { back.value($0) }.max()!
        XCTAssertGreaterThan(most, 1.05, "`anticipate-back` passes its mark as `back` does")
        XCTAssertEqual(back.value(1), 1, accuracy: 1e-12)
    }

    func testAShareOfNoughtIsThePlainEaseItWindsFrom() {
        for u in steps {
            XCTAssertEqual(Curve.anticipate(share: 0, back: false).value(u), Curve.power(.cubic, .out).value(u), accuracy: 1e-12)
            XCTAssertEqual(Curve.anticipate(share: 0, back: true).value(u), Curve.back.value(u), accuracy: 1e-12)
        }
    }

    func testAShareBelowTheNamedOneWindsOverLessOfTheTimeAndRunsOnUnbroken() {
        let (u, v) = least(.anticipate(share: 0.04, back: false))
        XCTAssertEqual(v, -0.04, accuracy: 1e-9)
        XCTAssertEqual(u, 0.125, accuracy: 1e-9, "half the share winds over half the quarter")
        let near = Curve.anticipate(share: 1e-6, back: false), plain = Curve.power(.cubic, .out)
        for u in steps { XCTAssertEqual(near.value(u), plain.value(u), accuracy: 1e-4) }
        let (bigU, bigV) = least(.anticipate(share: 0.3, back: true))
        XCTAssertEqual(bigV, -0.3, accuracy: 1e-9)
        XCTAssertEqual(bigU, 0.25, accuracy: 1e-9, "a share past the named one still winds over a quarter")
    }

    func testTheTableFormGivesTheShare() throws {
        XCTAssertEqual(try Curve.read(["anticipate": 0.12], at: "ease"), .anticipate(share: 0.12, back: false))
        XCTAssertEqual(try Curve.read(["anticipate-back": 0], at: "ease"), .anticipate(share: 0, back: true))
        XCTAssertEqual(try Curve.read("anticipate", at: "ease"), .anticipate(share: 0.08, back: false))
    }

    func testTheTablesRefusals() {
        func refusal(_ value: Any) -> String {
            do { _ = try Curve.read(value, at: "fly.ease"); return "" } catch { return "\(error)" }
        }
        XCTAssertTrue(refusal(["anticipate": 0.6]).contains("`fly.ease.anticipate` is from 0 to 0.5, not 0.6"), refusal(["anticipate": 0.6]))
        XCTAssertTrue(refusal(["anticipate-back": -0.1]).contains("from 0 to 0.5"))
        XCTAssertTrue(refusal(["anticipate": "lots"]).contains("`fly.ease.anticipate` must be a number"))
        XCTAssertTrue(refusal(["anticipate": 0.1, "spring": ["bounce": 0.2]]).contains("{ anticipate = <0 to 0.5> }"))
    }

    func testEachIsWrittenBackAsItWasRead() throws {
        for value: Any in ["anticipate", "anticipate-back", ["anticipate": 0.12], ["anticipate-back": 0.3]] {
            let c = try XCTUnwrap(try Curve.read(value, at: "ease"))
            XCTAssertEqual(try Curve.read(c.written, at: "ease"), c)
        }
        XCTAssertEqual(Curve.anticipate(share: 0.08, back: true).written as? String, "anticipate-back")
        XCTAssertEqual(Curve.anticipate(share: 0.12, back: false).written as? [String: Double], ["anticipate": 0.12])
    }

    func testBothAreListedByLivenCurves() {
        let lines = MotionCatalog.text(curves: MotionCatalog.curves)
        XCTAssertTrue(lines.contains { $0.hasPrefix("anticipate     Winds back") }, lines.joined(separator: "\n"))
        XCTAssertTrue(lines.contains { $0.hasPrefix("anticipate-back Winds back") }, "a name past the column keeps its last letter")
        XCTAssertNotNil(Curve.named("anticipate-back"))
    }
}
