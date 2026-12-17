import XCTest
import Metal
import simd
@testable import LivenEngine

/// Wear and the base noise by numbers: the wear rule held to the shader and read from bend and open, and each kind's
/// place, where the surface's mottle, grain and wear are read so they follow the pattern, held to the shader and, for
/// a log, its ring's radius round the pith and its distance along it.
final class WearTests: XCTestCase {
    let base = SIMD3<Float>(0.5, 0.45, 0.4)

    func device() throws -> MTLDevice { try XCTUnwrap(MTLCreateSystemDefaultDevice(), "no Metal device") }

    /// Runs `body`, a kernel's body over `i` reading `s[i]` and writing `width` floats into `out`, over `inputs`.
    func run(_ body: String, inputs: [SIMD4<Float>], width: Int, words: [SIMD4<Float>] = [SIMD4(0, 0, 0, 0)], seed: UInt32 = 3) throws -> [[Float]] {
        let device = try device()
        let kernel = """
        #include <metal_stdlib>
        using namespace metal;
        \(Shaders.patternMath)
        kernel void answer(const device float4 *s [[buffer(0)]], device float *out [[buffer(1)]], constant float4 *words [[buffer(2)]],
                           constant uint &count [[buffer(3)]], constant uint &seed [[buffer(4)]], uint i [[thread_position_in_grid]]) {
            \(body)
        }
        """
        let options = MTLCompileOptions()
        if #available(macOS 15.0, *) { options.mathMode = .safe; options.mathFloatingPointFunctions = .precise }
        let library = try device.makeLibrary(source: kernel, options: options)
        let pipeline = try device.makeComputePipelineState(function: try XCTUnwrap(library.makeFunction(name: "answer")))
        let input = try XCTUnwrap(device.makeBuffer(bytes: inputs, length: inputs.count * 16))
        let output = try XCTUnwrap(device.makeBuffer(length: inputs.count * width * 4))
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
        encoder.dispatchThreads(MTLSize(width: inputs.count, height: 1, depth: 1), threadsPerThreadgroup: MTLSize(width: 64, height: 1, depth: 1))
        encoder.endEncoding()
        commands.commit()
        commands.waitUntilCompleted()
        let floats = output.contents().bindMemory(to: Float.self, capacity: inputs.count * width)
        return (0 ..< inputs.count).map { i in (0 ..< width).map { floats[i * width + $0] } }
    }

    // MARK: The wear rule

    func testTheShaderWearsAsTheTwin() throws {
        var g = SystemRandomNumberGenerator()
        let inputs = (0 ..< 512).map { _ in
            SIMD4<Float>(Float.random(in: -0.2 ... 0.4, using: &g), Float.random(in: 0 ... 1, using: &g),
                         Float.random(in: -1 ... 1, using: &g), Float.random(in: 0 ... 1, using: &g))
        }
        let gpu = try run("float2 w = pattern_wear(s[i].x, s[i].y, s[i].z, s[i].w); out[i * 2] = w.x; out[i * 2 + 1] = w.y;",
                          inputs: inputs, width: 2)
        for (k, v) in inputs.enumerated() {
            let cpu = PatternField.wear(bend: v.x, open: v.y, noise: v.z, wear: v.w)
            XCTAssertEqual(gpu[k][0], cpu.x, accuracy: 1e-5, "worn at \(v)")
            XCTAssertEqual(gpu[k][1], cpu.y, accuracy: 1e-5, "grime at \(v)")
        }
    }

    /// A flat, open surface wears none and holds no grime; a bend past the edge's radius wears whole and a closed
    /// hollow holds grime whole; a hollow, bent the other way, is never worn; and with no wear there is neither.
    func testWearIsReadFromBendAndOpen() {
        XCTAssertEqual(PatternField.wear(bend: 0, open: 1, noise: 0, wear: 1), SIMD2(0, 0))
        XCTAssertEqual(PatternField.wear(bend: 1 / Shaders.wearRadius, open: 1, noise: 0, wear: 1).x, 1, accuracy: 1e-6)
        XCTAssertEqual(PatternField.wear(bend: 1 / Shaders.wearRadius, open: 1, noise: 0, wear: 0.4).x, 0.4, accuracy: 1e-6)
        XCTAssertEqual(PatternField.wear(bend: -1, open: 1, noise: 0, wear: 1).x, 0)
        XCTAssertEqual(PatternField.wear(bend: 0, open: 0, noise: 0, wear: 1).y, 1, accuracy: 1e-6)
        XCTAssertEqual(PatternField.wear(bend: 0, open: 0.95, noise: 0, wear: 1).y, 0, "a surface nearly open holds none")
        XCTAssertEqual(PatternField.wear(bend: 1, open: 0, noise: 0, wear: 0), SIMD2(0, 0))
    }

    /// The noise breaks wear up: at a bend that wears half with no noise, the noise either way wears it more or none,
    /// and a ball's gentle bend, 1 over 50 px, wears none however the noise falls.
    func testTheNoiseBreaksWearUp() {
        let half = 0.5 / Shaders.wearRadius
        XCTAssertEqual(PatternField.wear(bend: half, open: 1, noise: 0, wear: 1).x, 0.5, accuracy: 1e-6)
        XCTAssertGreaterThan(PatternField.wear(bend: half, open: 1, noise: 0.5, wear: 1).x, 0.9)
        XCTAssertEqual(PatternField.wear(bend: half, open: 1, noise: -0.5, wear: 1).x, 0)
        for n in stride(from: Float(-1), through: 1, by: 0.25) {
            XCTAssertEqual(PatternField.wear(bend: 1 / 50, open: 1, noise: n, wear: 1).x, 0)
        }
    }

    // MARK: Each kind's place

    func paints() -> [(name: String, kind: Int, words: [SIMD4<Float>])] {
        var rings = PatternPaint.Rings()
        rings.width = 5
        rings.lean = 0.1
        rings.waver = [0.5, 0.3]
        rings.spread = 0.4
        var veins = PatternPaint.Veins()
        veins.veins = 2
        return [("rings", 1, rings.words), ("veins", 2, veins.words), ("weave", 3, PatternPaint.Weave().words), ("cells", 4, PatternPaint.Cells().words)]
    }

    func twin(_ kind: Int, _ p: SIMD3<Float>, fp: Float, words: [SIMD4<Float>], seed: UInt32) -> PatternField.KindSample {
        switch kind {
        case 1: PatternField.rings(p, fp: fp, seed: seed, words: words, base: base)
        case 2: PatternField.veins(p, fp: fp, seed: seed, words: words, base: base)
        case 3: PatternField.weave(p, fp: fp, seed: seed, words: words, base: base)
        default: PatternField.cells(p, fp: fp, seed: seed, words: words, base: base)
        }
    }

    func testEachKindsPlaceIsTheShaders() throws {
        var g = SystemRandomNumberGenerator()
        let inputs = (0 ..< 256).map { _ in
            SIMD4<Float>(Float.random(in: -150 ... 150, using: &g), Float.random(in: -150 ... 150, using: &g),
                         Float.random(in: -150 ... 150, using: &g), Float(pow(2.0, Double.random(in: -3 ... 2, using: &g))))
        }
        let calls = ["", "pattern_rings", "pattern_veins", "pattern_weave", "pattern_cells"]
        for paint in paints() {
            let body = """
            KindSample k = \(calls[paint.kind])(s[i].xyz, s[i].w, seed, words, count, float3(\(base.x), \(base.y), \(base.z)));
            out[i * 4] = k.place.x; out[i * 4 + 1] = k.place.y; out[i * 4 + 2] = k.place.z; out[i * 4 + 3] = k.along;
            """
            let gpu = try run(body, inputs: inputs, width: 4, words: paint.words, seed: 5)
            var wrong = 0
            for (k, v) in inputs.enumerated() {
                let cpu = twin(paint.kind, SIMD3(v.x, v.y, v.z), fp: v.w, words: paint.words, seed: 5)
                let near = abs(gpu[k][0] - cpu.place.x) < 1e-2 && abs(gpu[k][1] - cpu.place.y) < 1e-2 && abs(gpu[k][2] - cpu.place.z) < 1e-2
                if !near { wrong += 1 }
                XCTAssertEqual(gpu[k][3], cpu.along, "\(paint.name)'s streaks run along its own way or the surface's")
            }
            XCTAssertLessThanOrEqual(wrong, 2, "\(paint.name)'s place differs from the shader's at \(wrong) of \(inputs.count) places")
        }
    }

    /// A plain log's noise is read in the log straightened: at its ring's radius round the pith, which with no waver,
    /// spread or knot is the distance from it, and at the distance along it; so every place on one ring at one height
    /// reads the noise at one radius, and a blotch keeps to its ring.
    func testAPlainLogsPlaceIsItsRingAndItsLength() {
        var rings = PatternPaint.Rings()
        rings.width = 4
        let words = rings.words
        for (r, a, s) in [(Float(20), Float(0.3), Float(-40)), (37, 2.0, 15), (63, -1.2, 80)] {
            let p = SIMD3<Float>(r * cos(a), 0, r * sin(a)) + SIMD3(0, s, 0)
            let k = PatternField.rings(p, fp: 0.1, seed: 1, words: words, base: base)
            XCTAssertEqual(simd_length(SIMD2(k.place.x, k.place.y)), r, accuracy: 1e-3)
            XCTAssertEqual(k.place.z, s, accuracy: 1e-3)
            XCTAssertEqual(k.along, 1)
        }
    }

    /// The waver moves the rings, and the place goes with them: two places on one wavered ring read the noise at one
    /// radius, though they stand at different distances from the pith.
    func testAWaveredRingKeepsItsPlace() {
        var rings = PatternPaint.Rings()
        rings.width = 4
        rings.waver = [1]
        let words = rings.words
        // The time along a ray from the pith, found where it crosses 10 rings.
        func crossing(_ a: Float) -> SIMD3<Float> {
            var lo: Float = 20, hi: Float = 60
            for _ in 0 ..< 60 {
                let mid = (lo + hi) / 2
                let k = PatternField.rings(SIMD3(mid * cos(a), 0, mid * sin(a)), fp: 0.01, seed: 1, words: words, base: base)
                if simd_length(SIMD2(k.place.x, k.place.y)) < 40 { lo = mid } else { hi = mid }
            }
            return SIMD3(lo * cos(a), 0, lo * sin(a))
        }
        let a = crossing(0.2), b = crossing(2.4)
        XCTAssertGreaterThan(abs(simd_length(a) - simd_length(b)), 0.5, "the waver moves the ring")
        for p in [a, b] {
            let k = PatternField.rings(p, fp: 0.01, seed: 1, words: words, base: base)
            XCTAssertEqual(simd_length(SIMD2(k.place.x, k.place.y)), 40, accuracy: 0.05)
        }
    }
}
