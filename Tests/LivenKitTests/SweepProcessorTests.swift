import XCTest
@testable import LivenKit

/// A movie's `frame` formulas swept on many workers cost about the processor time they cost on one. The sweep once
/// spent far more on many: the flat program's rows counted the references of a kept list every thread shared, and the
/// tree copied each formula and its scope for every frame, so threads paid for one another and twelve workers could
/// be slower than one. Each test here loads a small movie on one worker and on eight, its sweep well past the floor
/// that splits it, and bounds the processor time of the eight against the one's: `flat` sweeps a cast member's
/// formulas on the flat program, each reading a kept list sixty-four times, and `tree` the movie's own cheap formulas
/// on the tree, five a thing. The engine reads about 1.4 and 2.6; the bound, `most`, is several times that, so it
/// fails on the cost growing by its kind and not on a busy Mac. Before the sweep's retains were taken out, `flat`
/// read 15.
final class SweepProcessorTests: XCTestCase {
    /// The most processor time eight workers may spend on a sweep, as a multiple of one worker's.
    static let most = 6.0

    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-sweep-cpu-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func write(_ text: String, _ path: String) throws {
        try Data(text.utf8).write(to: scratch.appendingPathComponent(path))
    }

    /// The processor seconds of loading `url` on one worker and on eight, each the least of three loads after one
    /// load that warms what the process keeps across loads, the parsed formulas among it.
    func processor(_ url: URL) throws -> (one: Double, many: Double) {
        _ = try loadDrawing(scene: url)
        func least(_ workers: Int) throws -> Double {
            var best = Double.infinity
            for _ in 0..<3 {
                let (_, seconds) = try cpuSeconds {
                    try Cores.splitting(workers: workers, ignoringFloors: true) { try loadDrawing(scene: url) }
                }
                best = min(best, seconds)
            }
            return best
        }
        return (try least(1), try least(8))
    }

    func testFlatProgramSweepCostsAboutWhatOneWorkerCosts() throws {
        try write("""
        bingo = \"\"\"
        let path = list(k, 64, [60 * cos(k * 5.625) + 8 * sin(k * 22.5), 60 * sin(k * 5.625) - 8 * cos(k * 11.25)])
        let lift = list(k, 64, 10 + 4 * sin(k * 45))
        \"\"\"

        [params]
        speed = 1

        [[shape]]
        kind = "disc"
        color = "red"
        shadow = false
        size = 12
        at = [0, 0]
        frame.at = "= sum(k, 64, path[k] * fract(t * $speed / 3 + k / 64)) / 32"
        frame.size = "= [1, 1] * (10 + lift[floor(fract(t * $speed) * 63)] / 4)"
        frame.opacity = "= 0.5 + 0.5 * fract(t + sum(k, 64, lift[k]) / 6400)"
        """, "props/orbit.toml")
        var movie = "size = [1200, 1200]\nfps = 30\nend = 12\n"
        for k in 0..<96 {
            movie += "\n[[shape]]\ncast-member = \"orbit\"\nat = [\(80 + (k % 8) * 140), \(80 + (k / 8) * 90)]\n"
            movie += "with = { speed = \(1 + k % 5) }\n"
        }
        try write(movie, "flat.liven")
        let (one, many) = try processor(scratch.appendingPathComponent("flat.liven"))
        XCTAssertLessThan(many, one * Self.most, "flat: \(many) s on eight workers against \(one) s on one")
    }

    func testTreeSweepCostsAboutWhatOneWorkerCosts() throws {
        var movie = "size = [1200, 1200]\nfps = 30\nend = 12\n"
        for k in 0..<96 {
            movie += """

            [[shape]]
            kind = "rect"
            color = "blue"
            shadow = false
            size = [20, 20]
            at = [\(80 + (k % 8) * 140), \(80 + (k / 8) * 90)]
            frame.at = "= pose + [\(k % 7) * t, t]"
            frame.tilt = "= \(k % 5 + 1) * t"
            frame.scale = "= 1 + t / 100"
            frame.size = "= pose * (1 + t / 50)"
            frame.opacity = "= fract(t / 4)"

            """
        }
        try write(movie, "tree.liven")
        let (one, many) = try processor(scratch.appendingPathComponent("tree.liven"))
        XCTAssertLessThan(many, one * Self.most, "tree: \(many) s on eight workers against \(one) s on one")
    }
}
