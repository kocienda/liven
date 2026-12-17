import XCTest
import Metal
import simd
@testable import LivenEngine

/// The `weave` kind by numbers: the Swift twin held to the shader at sample points, the rule that says which thread
/// is on top for a plain weave, a twill and a satin, the thread standing round across itself, the weave's exact mean
/// under the pixel and as the average of its detail, its way along the thread on top, and its fuzz's sheen.
final class WeaveTests: XCTestCase {
    let base = SIMD3<Float>(0.6, 0.5, 0.4)
    let blue = SIMD3<Double>(0.05, 0.1, 0.35)
    let white = SIMD3<Double>(0.9, 0.9, 0.85)

    /// A denim with every feature: a three-one twill, slubs, streaks and fuzz.
    func denim() -> PatternPaint.Weave {
        var w = PatternPaint.Weave()
        w.cross = .twill
        w.count = 3
        w.pitch = 5
        w.warpColor = blue
        w.weftColor = white
        w.profile = 0.8
        w.slubs = 0.6
        w.streaks = 0.5
        w.fuzz = 0.4
        return w
    }

    func plain(profile: Double = 0) -> PatternPaint.Weave {
        var w = PatternPaint.Weave()
        w.pitch = 10
        w.warpColor = SIMD3(0, 0, 0)
        w.weftColor = SIMD3(1, 1, 1)
        w.profile = profile
        return w
    }

    func sample(_ p: SIMD3<Float>, _ w: PatternPaint.Weave, fp: Float = 0.01, seed: UInt32 = 1) -> PatternField.KindSample {
        PatternField.weave(p, fp: fp, seed: seed, words: w.words, base: base)
    }

    /// The shader's weave at each place and footprint, twelve numbers each: color, slope, way, gloss, variance and sheen.
    func shaderAnswers(_ words: [SIMD4<Float>], _ places: [(SIMD3<Float>, Float)], seed: UInt32) throws -> [[Float]] {
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice(), "no Metal device")
        let kernel = """
        #include <metal_stdlib>
        using namespace metal;
        \(Shaders.patternMath)
        struct Place { packed_float3 p; float fp; };
        kernel void answer(const device Place *s [[buffer(0)]], device float *out [[buffer(1)]], constant float4 *words [[buffer(2)]],
                           constant uint &count [[buffer(3)]], constant uint &seed [[buffer(4)]], uint i [[thread_position_in_grid]]) {
            KindSample k = pattern_weave(float3(s[i].p), s[i].fp, seed, words, count, float3(\(base.x), \(base.y), \(base.z)));
            float a[12] = { k.color.x, k.color.y, k.color.z, k.slope.x, k.slope.y, k.slope.z, k.way.x, k.way.y, k.way.z, k.gloss, k.variance, k.sheen };
            for (uint j = 0; j < 12u; j++) { out[i * 12 + j] = a[j]; }
        }
        """
        let options = MTLCompileOptions()
        if #available(macOS 15.0, *) { options.mathMode = .safe; options.mathFloatingPointFunctions = .precise }
        let library = try device.makeLibrary(source: kernel, options: options)
        let pipeline = try device.makeComputePipelineState(function: try XCTUnwrap(library.makeFunction(name: "answer")))
        var packed: [Float] = []
        for (p, fp) in places { packed += [p.x, p.y, p.z, fp] }
        let input = try XCTUnwrap(device.makeBuffer(bytes: packed, length: packed.count * 4))
        let output = try XCTUnwrap(device.makeBuffer(length: places.count * 12 * 4))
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
        let floats = output.contents().bindMemory(to: Float.self, capacity: places.count * 12)
        return (0 ..< places.count).map { i in (0 ..< 12).map { floats[i * 12 + $0] } }
    }

    func answers(_ k: PatternField.KindSample) -> [Float] {
        [k.color.x, k.color.y, k.color.z, k.slope.x, k.slope.y, k.slope.z, k.way.x, k.way.y, k.way.z, k.gloss, k.variance, k.sheen]
    }

    /// The Swift twin gives what the shader gives at places across a denim, a satin and a steep twill, within the
    /// GPU's own rounding; a place within a float's rounding of a cell's edge may land on the other side on one.
    func testTheWeaveIsTheShadersOwn() throws {
        var satin = denim()
        satin.cross = .satin
        satin.count = 6
        var steep = denim()
        steep.angle = -70
        var g = SystemRandomNumberGenerator()
        for (name, weave) in [("denim", denim()), ("satin", satin), ("steep", steep)] {
            let words = weave.words
            let places: [(SIMD3<Float>, Float)] = (0 ..< 384).map { _ in
                (SIMD3(Float.random(in: -200 ... 200, using: &g), Float.random(in: -200 ... 200, using: &g), 0),
                 Float(pow(2.0, Double.random(in: -4 ... 3, using: &g))))
            }
            let gpu = try shaderAnswers(words, places, seed: 9)
            var differ = 0
            for ((p, fp), shader) in zip(places, gpu) {
                let cpu = answers(PatternField.weave(p, fp: fp, seed: 9, words: words, base: base))
                if zip(cpu, shader).contains(where: { abs($0 - $1) > 2e-3 * max(1, abs($0)) }) { differ += 1 }
            }
            XCTAssertLessThanOrEqual(differ, 8, "\(name): places where the twin and the shader differ, of \(places.count)")
        }
    }

    /// A plain weave is a checkerboard of warp and weft; a twill's warp floats over its count and steps one a row, so
    /// its line runs at 45 degrees; a satin's down cells are scattered, one a row and one a column in each repeat.
    func testTheRuleSaysWhichThreadIsOnTop() {
        func up(_ w: PatternPaint.Weave, _ i: Int32, _ j: Int32) -> Bool {
            let r = w.rule
            return PatternField.warpUp(i, j, Int32(r.repeat), Int32(r.a), Int32(r.b))
        }
        let p = plain()
        XCTAssertEqual(p.rule.repeat, 2)
        for i: Int32 in -3 ... 3 { for j: Int32 in -3 ... 3 { XCTAssertEqual(up(p, i, j), (i + j) % 2 == 0, "plain at \(i), \(j)") } }
        let t = denim()
        XCTAssertEqual(t.rule.repeat, 4, "a three-one twill")
        for j: Int32 in -4 ... 4 {
            let downs = (Int32(0) ..< 4).filter { !up(t, $0, j) }
            XCTAssertEqual(downs.count, 1, "one down cell a row")
            let next = (Int32(0) ..< 4).filter { !up(t, $0, j + 1) }
            XCTAssertEqual((next[0] - downs[0] + 4) % 4, 1, "the line steps one a row")
        }
        var flat = denim()
        flat.count = 2
        flat.angle = 27
        XCTAssertEqual(flat.rule.b, 2, "a flatter line steps two a row")
        var steep = denim()
        steep.count = 2
        steep.angle = 63
        XCTAssertEqual(steep.rule.a, 2, "a steeper one steps a half")
        var satin = denim()
        satin.cross = .satin
        satin.count = 4
        let s = satin.rule
        XCTAssertEqual(s.repeat, 5)
        XCTAssertEqual(s.b, 2, "the five-end satin's counter")
        satin.count = 5
        XCTAssertEqual(satin.rule.repeat, 7, "six has no satin counter, so the repeat grows to seven")
        satin.count = 4
        for j: Int32 in 0 ..< 5 {
            XCTAssertEqual((Int32(0) ..< 5).filter { !up(satin, $0, j) }.count, 1, "one down a row")
            XCTAssertEqual((Int32(0) ..< 5).filter { !up(satin, j, $0) }.count, 1, "one down a column")
        }
        XCTAssertEqual(satin.warpShare, 0.8, accuracy: 1e-12)
    }

    /// The warp is drawn in its color where it is up and the weft in its own: in a plain weave the cell at the
    /// origin shows the black warp and the one beside it the white weft.
    func testEachCellShowsTheThreadOnTop() {
        let w = plain()
        XCTAssertEqual(sample(SIMD3(5, 5, 0), w).color.x, 0, accuracy: 1e-5)
        XCTAssertEqual(sample(SIMD3(15, 5, 0), w).color.x, 1, accuracy: 1e-5)
        XCTAssertEqual(sample(SIMD3(15, 15, 0), w).color.x, 0, accuracy: 1e-5)
    }

    /// A thread stands round across itself: level at its crown, sloping down to each side, and its ends dip where it
    /// passes under; the warp runs along y and the weft along x, which is its way.
    func testAThreadStandsRound() {
        let w = plain(profile: 1)
        let crown = sample(SIMD3(5, 5, 0), w)
        XCTAssertEqual(simd_length(crown.slope), 0, accuracy: 1e-5, "level at the warp's crown, mid-cell")
        XCTAssertEqual(crown.way, SIMD3(0, 1, 0))
        let side = sample(SIMD3(8, 5, 0), w)
        XCTAssertLessThan(side.slope.x, -0.05, "falling toward its right side")
        XCTAssertGreaterThan(sample(SIMD3(2, 5, 0), w).slope.x, 0.05, "and toward its left")
        XCTAssertLessThan(sample(SIMD3(5, 9, 0), w).slope.y, -0.05, "dipping under the weft at its end")
        XCTAssertEqual(sample(SIMD3(15, 5, 0), w).way, SIMD3(1, 0, 0), "the weft runs along x")
        XCTAssertLessThan(crown.color.x + 1e-6, 1e-3)
        XCTAssertLessThan(sample(SIMD3(15, 9, 0), w).color.x, sample(SIMD3(15, 5, 0), w).color.x, "darker at its side")
    }

    /// Under the pixel the weave is its mean exactly: the warp's share of the cells in its color and the rest in the
    /// weft's, darkened by the sides' mean, with no slope and its slope's variance passed to the highlight; and its
    /// way the rib's, so a twill keeps its diagonal sheen once its threads are gone, while a plain weave has none.
    func testUnderThePixelTheWeaveIsItsMean() {
        let w = denim()
        let share = Float(w.warpShare)
        let edge = Shaders.weaveEdge * Float(w.profile)
        let blue = SIMD3<Float>(self.blue), white = SIMD3<Float>(self.white)
        let mean = (share * blue + (1 - share) * white) * (1 - edge / 3)
        for p in [SIMD3<Float>(3, 7, 0), SIMD3(41.5, -12, 0), SIMD3(-100, 33.3, 0)] {
            let k = sample(p, w, fp: 10)
            XCTAssertEqual(simd_distance(k.color, mean), 0, accuracy: 1e-6)
            XCTAssertEqual(k.slope, .zero)
            XCTAssertEqual(simd_length(k.way), 1, accuracy: 1e-6, "a twill keeps a way under the pixel")
            XCTAssertEqual(k.way.x * Float(w.rule.a) - k.way.y * Float(w.rule.b), 0, accuracy: 1e-6, "along the line of cells the rule steps")
            XCTAssertGreaterThan(k.variance, 0)
        }
        XCTAssertEqual(sample(SIMD3(3, 7, 0), plain(profile: 0.5), fp: 10).way, .zero, "a plain weave has no rib")
    }

    /// That mean is the average of the weave's detail: sampled on a fine grid across many repeats, a plain weave, a
    /// twill and a satin average to the color they fade to.
    func testTheMeanIsTheDetailsAverage() {
        for cross in [PatternPaint.Weave.Cross.plain, .twill, .satin] {
            var w = denim()
            w.cross = cross
            w.slubs = 0
            w.streaks = 0
            w.fuzz = 0
            var sum = SIMD3<Float>.zero
            let n = 200
            let span = Float(w.pitch) * 35
            for a in 0 ..< n {
                for b in 0 ..< n {
                    sum += sample(SIMD3((Float(a) + 0.5) / Float(n) * span, (Float(b) + 0.5) / Float(n) * span, 0), w).color
                }
            }
            let average = sum / Float(n * n)
            let mean = sample(SIMD3(1, 1, 0), w, fp: 100).color
            XCTAssertEqual(simd_distance(average, mean), 0, accuracy: 4e-3, "\(cross): average \(average), mean \(mean)")
        }
    }

    /// Fuzz adds a grazing sheen in proportion, and the seed moves the slubs and streaks but not the weave.
    func testFuzzAndTheSeed() {
        var w = denim()
        XCTAssertEqual(sample(SIMD3(3, 3, 0), w).sheen, Shaders.weaveFuzzSheen * 0.4, accuracy: 1e-6)
        w.fuzz = 0
        XCTAssertEqual(sample(SIMD3(3, 3, 0), w).sheen, 0)
        let places = (0 ..< 64).map { SIMD3<Float>(Float($0) * 7.3 + 0.4, Float($0 % 9) * 11.1 + 0.2, 0) }
        let one = places.map { sample($0, w, seed: 1).color }
        let two = places.map { sample($0, w, seed: 2).color }
        XCTAssertNotEqual(one, two, "the slubs and streaks are the seed's")
        w.slubs = 0
        w.streaks = 0
        XCTAssertEqual(places.map { sample($0, w, seed: 1).color }, places.map { sample($0, w, seed: 2).color }, "the weave is not")
    }

    /// The words: the rule, the pitch, the two colors and the four strengths.
    func testTheWords() {
        let w = denim()
        let words = w.words
        XCTAssertEqual(words.count, Shaders.weaveWords)
        XCTAssertEqual(words[0], SIMD4(4, 1, 1, 5))
        XCTAssertEqual(words[1].w, 1, "the warp's color is written")
        XCTAssertEqual(words[3], SIMD4(0.8, 0.6, 0.5, 0.4))
        XCTAssertEqual(PatternPaint.Weave().words[1], .zero, "a weave with no colors takes the surface's own")
    }
}
