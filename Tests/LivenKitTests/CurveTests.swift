import XCTest
@testable import LivenKit

/// The curves an act may name as its `ease`: every name starts at 0 and ends at 1, the act's own curves are the very
/// functions the acts call today, the spring overshoots by its bounce and rests exactly at its end, a bezier is CSS's,
/// and what is not a curve is refused with where it was written.
final class CurveTests: XCTestCase {
    func testEveryNameStartsAtZeroEndsAtOneAndClamps() throws {
        XCTAssertEqual(Curve.names.count, 19)
        for name in Curve.names {
            let c = try XCTUnwrap(Curve.named(name), name)
            XCTAssertEqual(c.value(0), 0, accuracy: 1e-12, name)
            XCTAssertEqual(c.value(1), 1, accuracy: 1e-12, name)
            XCTAssertEqual(c.value(-0.5), c.value(0), name)
            XCTAssertEqual(c.value(1.5), c.value(1), name)
            XCTAssertEqual(c.written as? String, name)
        }
    }

    func testTheHistoricalCurvesAreTheSameFunctions() {
        for i in 0...100 {
            let u = Double(i) / 100
            XCTAssertEqual(Curve.named("out-cubic")!.value(u).bitPattern, outCubic(u).bitPattern)
            XCTAssertEqual(Curve.named("in-cubic")!.value(u).bitPattern, inCubic(u).bitPattern)
            XCTAssertEqual(Curve.named("in-out-cubic")!.value(u).bitPattern, inOutCubic(u).bitPattern)
            XCTAssertEqual(Curve.named("back")!.value(u).bitPattern, outBack(u).bitPattern)
            XCTAssertEqual(Curve.named("linear")!.value(u).bitPattern, clamp(u).bitPattern)
        }
    }

    func testTheSpringOvershootsByItsBounceAndRestsAtItsEnd() {
        let samples = (0...10_000).map { Double($0) / 10_000 }
        let spring = Curve.spring(bounce: 0.25)
        XCTAssertEqual(samples.map(spring.value).max()!, 1.25, accuracy: 2e-3)
        XCTAssertEqual(spring.value(1), 1)
        XCTAssertLessThanOrEqual(samples.map(Curve.spring(bounce: 0).value).max()!, 1)
        XCTAssertEqual(Curve.named("spring-soft"), .spring(bounce: 0.1))
        XCTAssertEqual(Curve.named("spring-snappy"), .spring(bounce: 0.4))
        XCTAssertEqual(Curve.spring(bounce: 0.3).written as? [String: [String: Double]], ["spring": ["bounce": 0.3]])
    }

    func testABezierIsCSS() {
        let ease = Curve.bezier(0.42, 0, 0.58, 1)
        XCTAssertEqual(ease.value(0.5), 0.5, accuracy: 1e-6)
        var last = 0.0
        for i in 0...200 {
            let v = ease.value(Double(i) / 200)
            XCTAssertGreaterThanOrEqual(v, last - 1e-12)
            last = v
        }
        let line = Curve.bezier(0, 0, 1, 1)
        for i in 0...100 { XCTAssertEqual(line.value(Double(i) / 100), Double(i) / 100, accuracy: 1e-6) }
        // A y past 1 overshoots, as CSS's does.
        XCTAssertGreaterThan((0...100).map { Curve.bezier(0.3, 1.6, 0.6, 1).value(Double($0) / 100) }.max()!, 1)
    }

    func testReadGivesEachForm() throws {
        XCTAssertNil(try Curve.read(nil, at: "shape[0].fly.ease"))
        XCTAssertEqual(try Curve.read("bounce", at: "e"), .bounce)
        XCTAssertEqual(try Curve.read("in-out-expo", at: "e"), .power(.expo, .inOut))
        XCTAssertEqual(try Curve.read([0.25, 0.1, 0.25, 1] as [Any], at: "e"), .bezier(0.25, 0.1, 0.25, 1))
        XCTAssertEqual(try Curve.read(["spring": ["bounce": 0.3]], at: "e"), .spring(bounce: 0.3))
        XCTAssertEqual(try Curve.read(["spring": [String: Any]()], at: "e"), .spring(bounce: 0.25))
    }

    func testReadRefusesWhatIsNotACurve() {
        let path = "shape[3].fly.ease"
        let bad: [Any] = ["nope", [1, 2, 3] as [Any], [1.2, 0, 0.5, 1] as [Any], ["spring": ["bounce": 2]],
                          ["spring": ["bounce": 0.2, "mass": 1]], ["bounce": 1], 3]
        for value in bad {
            XCTAssertThrowsError(try Curve.read(value, at: path), "\(value)") { error in
                XCTAssertTrue("\(error)".contains(path), "\(error)")
            }
        }
        XCTAssertThrowsError(try Curve.read("nope", at: path)) { error in
            XCTAssertTrue("\(error)".contains("spring-snappy"), "the error lists the names: \(error)")
        }
    }
}
