import XCTest
import simd
@testable import LivenEngine

/// The keys `[B09]` gives `rings`, by numbers: a taper that makes the rings cones, a knot's flow in its own sizes,
/// its rise measured along its own way, its check, and a pore's own size; each the shader's own, and a table that
/// writes none of them laid out as before.
extension RingsTests {
    /// A log with every feature and the new keys: a taper, a knot flow, a pore size and a checked, rising knot.
    func taperedLog() -> PatternPaint.Rings {
        var r = log()
        r.taper = 0.08
        r.knotFlow = 3
        r.poreSize = 1.2
        r.knots[0].check = 0.8
        r.knots[0].rise = 40
        return r
    }

    /// The twin gives what the shader gives with the new keys written, as it does without them.
    func testTheNewKeysAreTheShadersOwn() throws {
        let words = taperedLog().words
        var g = SystemRandomNumberGenerator()
        let places: [(SIMD3<Float>, Float)] = (0 ..< 512).map { _ in
            (SIMD3(Float.random(in: -60 ... 60, using: &g), Float.random(in: -60 ... 60, using: &g), Float.random(in: -20 ... 40, using: &g)),
             Float(pow(2.0, Double.random(in: -4 ... 3, using: &g))))
        }
        let gpu = try shaderAnswers(words, places, seed: 9)
        var differ = 0
        for ((p, fp), shader) in zip(places, gpu) {
            let cpu = answers(PatternField.rings(p, fp: fp, seed: 9, words: words, base: base))
            if zip(cpu, shader).contains(where: { abs($0 - $1) > 2e-3 * max(1, abs($0)) }) { differ += 1 }
        }
        XCTAssertLessThanOrEqual(differ, 10, "places where the twin and the shader differ, of \(places.count)")
    }

    /// With none of the new keys the spare words stay 0, which the shader reads as the rings of before.
    func testTheNewKeysLeftOutLeaveTheWordsAsBefore() {
        let words = log().words
        XCTAssertEqual(words[8].w, 0, "no pore size")
        XCTAssertEqual(words[10].z, 0, "no taper")
        XCTAssertEqual(words[10].w, 0, "no knot flow")
        XCTAssertEqual(words[Shaders.ringsWords + 2].y, 0, "no check")
    }

    /// A taper makes the rings cones: on a face along the pith the trunk's year falls steadily along it, so its rings
    /// cross the face's middle line in one direction only, and either side of that line the same arch stands, moved
    /// along by how much farther from the pith it is over the taper. With no taper the middle line holds one year.
    func testATaperMakesOneCathedral() {
        var r = PatternPaint.Rings()
        r.width = 5
        r.way = SIMD3(1, 0, 0)
        r.taper = 0.1
        let words = r.words
        let h: Float = 80, side: Float = 40
        // The face: z = h above a pith along x, its middle line y = 0.
        func year(_ x: Float, _ y: Float, _ w: [SIMD4<Float>]) -> Float { PatternField.trunkRings(SIMD3(x, y, h), words: w) }
        let along = stride(from: Float(-300), through: 300, by: 2).map { year($0, 0, words) }
        XCTAssertTrue(zip(along, along.dropFirst()).allSatisfy { $1 < $0 }, "the year falls steadily along the face")
        XCTAssertGreaterThan(along.first! - along.last!, 10, "over many rings")
        let shift = ((h * h + side * side).squareRoot() - h) / 0.1
        for x in stride(from: Float(-200), through: 100, by: 7) {
            XCTAssertEqual(year(x + shift, side, words), year(x, 0, words), accuracy: 1e-3, "the arch at \(x) beside the line")
            XCTAssertEqual(year(x + shift, -side, words), year(x, 0, words), accuracy: 1e-3, "and on the other side")
        }
        var plain = r
        plain.taper = 0
        let flat = stride(from: Float(-300), through: 300, by: 10).map { year($0, 0, plain.words) }
        XCTAssertEqual((flat.max() ?? 0) - (flat.min() ?? 0), 0, accuracy: 1e-4, "no taper, one year down the line")
    }

    /// How far a knot reaches on a face square to the pith's lean, 80 px from the pith, along the pith and across it:
    /// where its own darkening stands, the trunk white and the knot's flow small, so its edge is sharp.
    func knotReach(rise: Double, flow: Double) -> (along: Float, across: Float) {
        var r = PatternPaint.Rings()
        r.width = 2
        r.way = SIMD3(0, 1, 0)
        r.earlyColor = SIMD3(1, 1, 1)
        r.lateColor = SIMD3(1, 1, 1)
        r.knotFlow = flow
        r.knots = [.init(along: 0, round: 0, rise: rise, size: 0.25, start: 0, dead: 0)]
        let words = r.words
        let (w, u, v) = r.frame
        let W = SIMD3<Float>(Float(w.x), Float(w.y), Float(w.z)), U = SIMD3<Float>(Float(u.x), Float(u.y), Float(u.z))
        let V = SIMD3<Float>(Float(v.x), Float(v.y), Float(v.z))
        let height: Float = 80
        // The knot's axis meets the face where it has run `height` along the lean.
        let middle = U * height + W * height * Float(tan(rise * .pi / 180))
        func dark(_ p: SIMD3<Float>) -> Bool { PatternField.rings(p, fp: 0.01, seed: 1, words: words, base: base).color.x < 0.97 }
        func reach(_ way: SIMD3<Float>) -> Float {
            var a: Float = 0
            while a < 200, dark(middle + way * a) || dark(middle - way * a) { a += 0.25 }
            return a
        }
        return (reach(W), reach(V))
    }

    /// With `knot_flow` written a knot is measured along its own way, so a face meets it stretched along the pith by
    /// 1 over the sine between the knot's way and the face, at any rise.
    func testAKnotsStretchIsOneOverTheSine() {
        let level = knotReach(rise: 0, flow: 0.05)
        XCTAssertEqual(level.along / level.across, 1, accuracy: 0.08, "a knot square to the face is round on it: \(level)")
        for rise in [30.0, 50.0] {
            let k = knotReach(rise: rise, flow: 0.05)
            let stretch = Float(1 / cos(rise * .pi / 180))
            XCTAssertEqual(k.along / k.across, stretch, accuracy: 0.12 * stretch, "rising \(rise) degrees: \(k)")
        }
    }

    /// The trunk's rings flow round a knot over a reach in its own sizes: written wider, the rings beside it move
    /// farther out from it.
    func testAKnotsFlowReachesInItsOwnSizes() {
        func moved(_ flow: Double) -> Int {
            var plain = PatternPaint.Rings()
            plain.width = 4
            plain.earlyColor = SIMD3(1, 1, 1)
            plain.lateColor = SIMD3(0, 0, 0)
            var knotted = plain
            knotted.knotFlow = flow
            knotted.knots = [.init(along: 0, round: 0, rise: 0, size: 0.2, start: 0, dead: 0)]
            let (_, u, _) = plain.frame
            let lean = SIMD3<Float>(Float(u.x), Float(u.y), Float(u.z))
            // Beside the knot, whose radius is 12 px at 60 px out, from three to six of its radii from its axis.
            var n = 0
            for k in 0 ..< 200 {
                let off = 36 + 36 * Float(k) / 200
                let p = lean * 60 + SIMD3(1, 0, 0) * 2 + SIMD3(0, 0, 1) * off
                let a = PatternField.rings(p, fp: 0.01, seed: 1, words: plain.words, base: base).color.x
                let b = PatternField.rings(p, fp: 0.01, seed: 1, words: knotted.words, base: base).color.x
                if abs(a - b) > 0.05 { n += 1 }
            }
            return n
        }
        let near = moved(0.5), far = moved(6)
        XCTAssertGreaterThan(far, 3 * max(near, 5), "a wide flow moves the rings far from the knot: \(far) against \(near)")
    }

    /// A check is a dark split along the trunk's grain through the knot's heart: on the line it darkens the knot, and
    /// off it nothing changes.
    func testACheckSplitsTheKnot() {
        var r = PatternPaint.Rings()
        r.width = 4
        r.way = SIMD3(0, 1, 0)
        r.earlyColor = SIMD3(0.8, 0.8, 0.8)
        r.lateColor = SIMD3(0.8, 0.8, 0.8)
        r.knotFlow = 0.5
        r.knots = [.init(along: 0, round: 0, rise: 0, size: 0.3, start: 0, dead: 0)]
        var checked = r
        checked.knots[0].check = 1
        let (w, u, _) = r.frame
        let W = SIMD3<Float>(Float(w.x), Float(w.y), Float(w.z)), U = SIMD3<Float>(Float(u.x), Float(u.y), Float(u.z))
        func color(_ p: SIMD3<Float>, _ rings: PatternPaint.Rings) -> Float {
            PatternField.rings(p, fp: 0.05, seed: 1, words: rings.words, base: base).color.x
        }
        // At 60 px out the knot's radius is 18: along the grain through its heart, and across it 10 px off.
        let heart = U * 60
        for a in stride(from: Float(-12), through: 12, by: 3) {
            XCTAssertLessThan(color(heart + W * a, checked), 0.6 * color(heart + W * a, r), "on the check \(a) along")
        }
        let crossWay = simd_cross(U, W)
        XCTAssertEqual(color(heart + crossWay * 10, checked), color(heart + crossWay * 10, r), accuracy: 1e-5, "off the line")
    }

    /// A pore's width is its own length: its row's darkening under the pixel goes with the pore's area, four times
    /// as dark at twice the size.
    func testAPoreTakesItsOwnSize() {
        func band(_ size: Double) -> Float {
            var r = PatternPaint.Rings()
            r.width = 30
            r.latewood = 0.2
            r.latewoodEdge = 1
            r.earlyColor = SIMD3(1, 1, 1)
            r.lateColor = SIMD3(1, 1, 1)
            r.pores = 60
            r.poreSize = size
            r.poreLength = 6
            r.poreDark = 1
            // In the earlywood of the tenth ring, under a pixel wider than a pore.
            return 1 - PatternField.rings(SIMD3(30 * 10.25, 4, 0), fp: 8, seed: 2, words: r.words, base: base).color.x
        }
        let small = band(1), large = band(2)
        XCTAssertGreaterThan(small, 0)
        XCTAssertEqual(large / small, 4, accuracy: 0.6, "small \(small), large \(large)")
    }
}
