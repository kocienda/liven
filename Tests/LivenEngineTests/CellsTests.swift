import XCTest
import Metal
import simd
@testable import LivenEngine

/// The `cells` kind by numbers: the Swift twin held to the shader at sample points, each place taking its nearest
/// seed and the true distance to its border, the palette's shares, the dome's slope, the crease, the cells' exact
/// mean under the pixel and as the average of their detail, and the seed.
final class CellsTests: XCTestCase {
    let base = SIMD3<Float>(0.5, 0.45, 0.4)

    /// A granite with every feature: four colors in uneven shares and a crease.
    func granite() -> PatternPaint.Cells {
        var c = PatternPaint.Cells()
        c.size = 12
        c.jitter = 1
        c.colors = [SIMD3(0.6, 0.58, 0.55), SIMD3(0.1, 0.1, 0.1), SIMD3(0.7, 0.4, 0.35), SIMD3(0.9, 0.9, 0.88)]
        c.shares = [0.5, 0.25, 0.15, 0.1]
        c.crease = 0.8
        c.creaseWidth = 1.2
        return c
    }

    func sample(_ p: SIMD3<Float>, _ c: PatternPaint.Cells, fp: Float = 0.01, seed: UInt32 = 1) -> PatternField.KindSample {
        PatternField.cells(p, fp: fp, seed: seed, words: c.words, base: base)
    }

    /// The shader's cells at each place and footprint, eleven numbers each: color, slope, way, gloss and variance.
    func shaderAnswers(_ words: [SIMD4<Float>], _ places: [(SIMD3<Float>, Float)], seed: UInt32) throws -> [[Float]] {
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice(), "no Metal device")
        let kernel = """
        #include <metal_stdlib>
        using namespace metal;
        \(Shaders.patternMath)
        struct Place { packed_float3 p; float fp; };
        kernel void answer(const device Place *s [[buffer(0)]], device float *out [[buffer(1)]], constant float4 *words [[buffer(2)]],
                           constant uint &count [[buffer(3)]], constant uint &seed [[buffer(4)]], uint i [[thread_position_in_grid]]) {
            KindSample k = pattern_cells(float3(s[i].p), s[i].fp, seed, words, count, float3(\(base.x), \(base.y), \(base.z)));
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

    /// Places spread through a box in the member's space, with footprints from a sixteenth of a px to eight.
    func places(_ n: Int, within r: Float = 200) -> [(SIMD3<Float>, Float)] {
        var g = SystemRandomNumberGenerator()
        return (0 ..< n).map { _ in
            (SIMD3(Float.random(in: -r ... r, using: &g), Float.random(in: -r ... r, using: &g), Float.random(in: -r ... r, using: &g)),
             Float(pow(2.0, Double.random(in: -4 ... 3, using: &g))))
        }
    }

    /// The Swift twin gives what the shader gives across a granite, a pebble with no jitter left and cells laid flat,
    /// within the GPU's own rounding; a place within a float's rounding of a border may land in the other cell.
    func testTheCellsAreTheShadersOwn() throws {
        var pebble = granite()
        pebble.jitter = 0.4
        pebble.crease = 1
        pebble.creaseWidth = 3
        var plain = PatternPaint.Cells()
        plain.size = 30
        for (name, cells) in [("granite", granite()), ("pebble", pebble), ("plain", plain)] {
            let words = cells.words
            let at = places(384)
            let gpu = try shaderAnswers(words, at, seed: 9)
            var differ = 0
            for ((p, fp), shader) in zip(at, gpu) {
                let cpu = answers(PatternField.cells(p, fp: fp, seed: 9, words: words, base: base))
                if zip(cpu, shader).contains(where: { abs($0 - $1) > 2e-3 * max(1, abs($0)) }) { differ += 1 }
            }
            XCTAssertLessThanOrEqual(differ, 8, "\(name): places where the twin and the shader differ, of \(at.count)")
        }
    }

    /// Each place takes the seed nearest it among a wider search than the shader's, and its border distance is the
    /// least distance to a plane halfway to any other seed: Worley's cells exactly, at full jitter and at none.
    func testEachPlaceTakesItsNearestSeedAndItsBorder() {
        for jitter: Float in [1, 0.5, 0] {
            var wrong = 0, far: Float = 0
            for (p, _) in places(600, within: 20) {
                let near = PatternField.nearestCell(p, jitter: jitter, seed: 4)
                let f = SIMD3<Int32>(Int32(p.x.rounded(.down)), Int32(p.y.rounded(.down)), Int32(p.z.rounded(.down)))
                var seeds: [SIMD3<Float>] = []
                for dz: Int32 in -3 ... 3 { for dy: Int32 in -3 ... 3 { for dx: Int32 in -3 ... 3 {
                    seeds.append(PatternField.cellSeed(f &+ SIMD3(dx, dy, dz), jitter: jitter, seed: 4))
                } } }
                let nearest = seeds.min { simd_length_squared(p - $0) < simd_length_squared(p - $1) }!
                if simd_length(nearest - near.seed) > 1e-5 { wrong += 1; continue }
                let border = seeds.filter { simd_length($0 - nearest) > 1e-5 }.map {
                    simd_dot(0.5 * (nearest + $0) - p, simd_normalize($0 - nearest))
                }.min()!
                far = max(far, abs(border - near.border))
                XCTAssertGreaterThanOrEqual(near.border, -1e-5, "a place stands inside its own cell")
            }
            XCTAssertLessThanOrEqual(wrong, 3, "jitter \(jitter): places given another seed than their nearest, of 600")
            XCTAssertLessThan(far, 0.02, "jitter \(jitter): the farthest a border distance strays, in cells")
        }
    }

    /// The share of cells in each color of the palette follows the shares written, and the palette's colors are the
    /// colors written; a palette with one share is one color.
    func testThePaletteTakesItsShares() {
        var c = granite()
        c.crease = 0
        var counts = [Int](repeating: 0, count: 4)
        let colors = c.colors.map { SIMD3<Float>($0!) }
        var seen = Set<SIMD3<Int32>>()
        for (p, _) in places(6000, within: 400) {
            let near = PatternField.nearestCell(p / Float(c.size), jitter: 1, seed: 1)
            if !seen.insert(near.cell).inserted { continue }
            let k = sample(near.seed * Float(c.size), c)
            let found = colors.indices.min { simd_length(colors[$0] - k.color) < simd_length(colors[$1] - k.color) }!
            XCTAssertLessThan(simd_length(colors[found] - k.color), 1e-4, "a cell's middle is its color, uncreased")
            counts[found] += 1
        }
        let total = Double(counts.reduce(0, +))
        XCTAssertGreaterThan(total, 2000)
        for (k, share) in c.shares.enumerated() {
            XCTAssertEqual(Double(counts[k]) / total, share, accuracy: 0.04, "color \(k + 1)'s share of the cells")
        }
        var one = PatternPaint.Cells()
        one.size = 10
        for (p, _) in places(50) { XCTAssertEqual(sample(p, one).color, base, "a palette of one share is the surface's own color") }
    }

    /// Each cell stands as a dome whose slope is the change of its height, which falls with the square of the
    /// distance from its seed, so two cells meet at one height; the crease's side falls toward the border.
    func testTheDomeAndTheCreaseFall() {
        var c = granite()
        c.crease = 0
        let size = Float(c.size)
        func height(_ p: SIMD3<Float>) -> Float {
            let near = PatternField.nearestCell(p / size, jitter: 1, seed: 1)
            return -Shaders.cellsRise * size * 4 * simd_length_squared(p / size - near.seed)
        }
        for (p, _) in places(200, within: 100) {
            let near = PatternField.nearestCell(p / size, jitter: 1, seed: 1)
            if near.border * size < 0.1 { continue }
            let h: Float = 0.01
            let numeric = SIMD3((height(p + SIMD3(h, 0, 0)) - height(p - SIMD3(h, 0, 0))) / (2 * h),
                                (height(p + SIMD3(0, h, 0)) - height(p - SIMD3(0, h, 0))) / (2 * h),
                                (height(p + SIMD3(0, 0, h)) - height(p - SIMD3(0, 0, h))) / (2 * h))
            XCTAssertLessThan(simd_length(sample(p, c).slope - numeric), 1e-3, "the dome's slope at \(p)")
        }
        // Two cells meet at one height: just either side of a border the heights agree.
        for (p, _) in places(100, within: 100) {
            let near = PatternField.nearestCell(p / size, jitter: 1, seed: 1)
            let onBorder = p + near.out * near.border * size
            let a = height(onBorder - near.out * 0.002), b = height(onBorder + near.out * 0.002)
            XCTAssertEqual(a, b, accuracy: 0.01, "the heights either side of a border")
        }
        // Inside the crease the slope carries a fall toward the border; outside it, none.
        let creased = granite()
        for (p, _) in places(300, within: 100) {
            let near = PatternField.nearestCell(p / size, jitter: 1, seed: 1)
            let dome = -Shaders.cellsRise * 8 * (p / size - near.seed)
            let fall = sample(p, creased).slope - dome
            if near.border * size < Float(creased.creaseWidth) {
                XCTAssertLessThan(simd_length(fall + Shaders.cellsCreaseDepth * Float(creased.crease) * near.out), 1e-4)
            } else {
                XCTAssertLessThan(simd_length(fall), 1e-5)
            }
        }
    }

    /// A crease darkens at the border and not past its width, and is duller there.
    func testTheCreaseDarkensWhereCellsMeet() {
        let c = granite()
        var bare = c
        bare.crease = 0
        let size = Float(c.size)
        var checked = 0
        for (p, _) in places(800, within: 100) {
            let near = PatternField.nearestCell(p / size, jitter: 1, seed: 1)
            let middle = sample(near.seed * size, bare).color
            let at = sample(p, c)
            if near.border * size < 0.05 {
                let dark = 1 - Shaders.cellsCreaseDark * Float(c.crease)
                XCTAssertLessThan(simd_length(at.color - middle * dark), 0.03, "a place on the border is darkened")
                XCTAssertLessThan(at.gloss, -0.2)
                checked += 1
            } else if near.border * size > Float(c.creaseWidth) + 0.05 {
                XCTAssertLessThan(simd_length(at.color - middle), 1e-4, "a place past the crease is its cell's color")
                XCTAssertEqual(at.gloss, 0, accuracy: 1e-4)
            }
        }
        XCTAssertGreaterThan(checked, 0)
    }

    /// Below the pixel the cells are their mean, and that mean is the average of the drawn detail over the volume
    /// within a small color difference, for a granite, a pebble with a wide crease and cells with no jitter; the
    /// slope fades to none and widens the highlight.
    func testTheMeanIsTheAverageOfTheDetail() {
        var pebble = granite()
        pebble.jitter = 0.4
        pebble.creaseWidth = 3
        var cubes = granite()
        cubes.jitter = 0
        for (name, c) in [("granite", granite()), ("pebble", pebble), ("cubes", cubes)] {
            var sum = SIMD3<Float>.zero, n: Float = 0
            for (p, _) in places(40_000, within: 600) {
                sum += sample(p, c).color
                n += 1
            }
            let average = sum / n
            let under = sample(SIMD3(3, 4, 5), c, fp: Float(c.size))
            XCTAssertLessThan(simd_length(under.color - average), 0.015, "\(name): the mean against the detail's average")
            XCTAssertEqual(under.slope, .zero, "\(name): no slope under the pixel")
            XCTAssertGreaterThan(under.variance, 0, "\(name): the faded slope widens the highlight")
        }
    }

    /// The same seed gives the same field, and another seed other cells.
    func testTheSeedFixesTheField() {
        let c = granite()
        var differ = 0
        for (p, _) in places(200) {
            XCTAssertEqual(answers(sample(p, c, seed: 5)), answers(sample(p, c, seed: 5)))
            if answers(sample(p, c, seed: 5)) != answers(sample(p, c, seed: 6)) { differ += 1 }
        }
        XCTAssertGreaterThan(differ, 100)
    }

    /// The words lay out the size, jitter, crease, the four colors, written or not, and the shares.
    func testTheWordsLayOutTheNumbers() {
        var c = granite()
        c.colors[2] = nil
        let w = c.words
        XCTAssertEqual(w.count, Shaders.cellsWords)
        XCTAssertEqual(w[0], SIMD4(12, 1, 0.8, 1.2))
        XCTAssertEqual(w[1].w, 1)
        XCTAssertEqual(w[3], .zero)
        XCTAssertEqual(w[5], SIMD4(0.5, 0.25, 0.15, 0.1))
    }
}
