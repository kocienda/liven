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

    /// A panel of the surround is seen whole along its own way, not at all past its edges or behind its plane, and
    /// held equal to the shader's `lit_panel` at sample ways.
    func testAPanelIsSeenWithinItsEdges() throws {
        let f = simd_normalize(SIMD3<Float>(0.4, 0.3, 1))
        let tw = tan(Float(20 * Double.pi / 180)), th = tan(Float(10 * Double.pi / 180))
        XCTAssertEqual(PatternField.panel(f, toward: f, tw: tw, th: th, width: 0.02), 1, accuracy: 1e-6)
        XCTAssertEqual(PatternField.panel(-f, toward: f, tw: tw, th: th, width: 0.02), 0)
        // Its right runs level: past its half width across, and past its half height up, it is gone.
        let right = simd_normalize(simd_cross(SIMD3<Float>(0, 1, 0), f)), up = simd_cross(f, right)
        XCTAssertEqual(PatternField.panel(simd_normalize(f + 1.5 * tw * right), toward: f, tw: tw, th: th, width: 0.02), 0)
        XCTAssertGreaterThan(PatternField.panel(simd_normalize(f + 0.5 * tw * right), toward: f, tw: tw, th: th, width: 0.02), 0.99)
        XCTAssertEqual(PatternField.panel(simd_normalize(f + 1.5 * th * up), toward: f, tw: tw, th: th, width: 0.02), 0)
        XCTAssertGreaterThan(PatternField.panel(simd_normalize(f + 1.5 * th * right), toward: f, tw: tw, th: th, width: 0.02), 0.99)
        // A plumb panel is squared to x.
        XCTAssertGreaterThan(PatternField.panel(simd_normalize(SIMD3(0.5 * tw, 1, 0)), toward: SIMD3(0, 1, 0), tw: tw, th: th, width: 0.02), 0.99)
        XCTAssertEqual(PatternField.panel(simd_normalize(SIMD3(1.5 * tw, 1, 0)), toward: SIMD3(0, 1, 0), tw: tw, th: th, width: 0.02), 0)

        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice(), "no Metal device")
        let kernel = """
        #include <metal_stdlib>
        using namespace metal;
        \(Shaders.patternMath)
        kernel void answer(const device packed_float3 *r [[buffer(0)]], device float *out [[buffer(1)]], uint i [[thread_position_in_grid]]) {
            out[i] = lit_panel(float3(r[i]), normalize(float3(0.4, 0.3, 1.0)), \(tw), \(th), 0.05);
        }
        """
        let library = try device.makeLibrary(source: kernel, options: MTLCompileOptions())
        let pipeline = try device.makeComputePipelineState(function: try XCTUnwrap(library.makeFunction(name: "answer")))
        let ways = samples().map { simd_normalize($0.n * 0.4 + f) }
        var packed: [Float] = []
        for w in ways { packed += [w.x, w.y, w.z] }
        let input = try XCTUnwrap(device.makeBuffer(bytes: packed, length: packed.count * 4))
        let output = try XCTUnwrap(device.makeBuffer(length: ways.count * 4))
        let queue = try XCTUnwrap(device.makeCommandQueue())
        let commands = try XCTUnwrap(queue.makeCommandBuffer())
        let encoder = try XCTUnwrap(commands.makeComputeCommandEncoder())
        encoder.setComputePipelineState(pipeline)
        encoder.setBuffer(input, offset: 0, index: 0)
        encoder.setBuffer(output, offset: 0, index: 1)
        encoder.dispatchThreads(MTLSize(width: ways.count, height: 1, depth: 1), threadsPerThreadgroup: MTLSize(width: 64, height: 1, depth: 1))
        encoder.endEncoding()
        commands.commit()
        commands.waitUntilCompleted()
        let floats = output.contents().bindMemory(to: Float.self, capacity: ways.count)
        var seen = 0
        for (k, w) in ways.enumerated() {
            let cpu = PatternField.panel(w, toward: f, tw: tw, th: th, width: 0.05)
            XCTAssertEqual(cpu, floats[k], accuracy: 2e-3, "at \(w)")
            if cpu > 0.5 { seen += 1 }
        }
        XCTAssertGreaterThan(seen, 10, "the sample ways meet the panel")
    }

    // MARK: Painted

    func ball() -> SurfaceMesh {
        let (positions, indices) = SurfaceLayTests.ball(radius: 40, rows: 48, columns: 96)
        return SurfaceMesh(positions: positions, normals: positions.map { simd_normalize($0) }, indices: indices)
    }

    /// A lit ball lit from the front, its look's new terms set by `more`, sampled at the places given in px of the
    /// world from its middle.
    func painted(_ more: (inout SurfacePaint.Lit) -> Void, at places: [SIMD2<Double>],
                 color: CGColor = CGColor(srgbRed: 0.5, green: 0.45, blue: 0.4, alpha: 1)) throws -> [[Int]] {
        let painting = SurfacePainting()
        var paint = SurfacePaint(color: color, light: Direction3(0, 0, 1))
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

    /// The tone curve rolls a bright highlight into white with no clipped disc: a white ball under a strong, tight
    /// highlight has a disc of pixels at full white with no curve and next to none with it, its brightest pixel still
    /// near white, and every pixel the curve leaves below its knee is the pixel it was.
    func testTheToneCurveRollsAHighlightIntoWhiteWithNoClippedDisc() throws {
        let places = (-18 ... 18).flatMap { y in (-18 ... 18).map { x in SIMD2(Double(x) * 2, Double(y) * 2) } }
        let white = CGColor(srgbRed: 0.95, green: 0.93, blue: 0.9, alpha: 1)
        func bright(_ lit: inout SurfacePaint.Lit) { lit.strength = 1; lit.size = 0.15 }
        let clipped = try painted({ bright(&$0) }, at: places, color: white)
        let toned = try painted({ bright(&$0); $0.tone = 1 }, at: places, color: white)
        func full(_ shot: [[Int]]) -> Int { shot.filter { $0.prefix(3).allSatisfy { $0 >= 254 } }.count }
        XCTAssertGreaterThan(full(clipped), 8, "with no curve the highlight clips to a disc")
        XCTAssertLessThanOrEqual(full(toned), 2, "with it the highlight rolls into white")
        XCTAssertGreaterThan(toned.map { brightness($0) }.max() ?? 0, 3 * 235, "its brightest is still near white")
        // Below the knee, 0.75 in linear light, about 225 encoded, nothing moves.
        var kept = 0
        for (a, b) in zip(clipped, toned) where a.prefix(3).allSatisfy({ $0 < 220 }) {
            XCTAssertEqual(Array(a.prefix(3)), Array(b.prefix(3)))
            kept += 1
        }
        XCTAssertGreaterThan(kept, 50, "the ball's darker side is sampled")
        // A strength of 0 is no curve at all.
        XCTAssertEqual(try painted({ bright(&$0); $0.tone = 0 }, at: places, color: white), clipped)
    }

    /// Where on a ball seen from the front the eye's ray is reflected toward `way`: the half way between it and the eye,
    /// in px of the world from the ball's middle at radius 40.
    func mirrored(_ way: SIMD3<Double>) -> SIMD2<Double> {
        let n = simd_normalize(simd_normalize(way) + SIMD3(0, 0, 1))
        return SIMD2(40 * n.x, 40 * n.y)
    }

    /// A polished ball under a surround shows each panel where its reflected ray meets it, in the panel's color: a
    /// white one above and to the right, a red one below and to the left, and nothing at the places mirrored across
    /// the ball, which see the sky and the ground as before. With no panels, nothing changes.
    func testAPolishedBallShowsEachPanelWhereItsReflectedRayMeetsIt() throws {
        let white = SIMD3<Double>(0.8, 0.5, 0.6), red = SIMD3<Double>(-0.7, -0.4, 0.7)
        let places = [mirrored(white), mirrored(red), mirrored(SIMD3(-white.x, white.y, white.z)), mirrored(SIMD3(-red.x, red.y, red.z))]
        let polished = try painted({ $0.reflection = 1 }, at: places)
        XCTAssertEqual(try painted({ $0.reflection = 1; $0.panels = [] }, at: places), polished)
        let surround = try painted({
            $0.reflection = 1
            $0.panels = [.init(toward: Direction3(white), width: 40, height: 30, brightness: 4, color: CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)),
                         .init(toward: Direction3(red), width: 40, height: 30, brightness: 4, color: CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1))]
        }, at: places)
        XCTAssertGreaterThan(brightness(surround[0]), brightness(polished[0]) + 60, "the white panel above and right: \(polished[0]) → \(surround[0])")
        XCTAssertGreaterThan(surround[1][0] - polished[1][0], 40, "the red panel below and left: \(polished[1]) → \(surround[1])")
        XCTAssertLessThan(abs(surround[1][1] - polished[1][1]) + abs(surround[1][2] - polished[1][2]), surround[1][0] - polished[1][0], "in its own red")
        XCTAssertLessThan(abs(brightness(surround[2]) - brightness(polished[2])), 6, "the mirrored places see the sky: \(polished[2]) → \(surround[2])")
        XCTAssertLessThan(abs(brightness(surround[3]) - brightness(polished[3])), 6, "and the ground: \(polished[3]) → \(surround[3])")
        // A ball that reflects nothing shows no panel.
        let dull = try painted({ $0.panels = [.init(toward: Direction3(white), width: 40, height: 30, brightness: 4, color: CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))] }, at: places)
        XCTAssertEqual(dull, try painted({ _ in }, at: places))
    }

    /// Under a surround a clear coat reflects its panels too, though the ball itself reflects nothing; with no surround
    /// the coat is its highlight alone, as it was.
    func testACoatReflectsTheSurround() throws {
        let way = SIMD3<Double>(0.8, 0.5, 0.6)
        let places = [mirrored(way), mirrored(SIMD3(-way.x, way.y, way.z))]
        let coated = try painted({ $0.coat = 1; $0.coatSize = 0 }, at: places)
        let surround = try painted({
            $0.coat = 1; $0.coatSize = 0
            $0.panels = [.init(toward: Direction3(way), width: 40, height: 30, brightness: 12, color: CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))]
        }, at: places)
        XCTAssertGreaterThan(brightness(surround[0]), brightness(coated[0]) + 40, "\(coated[0]) → \(surround[0])")
        XCTAssertLessThan(brightness(surround[1]), brightness(coated[1]) + 40, "away from the panel the coat shows the sky: \(coated[1]) → \(surround[1])")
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
