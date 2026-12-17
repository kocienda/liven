import XCTest
import LivenEngine
import simd
@testable import LivenKit

/// The denim sleeve (`Fixtures/cage-denim/`): an open sleeve written as a cage cut down its back by one seam, wearing
/// denim's weave on its surface by the chart that seam unfolds, with a red mark on its front and a green post grown
/// from its side, at rest and swelling. Held by numbers: the chart's stretch against the cage's lengths, the threads
/// unbroken but at the seam, the art on its host from every view, and a warm load equal to a cold one.
final class CageDenimFixtureTests: XCTestCase {
    static let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/cage-denim")
    static let url = folder.appendingPathComponent("denim.liven")

    override func setUpWithError() throws { try requireCarried("neomod") }

    func text() throws -> String { try String(contentsOf: Self.url, encoding: .utf8) }

    func scene(_ text: String? = nil) throws -> Scene {
        try XCTUnwrap(try loadDrawing(text: text ?? self.text(), at: Self.url) as? Scene)
    }

    /// The movie with the moving sleeve left out, seen by a camera `degrees` round the still one from its front.
    func still(degrees: Double) throws -> String {
        let t = try text()
        let cut = try XCTUnwrap(t.range(of: "\n[[shape]]\ncast-member = \"denim-sleeve\"\nid = \"moving\""))
        let a = degrees * .pi / 180
        let at = String(format: "[%.3f, 180, %.3f]", 160 + 700 * sin(a), 700 * cos(a))
        return String(t[..<cut.lowerBound])
            .replacingOccurrences(of: "at = [300, 180, 900]\nlook = [300, 180, 0]", with: "at = \(at)\nlook = [160, 180, 0]")
    }

    func index(_ s: Scene, _ name: String) throws -> Int {
        try XCTUnwrap(s.actors.indices.first { s.named[name] == .shape($0) }, name)
    }

    /// The red of the mark and the green of the post in a picture: how many pixels of each.
    func counts(_ s: Scene, at t: Double = 0, rightOf: Int = 0) throws -> (red: Int, green: Int) {
        let b = try LookBitmap(try s.image(at: t, scale: 1, ground: true))
        var red = 0, green = 0
        for i in stride(from: 0, to: b.bytes.count, by: 4) where (i / 4) % b.width >= rightOf {
            let r = Int(b.bytes[i]), g = Int(b.bytes[i + 1]), bl = Int(b.bytes[i + 2])
            if r > 150, g < 70, bl < 70 { red += 1 }
            if g > 110, r < 90, bl < 110, g > r + 40 { green += 1 }
        }
        return (red, green)
    }

    // MARK: The chart

    /// The sleeve's chart, unfolded once from its cage at rest, keeps its lengths within the bound past which
    /// `liven check` notes a chart; a barrel cannot lie flat exactly, so it strays a little and no more.
    func testTheChartKeepsTheCagesLengths() throws {
        let s = try scene()
        let n = try index(s, "still/skin")
        let made = try XCTUnwrap(s.rootedMeshes[n]?.cage)
        let chart = try XCTUnwrap(made.chart)
        let stray = chart.lengthStray(over: made.cage.points)
        XCTAssertGreaterThan(stray, 0.001, "a barrel strays from flat")
        XCTAssertLessThan(stray, CageChart.strayNoted, "within the bound")
        XCTAssertEqual(chart.seams.count, 4)
        XCTAssertFalse(s.summary.contains { $0.hasPrefix("chart:") && $0.contains("still/skin") }, "no note: \(s.summary)")
    }

    /// A chart past the bound is noted by `liven check`, never refused: the sleeve squeezed to a cone at one end.
    func testAChartPastTheBoundIsNoted() throws {
        let member = try String(contentsOf: Self.folder.appendingPathComponent("props/denim-sleeve.toml"), encoding: .utf8)
        var pinched = member
        for (x, z) in [("0", "44"), ("22", "38.11"), ("38.11", "22"), ("44", "0"), ("38.11", "-22"), ("22", "-38.11"),
                       ("0", "-44"), ("-22", "-38.11"), ("-38.11", "-22"), ("-44", "0"), ("-38.11", "22"), ("-22", "38.11")] {
            func tenth(_ v: String) -> String { String(format: "%.4g", Double(v)! / 10) }
            pinched = pinched.replacingOccurrences(of: "[\(x), 80, \(z)]", with: "[\(tenth(x)), 80, \(tenth(z))]")
        }
        XCTAssertNotEqual(pinched, member)
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("cage-denim-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        try pinched.write(to: folder.appendingPathComponent("props/denim-sleeve.toml"), atomically: true, encoding: .utf8)
        let url = folder.appendingPathComponent("denim.liven")
        try text().write(to: url, atomically: true, encoding: .utf8)
        let s = try XCTUnwrap(try loadDrawing(scene: url) as? Scene)
        let made = try XCTUnwrap(s.rootedMeshes[try index(s, "still/skin")]?.cage)
        let stray = try XCTUnwrap(made.chart).lengthStray(over: made.cage.points)
        XCTAssertGreaterThan(stray, CageChart.strayNoted)
        let line = try XCTUnwrap(s.summary.first { $0.hasPrefix("chart: still/skin") }, "\(s.summary)")
        XCTAssertTrue(line.contains("% from its cage's lengths"), line)
    }

    // MARK: The threads

    /// Every vertex of the drawn surface carries the chart as its lay, the lay runs on unbroken wherever two vertices
    /// stand at one place but on the seam down the back, and the lay's lengths are the surface's within the stray.
    func testTheThreadsAreUnbrokenButAtTheSeam() throws {
        let s = try scene()
        let n = try index(s, "still/skin")
        let mesh = try XCTUnwrap(s.sized(n, step: 1)).mesh
        let lay = try XCTUnwrap(mesh.lay)
        XCTAssertEqual(lay.count, mesh.positions.count)
        // Vertices at one place, grouped by where they stand.
        var byPlace: [SIMD3<Int>: [Int]] = [:]
        for (v, p) in mesh.positions.enumerated() {
            let q = SIMD3<Double>(Double(p.x), Double(p.y), Double(p.z))
            byPlace[SIMD3(Int((q.x * 1000).rounded()), Int((q.y * 1000).rounded()), Int((q.z * 1000).rounded())), default: []].append(v)
        }
        var broken = 0, split = 0
        for (_, vs) in byPlace where vs.count > 1 {
            let laid = vs.map { SIMD2<Double>(Double(lay[$0].x), Double(lay[$0].y)) }
            guard laid.contains(where: { simd_distance($0, laid[0]) > 0.01 }) else { continue }
            let p = mesh.positions[vs[0]]
            if abs(p.x) < 0.5, p.z < 0 { split += 1 } else { broken += 1 }
        }
        XCTAssertEqual(broken, 0, "the lay breaks only at the seam")
        XCTAssertGreaterThan(split, 4, "and the seam splits it")
        // Each edge's length on the chart against its length on the surface.
        var least = Double.infinity, most = 0.0
        let ix = mesh.indices
        for t in stride(from: 0, to: ix.count, by: 3) {
            for k in 0 ..< 3 {
                let a = Int(ix[t + k]), b = Int(ix[t + (k + 1) % 3])
                let pa = mesh.positions[a], pb = mesh.positions[b]
                let surface = simd_distance(SIMD3<Double>(Double(pa.x), Double(pa.y), Double(pa.z)), SIMD3<Double>(Double(pb.x), Double(pb.y), Double(pb.z)))
                guard surface > 0.5 else { continue }
                let r = simd_distance(SIMD2<Double>(Double(lay[a].x), Double(lay[a].y)), SIMD2<Double>(Double(lay[b].x), Double(lay[b].y))) / surface
                least = min(least, r); most = max(most, r)
            }
        }
        XCTAssertGreaterThan(least, 0.75, "no thread pulled much wider than the cloth")
        XCTAssertLessThan(most, 1.5, "nor much narrower")
    }

    /// The weave is drawn across the sleeve's front: a pixel differs from its neighbor a thread over far more than on
    /// the same sleeve with its material's pattern taken out.
    func testTheTwillIsDrawnOnItsFront() throws {
        func busy(_ s: Scene) throws -> Double {
            let b = try LookBitmap(try s.image(at: 0, scale: 1, ground: true))
            func luma(_ x: Int, _ y: Int) -> Int {
                let i = (y * b.width + x) * 4
                return Int(b.bytes[i]) + Int(b.bytes[i + 1]) + Int(b.bytes[i + 2])
            }
            var sum = 0, count = 0
            // The still sleeve's front, clear of the mark at its middle.
            for y in 115 ..< 150 { for x in 125 ..< 195 { sum += abs(luma(x, y) - luma(x + 5, y)); count += 1 } }
            return Double(sum) / Double(count)
        }
        let t = try text()
        let plain = try XCTUnwrap(t.range(of: "pattern = {")).lowerBound
        let line = t[plain...].prefix { $0 != "\n" }
        let bare = t.replacingOccurrences(of: String(line), with: "")
        let woven = try busy(try scene()), smooth = try busy(try scene(bare))
        XCTAssertGreaterThan(woven, smooth * 4 + 20, "the threads are drawn: \(woven) against \(smooth)")
    }

    // MARK: The art

    /// The mark stands on the sleeve's front and the post on its side from every way round, each seen where its side
    /// faces the camera and hidden by the sleeve where it faces away.
    func testTheArtStandsOnItsHostFromEveryView() throws {
        var seen: [Double: (red: Int, green: Int)] = [:]
        for degrees in stride(from: 0.0, to: 360, by: 45) {
            seen[degrees] = try counts(try scene(try still(degrees: degrees)))
        }
        XCTAssertGreaterThan(seen[0]!.red, 150, "the mark faces the camera")
        XCTAssertEqual(seen[180]!.red, 0, "and is hidden by the sleeve from behind")
        XCTAssertGreaterThan(seen.values.filter { $0.green > 20 }.count, 3, "the post is seen from its side's half")
        XCTAssertLessThan(seen.values.filter { $0.green > 0 }.count, 8, "and hidden from the other")
    }

    /// The moving sleeve keeps the chart it unfolded at rest, is blended on the GPU, and carries its mark and post
    /// out as it swells.
    func testTheMovingSleeveKeepsItsChartAndItsArt() throws {
        let s = try scene()
        let still = try index(s, "still/skin"), moving = try index(s, "moving/skin")
        XCTAssertEqual(s.rootedMeshes[moving]?.cage?.chart, s.rootedMeshes[still]?.cage?.chart, "one chart, worked at rest")
        XCTAssertTrue(s.summary.contains("morph: moving/skin blended on the GPU, 1 shape"), "\(s.summary)")
        // Drawn at rest and then swollen by the one scene, so the second picture is painted from what the first
        // kept: the moving mark is not kept where it rested, and stands nearer, so it is drawn larger.
        let rest = try counts(s, at: 0, rightOf: 300), swollen = try counts(s, at: 1, rightOf: 300)
        XCTAssertGreaterThan(swollen.red, rest.red, "the mark comes nearer as the front swells: \(rest) to \(swollen)")
        XCTAssertGreaterThan(swollen.green, 0)
    }

    /// The mark on the moving sleeve is lifted onto the swollen surface, blended on the GPU and smoothed again alike,
    /// and painted there: its marked host is the surface as blended, not as it rests.
    func testTheMarkRidesTheSwellBlendedAndRebuilt() throws {
        for rebuilt in [false, true] {
            let load = { try self.scene() }
            let s = try rebuilt ? XCTUnwrap(try CageMorphing.withheld(load) as Scene) : load()
            let mark = try index(s, "moving/mark")
            let lens = s.formLens(s.camera(at: 1))
            let (pose, _) = try XCTUnwrap(s.framePose(s.actors[mark], 1))
            let art = try XCTUnwrap(s.formDrawn(mark, pose, at: 1, lens: lens)?.surface?.mesh, "drawn, rebuilt \(rebuilt)")
            // The front rests 56 px out at 240 tall, and swells 16 more; drawn, the smoothed front stands a little in.
            XCTAssertGreaterThan(art.positions.map { Double($0.z) }.max() ?? 0, 60, "on the swollen front, rebuilt \(rebuilt)")
            XCTAssertGreaterThan(try counts(s, at: 1, rightOf: 300).red, 300, "and painted there, rebuilt \(rebuilt)")
        }
    }

    // MARK: Loading

    /// A load that takes what the load before it kept makes the sleeve a cold load makes.
    func testAWarmLoadEqualsAColdOne() throws {
        let t = try text()
        let memory = LoadMemory()
        _ = try loadDrawing(text: t, at: Self.url, memory: memory)
        for (was, now) in [("at = [160, 180]", "at = [165, 185]"), ("swell = \"= 16 * t\"", "swell = \"= 12 * t\"")] {
            let edited = t.replacingOccurrences(of: was, with: now)
            XCTAssertNotEqual(edited, t)
            let warm = try XCTUnwrap(try loadDrawing(text: edited, at: Self.url, memory: memory) as? Scene)
            let cold = try XCTUnwrap(try loadDrawing(text: edited, at: Self.url) as? Scene)
            for name in ["still/skin", "moving/skin"] {
                let a = try index(warm, name), b = try index(cold, name)
                XCTAssertEqual(warm.rootedMeshes[a]?.cage?.chart, cold.rootedMeshes[b]?.cage?.chart, name)
                XCTAssertEqual(warm.rootedMeshes[a]?.cage?.cage, cold.rootedMeshes[b]?.cage?.cage, name)
            }
            for time in [0.0, 0.5] {
                let a = try XCTUnwrap(try warm.image(at: time, panels: []).dataProvider?.data as Data?)
                let b = try XCTUnwrap(try cold.image(at: time, panels: []).dataProvider?.data as Data?)
                XCTAssertEqual(a, b, "\(now) at \(time)")
            }
        }
    }
}
