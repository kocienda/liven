import XCTest
import simd
@testable import LivenEngine

/// The weave drawn as threads (`[B11]`), by numbers: the twin held to the shader, a twill at its written angle with
/// one pick a thread and no steps of a whole thread, the weft in flecks the seed scatters, the rib a feature of its
/// own that outlives the thread, the mean the detail's average, the round fitted to a whole count of threads so the
/// seam meets, and a weave that is not drawn as threads laid out and drawn as before.
extension WeaveTests {
    /// A denim drawn as threads: a three-one twill at 63 degrees, flecks and a rib, and every other feature.
    func threadDenim() -> PatternPaint.Weave {
        var w = denim()
        w.threads = true
        w.angle = 63
        w.flecks = 0.7
        w.rib = 0.6
        return w
    }

    /// A bare twill drawn as threads, black warp and white weft, flat, so a dip shows white and a float black.
    func bareTwill(angle: Double = 45, count: Double = 3) -> PatternPaint.Weave {
        var w = PatternPaint.Weave()
        w.cross = .twill
        w.count = count
        w.angle = angle
        w.pitch = 10
        w.warpColor = SIMD3(0, 0, 0)
        w.weftColor = SIMD3(1, 1, 1)
        w.profile = 0
        w.threads = true
        return w
    }

    func sampleWords(_ p: SIMD3<Float>, _ words: [SIMD4<Float>], fp: Float = 0.01, seed: UInt32 = 1) -> PatternField.KindSample {
        PatternField.weave(p, fp: fp, seed: seed, words: words, base: base)
    }

    /// The twin gives what the shader gives across a twill, a left-hand twill, a satin and a fitted twill drawn as
    /// threads.
    func testThreadsAreTheShadersOwn() throws {
        var left = threadDenim()
        left.angle = -55
        var satin = threadDenim()
        satin.cross = .satin
        satin.count = 6
        var fitted = threadDenim().words
        fitted[4].z = 40
        var g = SystemRandomNumberGenerator()
        for (name, words) in [("twill", threadDenim().words), ("left", left.words), ("satin", satin.words), ("fitted", fitted)] {
            let places: [(SIMD3<Float>, Float)] = (0 ..< 384).map { _ in
                (SIMD3(Float.random(in: -200 ... 200, using: &g), Float.random(in: -200 ... 200, using: &g), 0),
                 Float(pow(2.0, Double.random(in: -4 ... 5, using: &g))))
            }
            let gpu = try shaderAnswers(words, places, seed: 9)
            var differ = 0
            for ((p, fp), shader) in zip(places, gpu) {
                let cpu = answers(sampleWords(p, words, fp: fp, seed: 9))
                if zip(cpu, shader).contains(where: { abs($0 - $1) > 2e-3 * max(1, abs($0)) }) { differ += 1 }
            }
            XCTAssertLessThanOrEqual(differ, 8, "\(name): places where the twin and the shader differ, of \(places.count)")
        }
    }

    /// A weave not drawn as threads keeps its four words and its picture; drawn as threads it takes six, a plain
    /// weave among them, which still draws its cells.
    func testTheWordsAsBeforeUnlessDrawnAsThreads() {
        for w in [denim(), plain(profile: 0.5)] {
            XCTAssertEqual(w.words.count, Shaders.weaveWords)
            var t = w
            t.threads = true
            XCTAssertEqual(t.words.count, Shaders.weaveThreadWords)
        }
        var p = plain(profile: 0.5)
        let before = p.words
        p.threads = true
        let places = (0 ..< 200).map { SIMD3<Float>(Float($0) * 1.37 - 120, Float($0 % 17) * 3.1 - 20, 0) }
        for q in places {
            XCTAssertEqual(sampleWords(q, before).color, sampleWords(q, p.words).color, "a plain weave draws its cells at \(q)")
        }
    }

    /// The column a pick lies in down which a twill's dip comes: each thread's dip one pick on from the thread before,
    /// a pick `pitch` times the tangent of its angle, so the line runs at its written angle, not at the nearest whole
    /// step; and the dip is one pick of the repeat, the rest float.
    func testATwillRunsAtItsAngleOnePickAThread() {
        for angle in [30.0, 45, 63, 75, -63] {
            let w = bareTwill(angle: angle)
            let pick = Float(10 * tan(abs(angle) * .pi / 180))
            func dipStart(column: Int) -> Float? {
                let x = Float(column) * 10 + 5
                var y: Float = 0
                var was = sampleWords(SIMD3(x, -0.01, 0), w.words).color.x > 0.5
                while y < 4 * pick + 1 {
                    let now = sampleWords(SIMD3(x, y, 0), w.words).color.x > 0.5
                    if now && !was { return y }
                    was = now
                    y += pick / 200
                }
                return nil
            }
            let starts = (0 ..< 6).compactMap { dipStart(column: $0) }
            XCTAssertEqual(starts.count, 6, "\(angle)°: a dip in every column")
            let step: Float = angle < 0 ? -pick : pick
            for k in 1 ..< starts.count {
                var d = starts[k] - starts[k - 1] - step
                d -= 4 * pick * (d / (4 * pick)).rounded()
                XCTAssertEqual(d, 0, accuracy: pick / 50, "\(angle)°: column \(k) dips one pick on")
            }
            let column = (0 ..< 400).map { sampleWords(SIMD3(25, Float($0) / 100 * 4 * pick, 0), w.words).color.x > 0.5 }
            XCTAssertEqual(Float(column.filter { $0 }.count) / 400, 0.25, accuracy: 0.01, "\(angle)°: one pick in four shows the weft")
        }
    }

    /// A float stands round across its thread and rises smoothly from its dips: its slope runs on with no jump along
    /// it, and across it is lit one side and shaded the other.
    func testAFloatIsRoundWithNoSteps() {
        var w = bareTwill(angle: 63)
        w.profile = 1
        let pick = Float(10 * tan(63 * Double.pi / 180))
        // Column 1 dips at its third pick, so its float runs from its fourth pick over three.
        let along = (0 ... 800).map { sampleWords(SIMD3(14, (3.02 + Float($0) / 800 * 2.96) * pick, 0), w.words).slope.y }
        for k in 1 ..< along.count {
            XCTAssertLessThan(abs(along[k] - along[k - 1]), 0.05, "no jump along the float at \(k)")
        }
        XCTAssertGreaterThan(along.first ?? 0, 0, "rising out of the dip before it")
        XCTAssertLessThan(along.last ?? 0, 0, "and falling into the dip after it")
        let left = sampleWords(SIMD3(12, pick * 4.5, 0), w.words).slope.x
        let right = sampleWords(SIMD3(18, pick * 4.5, 0), w.words).slope.x
        XCTAssertLessThan(left * right, 0, "round across: one side falls and the other rises")
    }

    /// With flecks the weft shows in some dips whole and in others hidden under the warp beside it, scattered by the
    /// seed; with none every dip shows it whole.
    func testFlecksScatterTheWeft() {
        var w = bareTwill(angle: 45)
        let dips: [SIMD3<Float>] = (0 ..< 60).map { c in
            let jd = ((c - 3) % 4 + 4) % 4
            return SIMD3(Float(c) * 10 + 5, (Float(jd) + 0.5) * 10, 0)
        }
        XCTAssertTrue(dips.allSatisfy { sampleWords($0, w.words).color.x > 0.999 }, "every dip whole with no flecks")
        w.flecks = 1
        let shown = dips.map { sampleWords($0, w.words, seed: 3).color.x }
        XCTAssertGreaterThan(shown.filter { $0 > 0.7 }.count, 10, "some dips show much of the weft")
        XCTAssertGreaterThan(shown.filter { $0 < 0.3 }.count, 10, "and some hide most of it")
        XCTAssertNotEqual(shown, dips.map { sampleWords($0, w.words, seed: 4).color.x }, "the seed scatters them")
    }

    /// Under the pixel the threads are their mean, the average of their detail with flecks and a rib; and between
    /// the thread's size and the rib's the rib still lightens its crest and darkens its groove, with its way, which
    /// a thread's whole way gives way to.
    func testTheMeanAndTheRibThatOutlivesTheThread() {
        for cross in [PatternPaint.Weave.Cross.twill, .satin] {
            var w = threadDenim()
            w.cross = cross
            w.slubs = 0
            w.streaks = 0
            w.fuzz = 0
            w.rib = 0
            var sum = SIMD3<Float>.zero
            let n = 240
            let span = Float(w.pitch) * 40
            for a in 0 ..< n {
                for b in 0 ..< n {
                    sum += sample(SIMD3((Float(a) + 0.5) / Float(n) * span, (Float(b) + 0.5) / Float(n) * span * 2, 0), w).color
                }
            }
            let average = sum / Float(n * n)
            let mean = sample(SIMD3(1, 1, 0), w, fp: 1000).color
            XCTAssertEqual(simd_distance(average, mean), 0, accuracy: 6e-3, "\(cross): average \(average), mean \(mean)")
        }
        var w = threadDenim()
        w.slubs = 0
        w.streaks = 0
        w.fuzz = 0
        let pick = Float(5 * tan(63 * Double.pi / 180))
        // The thread under the pixel (5 px at 4 px a pixel), the rib still whole (its width over 4 pixels at 0.6).
        let fp: Float = 0.6 * 4.6
        let across = (0 ..< 40).map { k in sample(SIMD3(0, Float(k) / 40 * 4 * pick, 0), w, fp: fp).color.z }
        XCTAssertGreaterThan((across.max() ?? 0) - (across.min() ?? 0), 0.02, "the rib still shades its color")
        let way = sample(SIMD3(1, 1, 0), w, fp: fp).way
        XCTAssertEqual(simd_length(way), 1, accuracy: 1e-5, "a way of its own")
        XCTAssertEqual(abs(way.y / way.x), pick / 5, accuracy: 1e-3, "along the twill's line")
        w.rib = 0
        let flat = (0 ..< 40).map { k in sample(SIMD3(0, Float(k) / 40 * 4 * pick, 0), w, fp: fp * 4).color.z }
        XCTAssertEqual((flat.max() ?? 0) - (flat.min() ?? 0), 0, accuracy: 1e-4, "with no rib, its mean alone")
    }

    /// Fitted round a ring, the count of threads is a whole count of repeats, the nearest to the widest ring, and the
    /// weave at a place and a whole round on is the same thread, streaks, slubs and flecks and all; turned off the
    /// square, not drawn as threads or not fitted it is as it was.
    func testTheRoundIsFittedToAWholeCountOfThreads() {
        var paint = PatternPaint(kind: .weave, onSurface: true, seed: 5)
        paint.words = threadDenim().words
        let fitted = paint.fitted(round: 1000)
        let count = Int(fitted.words[4].z)
        XCTAssertEqual(count % 4, 0, "a whole count of repeats of four")
        XCTAssertEqual(count, 200, "the nearest to 1,000 px at 5 px a thread")
        XCTAssertEqual(fitted.round, 1000, accuracy: 1e-9)
        let odd = paint.fitted(round: 1013)
        XCTAssertEqual(Int(odd.words[4].z), 204)
        XCTAssertEqual(odd.round, 1020, accuracy: 1e-9)
        var scaled = paint
        scaled.scale = 2
        XCTAssertEqual(Int(scaled.fitted(round: 1000).words[4].z), 100, "lengths scaled with the weave")
        var turned = paint
        turned.turn = 30
        XCTAssertEqual(turned.fitted(round: 1000), turned, "off the square, not fitted")
        turned.turn = 180
        XCTAssertNotEqual(turned.fitted(round: 1000).round, 0, "half round, fitted")
        var cells = paint
        cells.words = denim().words
        XCTAssertEqual(cells.fitted(round: 1000), cells, "not drawn as threads, not fitted")
        var shell = paint
        shell.fits = false
        XCTAssertEqual(shell.fitted(round: 1000), shell, "a shell's is never fitted")
        XCTAssertEqual(paint.fitted(round: nil), paint, "with no closed ring, not fitted")
        let words = fitted.words
        let round = Float(fitted.round)
        for k in 0 ..< 200 {
            let p = SIMD3<Float>(Float(k) * 0.731 - 2, Float(k) * 2.9 - 300, 0)
            let a = sampleWords(p, words, seed: 7), b = sampleWords(p + SIMD3(round, 0, 0), words, seed: 7)
            XCTAssertEqual(simd_distance(a.color, b.color), 0, accuracy: 1e-4, "the same thread a round on at \(p)")
            XCTAssertEqual(simd_distance(a.slope, b.slope), 0, accuracy: 1e-4)
        }
    }
}
