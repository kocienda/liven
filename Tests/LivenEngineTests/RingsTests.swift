import XCTest
import Metal
import simd
@testable import LivenEngine

/// The `rings` kind by numbers: the Swift twin held to the shader at sample points, a knot deflecting the trunk's
/// rings and turning its fiber, the rings fading to their mean under the pixel, and the seed fixing the field.
final class RingsTests: XCTestCase {
    let base = SIMD3<Float>(0.5, 0.3, 0.15)

    /// A log with every feature: waver, spread, a lean and a bow, sapwood, pores and rays, and a live and a dead knot.
    func log() -> PatternPaint.Rings {
        var r = PatternPaint.Rings()
        r.pith = SIMD3(0, 0, -40)
        r.way = SIMD3(1, 0, 0.1)
        r.lean = 0.05
        r.bend = 0.2
        r.width = 5
        r.spread = 0.5
        r.waver = [0.4, 0.2, 0.1]
        r.latewood = 0.35
        r.latewoodEdge = 0.6
        r.earlyColor = SIMD3(0.6, 0.4, 0.2)
        r.lateColor = SIMD3(0.25, 0.15, 0.08)
        r.sapwood = 50
        r.pores = 30
        r.poreLength = 6
        r.poreDark = 0.5
        r.rays = 24
        r.rayLength = 10
        r.rayDark = 0.4
        r.knots = [.init(along: 10, round: 90, rise: 15, size: 0.4, start: 5, dead: 0),
                   .init(along: -30, round: 60, rise: 0, size: 0.3, start: 8, dead: 30)]
        return r
    }

    /// The shader's rings at each place and footprint, eleven numbers each: color, slope, way, gloss and variance.
    func shaderAnswers(_ words: [SIMD4<Float>], _ places: [(SIMD3<Float>, Float)], seed: UInt32) throws -> [[Float]] {
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice(), "no Metal device")
        let kernel = """
        #include <metal_stdlib>
        using namespace metal;
        \(Shaders.patternMath)
        struct Place { packed_float3 p; float fp; };
        kernel void answer(const device Place *s [[buffer(0)]], device float *out [[buffer(1)]], constant float4 *words [[buffer(2)]],
                           constant uint &count [[buffer(3)]], constant uint &seed [[buffer(4)]], uint i [[thread_position_in_grid]]) {
            KindSample k = pattern_rings(float3(s[i].p), s[i].fp, seed, words, count, float3(\(base.x), \(base.y), \(base.z)));
            float a[11] = { k.color.x, k.color.y, k.color.z, k.slope.x, k.slope.y, k.slope.z, k.way.x, k.way.y, k.way.z, k.gloss, k.variance };
            for (uint j = 0; j < 11u; j++) { out[i * 11 + j] = a[j]; }
        }
        """
        let options = MTLCompileOptions()
        if #available(macOS 15.0, *) { options.mathMode = .safe; options.mathFloatingPointFunctions = .precise }
        let library = try device.makeLibrary(source: kernel, options: options)
        let pipeline = try device.makeComputePipelineState(function: try XCTUnwrap(library.makeFunction(name: "answer")))
        var packed: [Float] = []
        for (p, fp) in places { packed += [p.x, p.y, p.z, fp] }
        let input = try XCTUnwrap(device.makeBuffer(bytes: packed, length: packed.count * 4))
        let output = try XCTUnwrap(device.makeBuffer(length: places.count * 11 * 4))
        let wordBuffer = try XCTUnwrap(device.makeBuffer(bytes: words, length: words.count * 16))
        var count = UInt32(words.count), seed = seed
        let queue = try XCTUnwrap(device.makeCommandQueue())
        let commands = try XCTUnwrap(queue.makeCommandBuffer())
        let encoder = try XCTUnwrap(commands.makeComputeCommandEncoder())
        encoder.setComputePipelineState(pipeline)
        encoder.setBuffer(input, offset: 0, index: 0)
        encoder.setBuffer(output, offset: 0, index: 1)
        encoder.setBuffer(wordBuffer, offset: 0, index: 2)
        encoder.setBytes(&count, length: 4, index: 3)
        encoder.setBytes(&seed, length: 4, index: 4)
        encoder.dispatchThreads(MTLSize(width: places.count, height: 1, depth: 1), threadsPerThreadgroup: MTLSize(width: 64, height: 1, depth: 1))
        encoder.endEncoding()
        commands.commit()
        commands.waitUntilCompleted()
        let floats = output.contents().bindMemory(to: Float.self, capacity: places.count * 11)
        return (0 ..< places.count).map { i in (0 ..< 11).map { floats[i * 11 + $0] } }
    }

    func answers(_ k: PatternField.KindSample) -> [Float] {
        [k.color.x, k.color.y, k.color.z, k.slope.x, k.slope.y, k.slope.z, k.way.x, k.way.y, k.way.z, k.gloss, k.variance]
    }

    /// The Swift twin gives what the shader gives at places through a log with every feature, within the GPU's own
    /// rounding. A place that falls within a float's rounding of a cell's or a ring's edge may land on the other side
    /// on one of the two, so a few in a hundred may differ there and no more.
    func testTheRingsAreTheShadersOwn() throws {
        let words = log().words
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

    /// The trunk's rings are circles about the pith, their year its distance in rings: with no knot, waver or spread,
    /// a place's latewood share is the repeated ramp at that year exactly.
    func testThePlainRingsAreTheirYears() {
        var r = PatternPaint.Rings()
        r.width = 4
        r.latewood = 0.3
        r.latewoodEdge = 1
        r.earlyColor = SIMD3(1, 1, 1)
        r.lateColor = SIMD3(0, 0, 0)
        let words = r.words
        for y in stride(from: Float(1.1), to: 20, by: 0.37) {
            let p = SIMD3<Float>(y * 4, 7, 0)
            let k = PatternField.rings(p, fp: 1e-4, seed: 1, words: words, base: base)
            let frac = y - y.rounded(.down)
            XCTAssertEqual(k.color.x, frac >= 0.7 ? 0 : 1, accuracy: 1e-3, "at year \(y)")
            XCTAssertEqual(simd_length(k.way - SIMD3(0, 1, 0)), 0, accuracy: 1e-5, "the fiber runs along the pith")
        }
    }

    /// A knot deflects the trunk's rings: beside it the field is the trunk's no more, and far from it, on the far
    /// side of the pith, nothing changes. Inside it its own tight rings stand in the trunk's.
    func testAKnotDeflectsTheRings() {
        var plain = PatternPaint.Rings()
        plain.width = 4
        plain.earlyColor = SIMD3(1, 1, 1)
        plain.lateColor = SIMD3(0, 0, 0)
        var knotted = plain
        knotted.knots = [.init(along: 0, round: 0, rise: 0, size: 0.4, start: 0, dead: 0)]
        let (_, u, _) = plain.frame
        let lean = SIMD3<Float>(Float(u.x), Float(u.y), Float(u.z))
        var near = 0, far = 0
        for k in 0 ..< 200 {
            let t = Float(k) / 200
            // Across the knot's axis at 40 px out from the pith, and the same place on the far side.
            let beside = lean * 40 + SIMD3(0, 0, 1) * (t * 40 - 20) + SIMD3(1, 0, 0) * 3
            let opposite = -lean * 40 + SIMD3(0, 0, 1) * (t * 40 - 20)
            let a = PatternField.rings(beside, fp: 0.01, seed: 1, words: plain.words, base: base).color.x
            let b = PatternField.rings(beside, fp: 0.01, seed: 1, words: knotted.words, base: base).color.x
            if abs(a - b) > 0.05 { near += 1 }
            let c = PatternField.rings(opposite, fp: 0.01, seed: 1, words: plain.words, base: base).color
            let d = PatternField.rings(opposite, fp: 0.01, seed: 1, words: knotted.words, base: base).color
            if c != d { far += 1 }
        }
        XCTAssertGreaterThan(near, 40, "the rings beside the knot are moved")
        XCTAssertEqual(far, 0, "nothing on the far side of the pith is")
    }

    /// The fiber runs along the pith, and in a knot along its branch, turned square to the rings between, so it
    /// swirls about a knot.
    func testTheFiberSwirlsRoundAKnot() {
        var r = PatternPaint.Rings()
        r.width = 4
        r.knots = [.init(along: 0, round: 0, rise: 0, size: 0.4, start: 0, dead: 0)]
        let (_, u, _) = r.frame
        let lean = SIMD3<Float>(Float(u.x), Float(u.y), Float(u.z))
        // In the knot, beside its axis along the pith's way: the fiber runs along the branch, not the pith.
        let at = lean * 40 + SIMD3(0, 1, 0) * 6
        let way = PatternField.rings(at, fp: 0.01, seed: 1, words: r.words, base: base).way
        XCTAssertLessThan(abs(simd_dot(way, SIMD3(0, 1, 0))), 0.9, "turned more than 25 degrees from the pith's way")
        XCTAssertEqual(simd_length(way), 1, accuracy: 1e-4)
        let away = PatternField.rings(-lean * 40 + SIMD3(0, 1, 0) * 6, fp: 0.01, seed: 1, words: r.words, base: base).way
        XCTAssertEqual(simd_dot(away, SIMD3(0, 1, 0)), 1, accuracy: 1e-4, "far from the knot it runs along the pith")
    }

    /// A dead knot keeps the radius it had where it died: past its death the trunk's rings abut a stub ringed in
    /// bark, darker than the wood round it.
    func testADeadKnotIsAStubRingedInBark() {
        var r = PatternPaint.Rings()
        r.width = 4
        r.earlyColor = SIMD3(0.6, 0.6, 0.6)
        r.lateColor = SIMD3(0.6, 0.6, 0.6)
        r.knots = [.init(along: 0, round: 0, rise: 0, size: 0.5, start: 0, dead: 20)]
        let (_, u, _) = r.frame
        let lean = SIMD3<Float>(Float(u.x), Float(u.y), Float(u.z))
        // At 40 px out, past its death at 20: the stub's radius is 10, its bark from 10 to 11.2.
        func at(_ off: Float) -> Float {
            PatternField.rings(lean * 40 + SIMD3(0, 0, 1) * off, fp: 0.05, seed: 1, words: r.words, base: base).color.x
        }
        XCTAssertLessThan(at(10.6), 0.3, "the bark is dark")
        XCTAssertEqual(at(16), 0.6, accuracy: 1e-4, "the trunk past it is the trunk's own")
        XCTAssertLessThan(at(2), 0.6, "the stub is darker than the trunk")
    }

    /// Under a pixel wider than a ring the rings are their mean color: latewood's share of a ring laid on earlywood,
    /// with no slope and the faded slope's variance widening the highlight; and the filtered color, averaged across a
    /// ring at a fine footprint, is the same mean.
    func testRingsFadeToTheirMean() {
        var r = PatternPaint.Rings()
        r.width = 4
        r.latewood = 0.3
        r.latewoodEdge = 0.5
        r.earlyColor = SIMD3(1, 1, 1)
        r.lateColor = SIMD3(0, 0, 0)
        let words = r.words
        let a: Float = 0.7 - 0.5 * 0.7, b: Float = 0.7
        let mean = 0.5 * (b - a) + (1 - b)
        let coarse = PatternField.rings(SIMD3(41.3, 3, 0), fp: 400, seed: 1, words: words, base: base)
        XCTAssertEqual(coarse.color.x, 1 - mean, accuracy: 0.02)
        XCTAssertEqual(simd_length(coarse.slope), 0, accuracy: 1e-6)
        XCTAssertGreaterThan(coarse.variance, 0)
        var sum: Float = 0
        let n = 400
        for k in 0 ..< n { sum += PatternField.rings(SIMD3(40 + 4 * Float(k) / Float(n), 0, 0), fp: 0.5, seed: 1, words: words, base: base).color.x }
        XCTAssertEqual(sum / Float(n), 1 - mean, accuracy: 0.02)
    }

    /// Pores and rays fade to their mean darkening under the pixel, so a fine oak is its own color and not a speckle.
    func testPoresAndRaysFadeUnderThePixel() {
        var r = log()
        r.knots = []
        r.waver = []
        r.sapwood = 0
        let words = r.words
        var g = SystemRandomNumberGenerator()
        var spread: [Float] = []
        for _ in 0 ..< 200 {
            let p = SIMD3<Float>(Float.random(in: -40 ... 40, using: &g), Float.random(in: 20 ... 30, using: &g), 0)
            spread.append(PatternField.rings(p, fp: 200, seed: 3, words: words, base: base).color.x)
        }
        XCTAssertLessThan((spread.max() ?? 0) - (spread.min() ?? 0), 0.02, "no speckle when every feature is under the pixel")
    }

    /// A row of pores under the pixel is a darker band in the earlywood where the pores lie, as dark as the pores
    /// sampled one by one average there, and none in the latewood past it.
    func testARowOfPoresIsABandUnderThePixel() {
        var r = PatternPaint.Rings()
        r.width = 8
        r.latewood = 0.3
        r.latewoodEdge = 1
        r.earlyColor = SIMD3(1, 1, 1)
        r.lateColor = SIMD3(1, 1, 1)
        r.pores = 100
        r.poreLength = 6
        r.poreDark = 1
        let words = r.words
        let width: Float = 8
        func at(_ rings: Float, _ round: Float, _ along: Float) -> SIMD3<Float> {
            SIMD3(rings * width * cos(round), along, rings * width * sin(round))
        }
        var g = SystemRandomNumberGenerator()
        // In the band: the pores' darkening averaged one by one, against the band's at a footprint past a pore.
        let n = 20000
        var sum: Float = 0
        for _ in 0 ..< n {
            let p = at(10.3, Float.random(in: 0 ..< 6.2831853, using: &g), Float.random(in: -300 ... 300, using: &g))
            sum += 1 - PatternField.rings(p, fp: 0.01, seed: 2, words: words, base: base).color.x
        }
        let pores = sum / Float(n)
        XCTAssertGreaterThan(pores, 0.03, "the pores darken the earlywood")
        let band = 1 - PatternField.rings(at(10.3, 1.1, 17), fp: 1, seed: 2, words: words, base: base).color.x
        XCTAssertEqual(band, pores, accuracy: 0.2 * pores, "the band is the pores' own mean where they lie")
        // The band does not move as the place moves round or along: it has no speckle.
        for k in 0 ..< 50 {
            let q = at(10.3, Float(k) * 0.37, Float(k) * 11.3)
            XCTAssertEqual(1 - PatternField.rings(q, fp: 1, seed: 2, words: words, base: base).color.x, band, accuracy: 1e-4)
        }
        // Past the pores, in the latewood, the band leaves the wood its own.
        XCTAssertEqual(PatternField.rings(at(10.85, 1.1, 17), fp: 1, seed: 2, words: words, base: base).color.x, 1, accuracy: 1e-4)
        // And under a pixel wider than a ring it is the ring's mean, the band's darkening spread over the ring.
        let ring = 1 - PatternField.rings(at(10.3, 1.1, 17), fp: 40, seed: 2, words: words, base: base).color.x
        XCTAssertGreaterThan(ring, 0)
        XCTAssertLessThan(ring, band)
    }

    /// The same seed gives the same field, and another seed another.
    func testTheSeedFixesTheRings() {
        let words = log().words
        let p = SIMD3<Float>(13, 21, 5)
        XCTAssertEqual(PatternField.rings(p, fp: 0.1, seed: 4, words: words, base: base), PatternField.rings(p, fp: 0.1, seed: 4, words: words, base: base))
        var differ = 0
        for k in 0 ..< 50 {
            let q = p + SIMD3(Float(k), 0, 0)
            if PatternField.rings(q, fp: 0.1, seed: 4, words: words, base: base) != PatternField.rings(q, fp: 0.1, seed: 5, words: words, base: base) { differ += 1 }
        }
        XCTAssertGreaterThan(differ, 25)
    }

    /// A rings pattern lays its numbers out in eleven words and three a knot, at most eight knots.
    func testTheWordsAreLaidOut() {
        var r = log()
        XCTAssertEqual(r.words.count, Shaders.ringsWords + 6)
        r.knots = Array(repeating: r.knots[0], count: 10)
        XCTAssertEqual(r.words.count, Shaders.ringsWords + 24)
        XCTAssertEqual(r.words[8].z, 8)
    }
}
