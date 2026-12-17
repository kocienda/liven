import XCTest
import Metal
import simd
@testable import LivenEngine

/// The `veins` kind by numbers: the Swift twin held to the shader at sample points, a vein's darkness by its distance
/// to its sheet, the caricature's veins some of the real end's, veinlets reaching to one side of their vein and no
/// farther, a cloud either side, the veins fading to their mean under the pixel, and the seed fixing the field.
final class VeinsTests: XCTestCase {
    let base = SIMD3<Float>(0.8, 0.78, 0.75)

    /// A stone with every feature: three veins a stretch, a warp, swell, veinlets, a cloud, depth and the ground's
    /// own variation.
    func stone() -> PatternPaint.Veins {
        var v = PatternPaint.Veins()
        v.way = SIMD3(1, 0.3, 0.2)
        v.spacing = 90
        v.veins = 3
        v.warp = [0.5, 0.25, 0.12]
        v.width = 5
        v.swell = 0.6
        v.dark = 0.9
        v.veinColor = SIMD3(0.2, 0.2, 0.22)
        v.groundColor = SIMD3(0.85, 0.84, 0.8)
        v.veinlets = 6
        v.veinletAngle = 25
        v.veinletReach = 30
        v.cloud = 0.6
        v.cloudSize = 24
        v.depth = 0.8
        v.ground = [0.5, 0.25]
        return v
    }

    /// One vein in every 100 px along x, 10 px wide, black on white, with nothing else.
    func plain() -> PatternPaint.Veins {
        var v = PatternPaint.Veins()
        v.way = SIMD3(1, 0, 0)
        v.spacing = 100
        v.width = 10
        v.dark = 1
        v.veinColor = SIMD3(0, 0, 0)
        v.groundColor = SIMD3(1, 1, 1)
        return v
    }

    func sample(_ p: SIMD3<Float>, _ v: PatternPaint.Veins, fp: Float = 0.01, seed: UInt32 = 1) -> PatternField.KindSample {
        PatternField.veins(p, fp: fp, seed: seed, words: v.words, base: base)
    }

    /// The shader's veins at each place and footprint, eleven numbers each: color, slope, way, gloss and variance.
    func shaderAnswers(_ words: [SIMD4<Float>], _ places: [(SIMD3<Float>, Float)], seed: UInt32) throws -> [[Float]] {
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice(), "no Metal device")
        let kernel = """
        #include <metal_stdlib>
        using namespace metal;
        \(Shaders.patternMath)
        struct Place { packed_float3 p; float fp; };
        kernel void answer(const device Place *s [[buffer(0)]], device float *out [[buffer(1)]], constant float4 *words [[buffer(2)]],
                           constant uint &count [[buffer(3)]], constant uint &seed [[buffer(4)]], uint i [[thread_position_in_grid]]) {
            KindSample k = pattern_veins(float3(s[i].p), s[i].fp, seed, words, count, float3(\(base.x), \(base.y), \(base.z)));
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

    /// The Swift twin gives what the shader gives at places through a stone with every feature, within the GPU's own
    /// rounding; a place within a float's rounding of a cell's edge may land on the other side on one of the two.
    func testTheVeinsAreTheShadersOwn() throws {
        let words = stone().words
        var g = SystemRandomNumberGenerator()
        let places: [(SIMD3<Float>, Float)] = (0 ..< 512).map { _ in
            (SIMD3(Float.random(in: -200 ... 200, using: &g), Float.random(in: -200 ... 200, using: &g), Float.random(in: -60 ... 60, using: &g)),
             Float(pow(2.0, Double.random(in: -4 ... 5, using: &g))))
        }
        let gpu = try shaderAnswers(words, places, seed: 9)
        var differ = 0
        for ((p, fp), shader) in zip(places, gpu) {
            let cpu = answers(PatternField.veins(p, fp: fp, seed: 9, words: words, base: base))
            if zip(cpu, shader).contains(where: { abs($0 - $1) > 2e-3 * max(1, abs($0)) }) { differ += 1 }
        }
        XCTAssertLessThanOrEqual(differ, 10, "places where the twin and the shader differ, of \(places.count)")
    }

    /// A vein is dark at its sheet and gone a width from it: one in the middle of every stretch, at 50, 150 and -50.
    func testAVeinIsDarkAtItsSheet() {
        let v = plain()
        for middle: Float in [50, 150, -50] {
            XCTAssertEqual(sample(SIMD3(middle + 1, 7, 3), v).color.x, 0, accuracy: 1e-4, "at its middle, \(middle)")
            XCTAssertEqual(sample(SIMD3(middle + 12, 7, 3), v).color.x, 1, accuracy: 1e-4, "a width away")
            let side = sample(SIMD3(middle + 5, 7, 3), v).color.x
            XCTAssertGreaterThan(side, 0.1, "its side is soft")
            XCTAssertLessThan(side, 0.9)
        }
        XCTAssertEqual(simd_length(sample(SIMD3(50, 0, 0), v).way), 0, "a vein has no way of its own")
    }

    /// A vein lies a little below the polish: its slope runs out of it on each side and is none at its middle or
    /// past it, and it is duller.
    func testAVeinLiesBelowThePolish() {
        let v = plain()
        XCTAssertGreaterThan(sample(SIMD3(55, 0, 0), v).slope.x, 0)
        XCTAssertLessThan(sample(SIMD3(45, 0, 0), v).slope.x, 0)
        XCTAssertEqual(sample(SIMD3(50, 0, 0), v).slope.x, 0)
        XCTAssertEqual(sample(SIMD3(80, 0, 0), v).slope.x, 0)
        XCTAssertLessThan(sample(SIMD3(50, 0, 0), v).gloss, 0)
    }

    /// The caricature's veins are some of the real end's: with more veins and veinlets, every place the fewer darken
    /// is darkened at least as much.
    func testTheCaricaturesVeinsAreSomeOfTheReal() {
        var few = stone()
        few.veins = 1
        few.veinlets = 0
        var many = stone()
        many.veins = 4
        many.veinlets = 8
        var g = SystemRandomNumberGenerator()
        var dark = 0
        for _ in 0 ..< 4000 {
            let p = SIMD3<Float>(Float.random(in: -300 ... 300, using: &g), Float.random(in: -300 ... 300, using: &g), Float.random(in: -40 ... 40, using: &g))
            let a = sample(p, few, seed: 3).color.x, b = sample(p, many, seed: 3).color.x
            if a < 0.6 { dark += 1 }
            XCTAssertLessThanOrEqual(b, a + 1e-4, "at \(p)")
        }
        XCTAssertGreaterThan(dark, 20, "the caricature has veins to compare")
    }

    /// Veinlets leave their vein to one side and reach no farther than their reach: past it the stone is its own,
    /// and within it some places a main vein would leave clear are darkened.
    func testVeinletsBranchWithinTheirReach() {
        var v = plain()
        v.spacing = 400
        v.width = 6
        v.veinlets = 8
        v.veinletAngle = 30
        v.veinletReach = 40
        var bare = v
        bare.veinlets = 0
        var branched = 0
        for k in 0 ..< 4000 {
            let off = Float(k % 80) - 40
            let p = SIMD3<Float>(200 + off * 2.5, Float(k / 80) * 7, Float(k % 13) * 5)
            let with = sample(p, v).color.x, without = sample(p, bare).color.x
            if abs(p.x - 200) >= 40 { XCTAssertEqual(with, without, accuracy: 1e-5, "past the reach, at \(p)") }
            if abs(p.x - 200) > 6, with < without - 0.1 { branched += 1 }
        }
        XCTAssertGreaterThan(branched, 20, "places a veinlet darkens")
    }

    /// A vein's cloud falls off on both sides of it, soft and wide.
    func testACloudFallsOffBothSides() {
        var v = plain()
        v.spacing = 400
        v.width = 2
        v.cloud = 1
        v.cloudSize = 40
        var near: (Float, Float) = (0, 0)
        for y in stride(from: Float(0), to: 200, by: 5) {
            near.0 += sample(SIMD3(215, y, 0), v).color.x
            near.1 += sample(SIMD3(185, y, 0), v).color.x
            XCTAssertEqual(sample(SIMD3(300, y, 0), v).color.x, 1, accuracy: 1e-3, "far from the vein")
        }
        XCTAssertLessThan(near.0 / 40, 0.95, "clouded past the vein")
        XCTAssertLessThan(near.1 / 40, 0.95, "and before it")
    }

    /// Under a pixel wider than a stretch the veins are their mean, and the filtered color averaged across many
    /// stretches at a fine footprint is the same mean.
    func testVeinsFadeToTheirMean() {
        var v = plain()
        v.spacing = 60
        v.veins = 2
        v.width = 6
        let coarse = sample(SIMD3(17, 3, 0), v, fp: 400)
        XCTAssertEqual(simd_length(coarse.slope), 0, accuracy: 1e-6)
        var sum: Float = 0
        let n = 30000
        for k in 0 ..< n { sum += sample(SIMD3(Float(k) * 0.2, 3, 0), v, fp: 0.2).color.x }
        XCTAssertEqual(coarse.color.x, sum / Float(n), accuracy: 0.02)
        XCTAssertEqual(coarse.color.x, 1 - 2 * 6 / 60, accuracy: 0.02)
    }

    /// Veinlets under the pixel leave a cloud beside their vein, as dark at each distance from it as the veinlets
    /// sampled one by one average there, fading to nothing at their reach.
    func testVeinletsLeaveACloudUnderThePixel() {
        var v = plain()
        v.spacing = 400
        v.width = 6
        v.veinlets = 8
        v.veinletAngle = 30
        v.veinletReach = 40
        var bare = v
        bare.veinlets = 0
        var g = SystemRandomNumberGenerator()
        var clouds: [Float] = []
        for out: Float in [8, 16, 28] {
            var sum: Float = 0
            let n = 20000
            for _ in 0 ..< n {
                let p = SIMD3<Float>(200 + (Bool.random(using: &g) ? out : -out), Float.random(in: 0 ... 6000, using: &g), Float.random(in: 0 ... 6000, using: &g))
                sum += sample(p, bare).color.x - sample(p, v).color.x
            }
            let lets = sum / Float(n)
            let p = SIMD3<Float>(200 + out, 123, 456)
            let cloud = sample(p, bare, fp: 3).color.x - sample(p, v, fp: 3).color.x
            XCTAssertGreaterThan(cloud, 0, "a cloud \(out) px from the vein")
            XCTAssertEqual(cloud, lets, accuracy: 0.35 * lets, "the cloud is the veinlets' own mean \(out) px out")
            let q = SIMD3<Float>(200 - out, 789, 12)
            XCTAssertEqual(sample(q, bare, fp: 3).color.x - sample(q, v, fp: 3).color.x, cloud, accuracy: 1e-5, "on either side alike")
            clouds.append(cloud)
        }
        XCTAssertGreaterThan(clouds[0], clouds[1])
        XCTAssertGreaterThan(clouds[1], clouds[2])
        XCTAssertEqual(sample(SIMD3(245, 7, 7), v, fp: 3).color.x, sample(SIMD3(245, 7, 7), bare, fp: 3).color.x, accuracy: 1e-6, "none past the reach")
    }

    /// Fine veins fade under the pixel, so a small stone is its own color and not a speckle.
    func testNoSpeckleUnderThePixel() {
        let v = stone()
        var g = SystemRandomNumberGenerator()
        var spread: [Float] = []
        for _ in 0 ..< 200 {
            let p = SIMD3<Float>(Float.random(in: -400 ... 400, using: &g), Float.random(in: -400 ... 400, using: &g), 0)
            spread.append(sample(p, v, fp: 2000).color.x)
        }
        XCTAssertLessThan((spread.max() ?? 0) - (spread.min() ?? 0), 0.05)
    }

    /// The same seed gives the same field, and another seed another.
    func testTheSeedFixesTheVeins() {
        let v = stone()
        XCTAssertEqual(sample(SIMD3(13, 21, 5), v, fp: 0.1, seed: 4), sample(SIMD3(13, 21, 5), v, fp: 0.1, seed: 4))
        var differ = 0
        for k in 0 ..< 200 {
            let q = SIMD3<Float>(Float(k) * 3, 21, 5)
            if sample(q, v, fp: 0.1, seed: 4) != sample(q, v, fp: 0.1, seed: 5) { differ += 1 }
        }
        XCTAssertGreaterThan(differ, 100)
    }

    /// A veins pattern lays its numbers out in eleven words, its veinlets' angle in radians.
    func testTheWordsAreLaidOut() {
        let w = stone().words
        XCTAssertEqual(w.count, Shaders.veinsWords)
        XCTAssertEqual(w[3].x, 25 * .pi / 180, accuracy: 1e-6)
        XCTAssertEqual(simd_length(SIMD3(w[0].x, w[0].y, w[0].z)), 1, accuracy: 1e-6)
    }
}
