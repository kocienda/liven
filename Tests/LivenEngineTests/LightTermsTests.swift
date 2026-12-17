import CoreGraphics
@testable import LivenEngine
import Metal
import simd
import XCTest

/// The lit finish's terms for the real end: Schlick's Fresnel, the highlight drawn out across a way after Ashikhmin
/// and Shirley, and the sky and ground a polished surface reflects, each held equal to the shaders' own at sample
/// points and to what it means by numbers; and, painted, a reflection, a clear coat and an anisotropic highlight
/// each changing the picture where it should and nowhere at 0.
final class LightTermsTests: XCTestCase {
    struct Sample {
        var n: SIMD3<Float>
        var h: SIMD3<Float>
        var t: SIMD3<Float>
        var e: Float
        var a: Float
        var c: Float
    }

    func samples() -> [Sample] {
        var g = SystemRandomNumberGenerator()
        func unit() -> SIMD3<Float> {
            simd_normalize(SIMD3(Float.random(in: -1 ... 1, using: &g), Float.random(in: -1 ... 1, using: &g), Float.random(in: -1 ... 1, using: &g)) + SIMD3(0, 0, 0.01))
        }
        return (0 ..< 256).map { k in
            let n = unit()
            var h = simd_normalize(n + 0.6 * unit())
            if k % 7 == 0 { h = n }
            return Sample(n: n, h: h, t: unit(), e: Float(pow(2.0, Double.random(in: 1 ... 9, using: &g))),
                          a: k % 3 == 0 ? 0 : Float.random(in: 0 ... 1, using: &g), c: Float.random(in: -0.2 ... 1.1, using: &g))
        }
    }

    /// The shader's answers: Schlick, the Fresnel rise, the lobe and the reflected color's red and green.
    func shaderAnswers(_ samples: [Sample]) throws -> [[Float]] {
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice(), "no Metal device")
        let kernel = """
        #include <metal_stdlib>
        using namespace metal;
        \(Shaders.patternMath)
        struct Sample { packed_float3 n; packed_float3 h; packed_float3 t; float e; float a; float c; };
        kernel void answer(const device Sample *s [[buffer(0)]], device float *out [[buffer(1)]], uint i [[thread_position_in_grid]]) {
            Sample q = s[i];
            out[i * 5 + 0] = lit_schlick(0.04, q.c);
            out[i * 5 + 1] = lit_fresnel_rise(0.04, q.c, 5.0);
            out[i * 5 + 2] = lit_lobe(float3(q.n), float3(q.h), float3(q.t), q.e, q.a);
            float3 r = lit_reflected(float3(q.n), float3(1.0, 0.8, 0.6), float3(0.1, 0.2, 0.3), q.a + 0.01);
            out[i * 5 + 3] = r.x;
            out[i * 5 + 4] = r.y;
        }
        """
        let library = try device.makeLibrary(source: kernel, options: MTLCompileOptions())
        let pipeline = try device.makeComputePipelineState(function: try XCTUnwrap(library.makeFunction(name: "answer")))
        var packed: [Float] = []
        for s in samples { packed += [s.n.x, s.n.y, s.n.z, s.h.x, s.h.y, s.h.z, s.t.x, s.t.y, s.t.z, s.e, s.a, s.c] }
        let input = try XCTUnwrap(device.makeBuffer(bytes: packed, length: packed.count * 4))
        let output = try XCTUnwrap(device.makeBuffer(length: samples.count * 5 * 4))
        let queue = try XCTUnwrap(device.makeCommandQueue())
        let commands = try XCTUnwrap(queue.makeCommandBuffer())
        let encoder = try XCTUnwrap(commands.makeComputeCommandEncoder())
        encoder.setComputePipelineState(pipeline)
        encoder.setBuffer(input, offset: 0, index: 0)
        encoder.setBuffer(output, offset: 0, index: 1)
        encoder.dispatchThreads(MTLSize(width: samples.count, height: 1, depth: 1), threadsPerThreadgroup: MTLSize(width: 64, height: 1, depth: 1))
        encoder.endEncoding()
        commands.commit()
        commands.waitUntilCompleted()
        let floats = output.contents().bindMemory(to: Float.self, capacity: samples.count * 5)
        return (0 ..< samples.count).map { i in (0 ..< 5).map { floats[i * 5 + $0] } }
    }

    func testTheTermsAreTheShadersOwn() throws {
        let samples = samples()
        let gpu = try shaderAnswers(samples)
        for (s, g) in zip(samples, gpu) {
            let r = PatternField.reflected(s.n, sky: SIMD3(1, 0.8, 0.6), ground: SIMD3(0.1, 0.2, 0.3), width: s.a + 0.01)
            let cpu: [Float] = [PatternField.schlick(0.04, s.c), PatternField.fresnelRise(0.04, s.c, most: 5),
                                PatternField.lobe(s.n, s.h, s.t, e: s.e, a: s.a), r.x, r.y]
            for (k, (c, v)) in zip(cpu, g).enumerated() {
                XCTAssertEqual(c, v, accuracy: 2e-3 * max(1, abs(c)), "answer \(k) at \(s)")
            }
        }
    }

    /// Schlick's Fresnel is its facing share seen face on, all of the light at grazing, and rises between; its rise
    /// over facing starts at 1 and is held to its most.
    func testFresnelRisesTowardGrazing() {
        XCTAssertEqual(PatternField.schlick(0.04, 1), 0.04, accuracy: 1e-7)
        XCTAssertEqual(PatternField.schlick(0.04, 0), 1, accuracy: 1e-7)
        var last: Float = 0
        for c: Float in stride(from: 1, through: 0, by: -0.05) {
            let f = PatternField.schlick(0.04, c)
            XCTAssertGreaterThanOrEqual(f, last)
            last = f
        }
        XCTAssertEqual(PatternField.fresnelRise(0.04, 1, most: 5), 1, accuracy: 1e-6)
        XCTAssertEqual(PatternField.fresnelRise(0.04, 0, most: 5), 5)
    }

    /// At no anisotropy the lobe is Blinn's; drawn out, it is Blinn's where the half way leans along the way, and
    /// broader where it leans across it.
    func testTheLobeIsDrawnOutAcrossTheWay() {
        let n = SIMD3<Float>(0, 0, 1), t = SIMD3<Float>(1, 0, 0), e: Float = 128
        for s in samples() {
            XCTAssertEqual(PatternField.lobe(s.n, s.h, s.t, e: s.e, a: 0), pow(max(simd_dot(s.n, s.h), 0), s.e))
        }
        let along = simd_normalize(SIMD3<Float>(0.08, 0, 1)), across = simd_normalize(SIMD3<Float>(0, 0.08, 1))
        let blinn = pow(simd_dot(n, along), e)
        XCTAssertEqual(PatternField.lobe(n, along, t, e: e, a: 1), blinn, accuracy: 1e-5)
        XCTAssertEqual(PatternField.lobe(n, across, t, e: e, a: 0), blinn, accuracy: 1e-5)
        XCTAssertGreaterThan(PatternField.lobe(n, across, t, e: e, a: 0.5), 1.15 * blinn)
        XCTAssertGreaterThan(PatternField.lobe(n, across, t, e: e, a: 1), PatternField.lobe(n, across, t, e: e, a: 0.5))
        // A way along the normal gives the round lobe.
        XCTAssertEqual(PatternField.lobe(n, across, n, e: e, a: 1), blinn, accuracy: 1e-5)
    }

    /// The sky above the horizon, the ground below, blended across it.
    func testAPolishedSurfaceReflectsTheSkyAboveAndTheGroundBelow() {
        let sky = SIMD3<Float>(0.8, 0.9, 1), ground = sky * 0.3
        XCTAssertEqual(PatternField.reflected(SIMD3(0, 1, 0), sky: sky, ground: ground, width: 0.1), sky)
        XCTAssertEqual(PatternField.reflected(SIMD3(0, -1, 0), sky: sky, ground: ground, width: 0.1), ground)
        let level = PatternField.reflected(SIMD3(1, 0, 0), sky: sky, ground: ground, width: 0.1)
        XCTAssertEqual(simd_length(level - (sky + ground) / 2), 0, accuracy: 1e-6)
    }

    // MARK: Painted

    func ball() -> SurfaceMesh {
        let (positions, indices) = SurfaceLayTests.ball(radius: 40, rows: 48, columns: 96)
        return SurfaceMesh(positions: positions, normals: positions.map { simd_normalize($0) }, indices: indices)
    }

    /// A lit ball lit from the front, its look's new terms set by `more`, sampled at the places given in px of the
    /// world from its middle.
    func painted(_ more: (inout SurfacePaint.Lit) -> Void, at places: [SIMD2<Double>]) throws -> [[Int]] {
        let painting = SurfacePainting()
        var paint = SurfacePaint(color: CGColor(srgbRed: 0.5, green: 0.45, blue: 0.4, alpha: 1), light: Direction3(0, 0, 1))
        var lit = SurfacePaint.Lit(size: 0.3, strength: 0.5, sky: CGColor(srgbRed: 0.9, green: 0.95, blue: 1, alpha: 1), ambient: 0.4)
        more(&lit)
        paint.lit = lit
        let item = FramePlan.Item(source: .shape(0), place: .identity, ops: [.surface(ball(), paint)], route: .direct)
        let shot = try painting.paint([item])
        return places.map { p in
            let (x, y) = painting.projected(Point3(p.x, p.y, 0))
            return shot.at(x, y)
        }
    }

    func brightness(_ c: [Int]) -> Int { c[0] + c[1] + c[2] }

    /// Every new term at 0 paints the ball as it was, pixel for pixel.
    func testTheTermsAtZeroChangeNoPixel() throws {
        let places = (-18 ... 18).flatMap { y in (-18 ... 18).map { x in SIMD2(Double(x) * 2, Double(y) * 2) } }
        let bare = try painted({ _ in }, at: places)
        let zero = try painted({ $0.anisotropy = 0; $0.coat = 0; $0.coatSize = 0.5; $0.fresnel = 0; $0.reflection = 0 }, at: places)
        XCTAssertEqual(bare, zero)
    }

    /// A reflecting ball seen from the front shows the sky near its top, where its normal turns the eye's ray up, and
    /// the ground near its bottom: lit from the front, the bare ball's top and bottom are alike, and the polished
    /// ball's top is lighter than its bottom and than the bare top.
    func testAReflectionShowsTheSkyAboveAndTheGroundBelow() throws {
        let places = [SIMD2<Double>(0, 37), SIMD2<Double>(0, -37)]
        let bare = try painted({ _ in }, at: places)
        let polished = try painted({ $0.reflection = 1 }, at: places)
        XCTAssertLessThan(abs(brightness(bare[0]) - brightness(bare[1])), 6, "bare: \(bare)")
        XCTAssertGreaterThan(brightness(polished[0]), brightness(polished[1]) + 30, "sky above, ground below: \(polished)")
        XCTAssertGreaterThan(brightness(polished[0]), brightness(bare[0]) + 20, "the top reflects the sky: \(bare[0]) → \(polished[0])")
    }

    /// A clear coat adds a highlight over the ball's own where it faces the light and the eye.
    func testACoatAddsAGlassyHighlight() throws {
        let places = [SIMD2<Double>(0, 0), SIMD2<Double>(30, 0)]
        let bare = try painted({ _ in }, at: places)
        let coated = try painted({ $0.coat = 1; $0.coatSize = 0.1 }, at: places)
        XCTAssertGreaterThan(brightness(coated[0]), brightness(bare[0]) + 30, "\(bare[0]) → \(coated[0])")
        XCTAssertLessThan(abs(brightness(coated[1]) - brightness(bare[1])), 6, "a tight coat leaves the side as it was")
    }

    /// A highlight drawn out across a grain running left to right reaches further up and down than across, where a
    /// round one reaches as far each way.
    func testAnAnisotropicHighlightRunsAcrossItsGrain() throws {
        let places = [SIMD2<Double>(0, 14), SIMD2<Double>(14, 0)]
        let round = try painted({ $0.grainWay = Direction3(1, 0, 0) }, at: places)
        let drawn = try painted({ $0.grainWay = Direction3(1, 0, 0); $0.anisotropy = 1 }, at: places)
        XCTAssertLessThan(abs(brightness(round[0]) - brightness(round[1])), 6, "round: \(round)")
        XCTAssertGreaterThan(brightness(drawn[0]), brightness(drawn[1]) + 20, "drawn out: \(drawn)")
    }
}
