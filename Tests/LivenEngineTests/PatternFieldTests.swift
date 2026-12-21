import CoreGraphics
@testable import LivenEngine
import Metal
import simd
import XCTest

/// The pattern frame's math: `PatternField`, its Swift twin, held equal to the shaders' `Patterns` part at sample
/// points by a kernel compiled from the same text; each filtered feature's mean held to its true average over the
/// footprint; and a small mottled ball moving across frames, its color held steady.
final class PatternFieldTests: XCTestCase {
    /// The sample points: places across many lattice cells, footprints from far under a cell to far past it, and the
    /// ramps', pulses' and highlights' inputs.
    struct Sample {
        var p: SIMD3<Float>
        var fp: Float
        var x: Float
        var a: Float
        var b: Float
        var fx: Float
        var duty: Float
        var seed: UInt32
    }

    func samples() -> [Sample] {
        var out: [Sample] = []
        var g = SystemRandomNumberGenerator()
        for k in 0 ..< 256 {
            let p = SIMD3<Float>(Float.random(in: -40 ... 40, using: &g), Float.random(in: -40 ... 40, using: &g), Float.random(in: -40 ... 40, using: &g))
            let fp = Float(pow(2.0, Double.random(in: -6 ... 3, using: &g)))
            let a = Float.random(in: -1 ... 1, using: &g)
            let b = a + (k % 4 == 0 ? 0 : Float.random(in: 0 ... 1, using: &g))
            out.append(Sample(p: p, fp: fp, x: Float.random(in: -3 ... 3, using: &g), a: a, b: b,
                              fx: k % 5 == 0 ? 0 : Float(pow(2.0, Double.random(in: -6 ... 1, using: &g))),
                              duty: Float.random(in: 0.05 ... 0.95, using: &g), seed: UInt32(k % 7)))
        }
        return out
    }

    /// The shader's answers at each sample: noise, the filtered fractal, keep, ramp, pulses and Toksvig's exponent.
    func shaderAnswers(_ samples: [Sample]) throws -> [[Float]] {
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice(), "no Metal device")
        let kernel = """
        #include <metal_stdlib>
        using namespace metal;
        \(Shaders.patternMath)
        struct Sample { packed_float3 p; float fp; float x; float a; float b; float fx; float duty; uint seed; };
        kernel void answer(const device Sample *s [[buffer(0)]], device float *out [[buffer(1)]], uint i [[thread_position_in_grid]]) {
            Sample q = s[i];
            float3 p = float3(q.p);
            out[i * 6 + 0] = lit_noise(p, q.seed);
            out[i * 6 + 1] = lit_fractal(p, q.seed, 3u, q.fp);
            out[i * 6 + 2] = pattern_keep(1.0, q.fp);
            out[i * 6 + 3] = pattern_ramp(q.x, q.a, q.b, q.fx);
            out[i * 6 + 4] = pattern_pulses(q.x, q.duty, q.fx);
            out[i * 6 + 5] = pattern_toksvig(64.0, q.fp);
        }
        """
        let options = MTLCompileOptions()
        options.preserveInvariance = true
        let library = try device.makeLibrary(source: kernel, options: options)
        let pipeline = try device.makeComputePipelineState(function: try XCTUnwrap(library.makeFunction(name: "answer")))
        var packed: [Float] = []
        for s in samples {
            packed += [s.p.x, s.p.y, s.p.z, s.fp, s.x, s.a, s.b, s.fx, s.duty, Float(bitPattern: s.seed)]
        }
        let input = try XCTUnwrap(device.makeBuffer(bytes: packed, length: packed.count * 4))
        let output = try XCTUnwrap(device.makeBuffer(length: samples.count * 6 * 4))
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
        let floats = output.contents().bindMemory(to: Float.self, capacity: samples.count * 6)
        return (0 ..< samples.count).map { i in (0 ..< 6).map { floats[i * 6 + $0] } }
    }

    /// The Swift twin gives what the shader gives at every sample, within the GPU's own rounding.
    func testTheFieldIsTheShadersOwn() throws {
        let samples = samples()
        let gpu = try shaderAnswers(samples)
        for (s, g) in zip(samples, gpu) {
            let cpu: [Float] = [
                PatternField.noise(s.p, seed: s.seed),
                PatternField.fractal(s.p, seed: s.seed, octaves: 3, fp: s.fp),
                PatternField.keep(1, fp: s.fp),
                PatternField.ramp(s.x, s.a, s.b, fx: s.fx),
                PatternField.pulses(s.x, duty: s.duty, fx: s.fx),
                PatternField.toksvig(64, variance: s.fp),
            ]
            for (k, (c, v)) in zip(cpu, g).enumerated() {
                XCTAssertEqual(c, v, accuracy: 2e-3 * max(1, abs(c)), "answer \(k) at \(s)")
            }
        }
    }

    /// The same seed gives the same field, and another seed another.
    func testTheSeedFixesTheField() {
        let p = SIMD3<Float>(3.3, -7.1, 12.6)
        XCTAssertEqual(PatternField.fractal(p, seed: 5, octaves: 3, fp: 0.01), PatternField.fractal(p, seed: 5, octaves: 3, fp: 0.01))
        XCTAssertNotEqual(PatternField.fractal(p, seed: 5, octaves: 3, fp: 0.01), PatternField.fractal(p, seed: 6, octaves: 3, fp: 0.01))
    }

    /// A feature is whole at 4 px and more, gone at 2 px and less; the noise's octaves past the pixel fall to their
    /// mean, 0, so a cell spanning less than 2 px reads as the noise's mean.
    func testFeaturesFadeToTheirMeanUnderTwoPixels() {
        XCTAssertEqual(PatternField.keep(4, fp: 1), 1)
        XCTAssertEqual(PatternField.keep(8, fp: 1), 1)
        XCTAssertEqual(PatternField.keep(2, fp: 1), 0)
        XCTAssertEqual(PatternField.keep(1, fp: 1), 0)
        XCTAssertGreaterThan(PatternField.keep(3, fp: 1), 0)
        XCTAssertLessThan(PatternField.keep(3, fp: 1), 1)
        var g = SystemRandomNumberGenerator()
        for _ in 0 ..< 64 {
            let p = SIMD3<Float>(Float.random(in: -20 ... 20, using: &g), Float.random(in: -20 ... 20, using: &g), Float.random(in: -20 ... 20, using: &g))
            XCTAssertEqual(PatternField.fractal(p, seed: 1, octaves: 3, fp: 0.6), 0, "a cell under 2 px is its mean")
        }
        // At a footprint far under the cell, the filtered noise is the noise itself.
        let p = SIMD3<Float>(1.37, 2.71, -0.4)
        let whole = (PatternField.noise(p, seed: 2) + 0.5 * PatternField.noise(p * 2, seed: 3) + 0.25 * PatternField.noise(p * 4, seed: 4)) / 1.75
        XCTAssertEqual(PatternField.fractal(p, seed: 2, octaves: 3, fp: 0.01), whole, accuracy: 1e-6)
    }

    /// A ramp's and a pulse train's filtered values are their true averages over the footprint, worked by summing
    /// the sharp profile finely across it.
    func testEdgesAreTheirTrueAverageOverTheFootprint() {
        func averaged(_ f: (Float) -> Float, _ x: Float, _ fx: Float) -> Float {
            let n = 4000
            return (0 ..< n).reduce(Float(0)) { s, k in s + f(x - 0.5 * fx + fx * (Float(k) + 0.5) / Float(n)) } / Float(n)
        }
        var g = SystemRandomNumberGenerator()
        for _ in 0 ..< 200 {
            let x = Float.random(in: -3 ... 3, using: &g), fx = Float.random(in: 0.01 ... 2.5, using: &g)
            let a = Float.random(in: -1 ... 1, using: &g), b = a + Float.random(in: 0 ... 1, using: &g)
            XCTAssertEqual(PatternField.ramp(x, a, b, fx: fx), averaged({ PatternField.ramp($0, a, b, fx: 0) }, x, fx), accuracy: 2e-3)
            let duty = Float.random(in: 0.05 ... 0.95, using: &g)
            if fx < 1 {
                XCTAssertEqual(PatternField.pulses(x, duty: duty, fx: fx), averaged({ PatternField.pulses($0, duty: duty, fx: 0) }, x, fx), accuracy: 2e-3)
            } else {
                XCTAssertEqual(PatternField.pulses(x, duty: duty, fx: fx), duty, "a box a period wide or more is the train's mean")
            }
        }
    }

    /// Toksvig's widening leaves a highlight with no faded bump as it was and widens it more as the bump's slope
    /// varies more.
    func testAFadedBumpWidensTheHighlight() {
        XCTAssertEqual(PatternField.toksvig(256, variance: 0), 256)
        var last: Float = 256
        for v: Float in [0.001, 0.01, 0.1, 0.5, 2] {
            let e = PatternField.toksvig(256, variance: v)
            XCTAssertLessThan(e, last)
            XCTAssertGreaterThan(e, 0)
            last = e
        }
    }

    /// A random frame of a surface's footprint across one fragment: the world point's two steps, the place's two
    /// steps in the pattern's units, unlike them in length and angle, and the normal, either side of the steps.
    struct Footprint {
        var dwx: SIMD3<Float>
        var dwy: SIMD3<Float>
        var dpx: SIMD3<Float>
        var dpy: SIMD3<Float>
        var n: SIMD3<Float>
        var slope: SIMD3<Float>
        var way: SIMD3<Float>
    }

    func footprints() -> [Footprint] {
        var g = SystemRandomNumberGenerator()
        func v(_ r: ClosedRange<Float>) -> SIMD3<Float> {
            SIMD3(Float.random(in: r, using: &g), Float.random(in: r, using: &g), Float.random(in: r, using: &g))
        }
        return (0 ..< 256).map { k in
            let dwx = v(-1 ... 1) * Float.random(in: 0.2 ... 3, using: &g)
            var dwy = v(-1 ... 1)
            dwy -= simd_dot(dwy, dwx) / simd_dot(dwx, dwx) * dwx * Float.random(in: 0 ... 0.7, using: &g)
            let side: Float = k % 2 == 0 ? 1 : -1
            let n = side * simd_normalize(simd_cross(dwx, dwy))
            let scale = Float(pow(2.0, Double.random(in: -4 ... 3, using: &g)))
            let dpx = v(-1 ... 1) * scale, dpy = v(-1 ... 1) * scale
            return Footprint(dwx: dwx, dwy: dwy, dpx: dpx, dpy: dpy, n: n, slope: v(-2 ... 2) / scale, way: v(-1 ... 1))
        }
    }

    /// The shader's bumped normal and carried way at each footprint, six numbers each.
    func shaderSurfaceAnswers(_ prints: [Footprint]) throws -> [[Float]] {
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice(), "no Metal device")
        let kernel = """
        #include <metal_stdlib>
        using namespace metal;
        \(Shaders.patternMath)
        struct Print { packed_float3 dwx; packed_float3 dwy; packed_float3 dpx; packed_float3 dpy; packed_float3 n; packed_float3 slope; packed_float3 way; };
        kernel void answer(const device Print *s [[buffer(0)]], device float *out [[buffer(1)]], uint i [[thread_position_in_grid]]) {
            Print q = s[i];
            float3 n = pattern_bumped(float3(q.n), float3(q.slope), float3(q.dpx), float3(q.dpy), float3(q.dwx), float3(q.dwy));
            float3 w = pattern_way(float3(q.way), float3(q.dpx), float3(q.dpy), float3(q.dwx), float3(q.dwy));
            out[i * 6 + 0] = n.x; out[i * 6 + 1] = n.y; out[i * 6 + 2] = n.z;
            out[i * 6 + 3] = w.x; out[i * 6 + 4] = w.y; out[i * 6 + 5] = w.z;
        }
        """
        let library = try device.makeLibrary(source: kernel, options: MTLCompileOptions())
        let pipeline = try device.makeComputePipelineState(function: try XCTUnwrap(library.makeFunction(name: "answer")))
        var packed: [Float] = []
        for p in prints {
            for u in [p.dwx, p.dwy, p.dpx, p.dpy, p.n, p.slope, p.way] { packed += [u.x, u.y, u.z] }
        }
        let input = try XCTUnwrap(device.makeBuffer(bytes: packed, length: packed.count * 4))
        let output = try XCTUnwrap(device.makeBuffer(length: prints.count * 6 * 4))
        let queue = try XCTUnwrap(device.makeCommandQueue())
        let commands = try XCTUnwrap(queue.makeCommandBuffer())
        let encoder = try XCTUnwrap(commands.makeComputeCommandEncoder())
        encoder.setComputePipelineState(pipeline)
        encoder.setBuffer(input, offset: 0, index: 0)
        encoder.setBuffer(output, offset: 0, index: 1)
        encoder.dispatchThreads(MTLSize(width: prints.count, height: 1, depth: 1), threadsPerThreadgroup: MTLSize(width: 64, height: 1, depth: 1))
        encoder.endEncoding()
        commands.commit()
        commands.waitUntilCompleted()
        let floats = output.contents().bindMemory(to: Float.self, capacity: prints.count * 6)
        return (0 ..< prints.count).map { i in (0 ..< 6).map { floats[i * 6 + $0] } }
    }

    /// The Swift twin's bump and way are the shader's at every footprint.
    func testTheBumpAndTheWayAreTheShadersOwn() throws {
        let prints = footprints()
        let gpu = try shaderSurfaceAnswers(prints)
        for (p, g) in zip(prints, gpu) {
            let n = PatternField.bumped(p.n, slope: p.slope, dpx: p.dpx, dpy: p.dpy, dwx: p.dwx, dwy: p.dwy)
            let w = PatternField.way(p.way, dpx: p.dpx, dpy: p.dpy, dwx: p.dwx, dwy: p.dwy)
            let cpu = [n.x, n.y, n.z, w.x, w.y, w.z]
            for (k, (c, v)) in zip(cpu, g).enumerated() {
                XCTAssertEqual(c, v, accuracy: 2e-3, "answer \(k) at \(p)")
            }
        }
    }

    /// The bumped normal is the true normal of the surface raised by the height field: a plane through the world
    /// steps, each point lifted along the normal by the height, carried into the world's length by the footprints'
    /// area ratio. Held on every footprint, whichever side the normal faces and however the place is laid.
    func testTheBumpIsTheRaisedSurfacesNormal() {
        for p in footprints() {
            let s = (simd_length(simd_cross(p.dwx, p.dwy)) / simd_length(simd_cross(p.dpx, p.dpy))).squareRoot()
            let du = p.dwx + s * simd_dot(p.slope, p.dpx) * p.n
            let dv = p.dwy + s * simd_dot(p.slope, p.dpy) * p.n
            var truth = simd_normalize(simd_cross(du, dv))
            if simd_dot(truth, p.n) < 0 { truth = -truth }
            let n = PatternField.bumped(p.n, slope: p.slope, dpx: p.dpx, dpy: p.dpy, dwx: p.dwx, dwy: p.dwy)
            XCTAssertEqual(simd_length(n - truth), 0, accuracy: 1e-4, "at \(p)")
        }
    }

    /// A thing drawn `c` times its size, its pattern's place moving `1 / c` as far across a fragment, tilts the light
    /// as it does at its own size: its relief grows with it, so the bump keeps its depth as the thing is scaled.
    func testTheBumpScalesWithTheThing() {
        let dwx = SIMD3<Float>(0.7, 0, 0), dwy = SIMD3<Float>(0, 0.7, 0), n = SIMD3<Float>(0, 0, 1)
        let slope = SIMD3<Float>(0.4, -0.25, 0)
        var answers: [SIMD3<Float>] = []
        for c: Float in [0.25, 1, 8] {
            let n2 = PatternField.bumped(n, slope: slope, dpx: dwx / c, dpy: dwy / c, dwx: dwx, dwy: dwy)
            answers.append(n2)
        }
        XCTAssertEqual(simd_length(answers[0] - answers[1]), 0, accuracy: 1e-5)
        XCTAssertEqual(simd_length(answers[2] - answers[1]), 0, accuracy: 1e-5)
        XCTAssertEqual(simd_length(answers[1] - simd_normalize(SIMD3(-0.4, 0.25, 1))), 0, accuracy: 1e-5)
    }

    /// A way written as a mix of the place's two steps is the same mix of the world's, in the tangent plane; with no
    /// place to read, there is none. The mixes are taken round a circle, so none cancels to a way too short to read.
    func testTheWayIsCarriedIntoTheWorld() {
        for p in footprints() {
            for k in 0 ..< 8 {
                let angle = Float(k) * .pi / 4 + 0.3
                let a = cos(angle), b = sin(angle)
                let w = PatternField.way(a * p.dpx + b * p.dpy, dpx: p.dpx, dpy: p.dpy, dwx: p.dwx, dwy: p.dwy)
                let truth = simd_normalize(a * p.dwx + b * p.dwy)
                XCTAssertEqual(simd_length(w - truth), 0, accuracy: 1e-3, "at \(p)")
                XCTAssertEqual(simd_dot(w, p.n), 0, accuracy: 1e-3)
            }
        }
        XCTAssertEqual(PatternField.way(SIMD3(1, 0, 0), dpx: .zero, dpy: .zero, dwx: SIMD3(1, 0, 0), dwy: SIMD3(0, 1, 0)), .zero)
        XCTAssertEqual(PatternField.bumped(SIMD3(0, 0, 1), slope: SIMD3(5, 5, 5), dpx: .zero, dpy: .zero, dwx: SIMD3(1, 0, 0), dwy: SIMD3(0, 1, 0)), SIMD3(0, 0, 1))
    }

    /// A lit ball whose pattern lays no slope, color or gloss on it, in space and on its surface, is drawn pixel for
    /// pixel as the ball with none: the frame, the bump and the way change nothing until a kind gives them something.
    func testAPatternThatGivesNothingChangesNoPixel() throws {
        let painting = SurfacePainting()
        let (positions, indices) = SurfaceLayTests.ball(radius: 40, rows: 24, columns: 48)
        let mesh = SurfaceMesh(positions: positions, normals: positions.map { simd_normalize($0) }, indices: indices)
        let color = CGColor(srgbRed: 0.6, green: 0.5, blue: 0.4, alpha: 1)
        func picture(_ pattern: PatternPaint?) throws -> [[Int]] {
            var paint = SurfacePaint(color: color, light: Direction3(-0.4, 0.5, 0.75))
            var lit = SurfacePaint.Lit(size: 0.4, strength: 0.6, sky: CGColor(srgbRed: 0.8, green: 0.85, blue: 1, alpha: 1), ambient: 0.3)
            lit.pattern = pattern
            paint.lit = lit
            let item = FramePlan.Item(source: .shape(0), place: .identity, ops: [.surface(mesh, paint)], route: .direct)
            let shot = try painting.paint([item])
            let (cx, cy) = painting.projected(Point3(0, 0, 0))
            var out: [[Int]] = []
            for y in stride(from: cy - 44, through: cy + 44, by: 2) {
                for x in stride(from: cx - 44, through: cx + 44, by: 2) { out.append(shot.at(x, y)) }
            }
            return out
        }
        let bare = try picture(nil)
        for onSurface in [false, true] {
            var pattern = PatternPaint(kind: .rings, onSurface: onSurface, seed: 3)
            pattern.bump = 1
            pattern.gloss = 1
            XCTAssertEqual(try picture(pattern), bare, onSurface ? "on the surface" : "in space")
        }
    }

    /// A small ball whose mottle is far finer than a pixel, moved a fraction of a pixel at a time: each picture's
    /// ball is its color's mean, even across it, and steady from frame to frame, where unfiltered noise would
    /// speckle and flicker.
    func testASmallMottledBallDoesNotShimmer() throws {
        let painting = SurfacePainting()
        let (positions, indices) = SurfaceLayTests.ball(radius: 20, rows: 24, columns: 48)
        let mesh = SurfaceMesh(positions: positions, normals: positions.map { simd_normalize($0) }, indices: indices)
        let color = CGColor(srgbRed: 0.6, green: 0.5, blue: 0.4, alpha: 1)
        func picture(_ dx: Double) throws -> (mean: Double, spread: Double) {
            var paint = SurfacePaint(color: color, light: Direction3(0, 0, 1))
            var lit = SurfacePaint.Lit(size: 0, strength: 0, sky: CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1), ambient: 1)
            lit.mottle = 1
            lit.mottleSize = 0.25
            paint.lit = lit
            let move = Transform3.move(Direction3(dx, 0, 0))
            paint.toWorld = move
            let item = FramePlan.Item(source: .shape(0), place: move, ops: [.surface(mesh, paint)], route: .direct)
            let shot = try painting.paint([item])
            let (cx, cy) = painting.projected(Point3(dx, 0, 0))
            var values: [Double] = []
            for y in cy - 6 ... cy + 6 {
                for x in cx - 6 ... cx + 6 { values.append(Double(shot.at(x, y)[1])) }
            }
            let mean = values.reduce(0, +) / Double(values.count)
            let spread = (values.map { ($0 - mean) * ($0 - mean) }.reduce(0, +) / Double(values.count)).squareRoot()
            return (mean, spread)
        }
        var means: [Double] = []
        for k in 0 ..< 8 {
            let p = try picture(Double(k) * 0.23)
            XCTAssertLessThan(p.spread, 1.5, "frame \(k): the ball's middle is even, its mottle faded to its mean")
            means.append(p.mean)
        }
        let low = means.min()!, high = means.max()!
        XCTAssertLessThan(high - low, 1.5, "the ball's color holds steady as it moves: \(means)")
    }
}
