import CoreGraphics
import simd
@testable import LivenEngine
import XCTest

/// `SurfaceTone`, the CPU form of the fragment shader's tone step, held equal to the shader by painting: a grid of
/// quads facing the camera, each with one normal of its own at every corner so it is painted in one tone, the normals
/// swept over the sphere, and each quad's pixel read and held to the tone the CPU form gives its normal.
final class SurfaceToneTests: XCTestCase {
    let painting = SurfacePainting()
    /// The ramp's colors, twelve, the most a surface holds, each told apart by its channels, and the shine's.
    let ramp: [(CGColor, [Int])] = [(1, 0, 0), (0, 1, 0), (0, 0, 1), (1, 1, 0), (0, 1, 1), (1, 0.5, 0), (0.5, 0, 1), (0, 0.5, 0),
                                    (1, 1, 1), (0.5, 0.5, 0.5), (0, 0, 0), (1, 0, 0.5)].map { r, g, b in
        (CGColor(srgbRed: r, green: g, blue: b, alpha: 1), [Int((r * 255).rounded()), Int((g * 255).rounded()), Int((b * 255).rounded())])
    }
    let shine = (CGColor(srgbRed: 1, green: 0, blue: 1, alpha: 1), [255, 0, 255])
    let light = Direction3(0.3, 0.5, 0.8)
    let columns = 16, rows = 8

    /// Quad `(c, r)`'s normal: swept from the light's side to the far side across the columns and round the light's
    /// way across the rows.
    func normal(_ c: Int, _ r: Int) -> SIMD3<Double> {
        let theta = (Double(c) + 0.5) / Double(columns) * .pi, phi = (Double(r) + 0.5) / Double(rows) * 2 * .pi
        let l = simd_normalize(light.vector)
        let u = simd_normalize(simd_cross(l, SIMD3(0, 0, 1) + SIMD3(1, 0, 0))), v = simd_cross(l, u)
        return cos(theta) * l + sin(theta) * (cos(phi) * u + sin(phi) * v)
    }

    func center(_ c: Int, _ r: Int) -> Point3 { Point3(-160 + 20 * Double(c) + 10, -80 + 20 * Double(r) + 10, 0) }

    /// The grid as one mesh, each quad's corners carrying its normal and, where given, how far it is sunk.
    func grid(sunk: ((Int, Int) -> Float)? = nil) -> SurfaceMesh {
        var positions: [SIMD3<Float>] = [], normals: [SIMD3<Float>] = [], indices: [UInt32] = [], sinks: [Float] = []
        for r in 0 ..< rows {
            for c in 0 ..< columns {
                let o = center(c, r), n = SIMD3<Float>(normal(c, r))
                let base = UInt32(positions.count)
                for (dx, dy) in [(-10.0, -10.0), (10, -10), (10, 10), (-10, 10)] {
                    positions.append(SIMD3(Float(o.x + dx), Float(o.y + dy), 0))
                    normals.append(n)
                    sinks.append(sunk?(c, r) ?? 0)
                }
                indices += [base, base + 1, base + 2, base, base + 2, base + 3]
            }
        }
        return SurfaceMesh(positions: positions, normals: normals, indices: indices, sunk: sunk == nil ? nil : sinks)
    }

    /// Paints `paint` over the grid and holds each quad's middle pixel to the CPU form's tone, leaving out a quad whose
    /// normal stands within a hair of an edge; returns how many quads were held and how many tones they showed.
    @discardableResult
    func hold(_ paint: SurfacePaint, mesh: SurfaceMesh, sunk: ((Int, Int) -> Double)? = nil, file: StaticString = #filePath, line: UInt = #line) throws -> (held: Int, tones: Set<Int>) {
        let tone = SurfaceTone(paint: paint, mesh: mesh)
        let item = FramePlan.Item(source: .shape(0), place: .identity, ops: [.surface(mesh, paint)], route: .direct)
        let picture = try painting.paint([item])
        let l = simd_normalize(light.vector)
        var held = 0, seen: Set<Int> = []
        for r in 0 ..< rows {
            for c in 0 ..< columns {
                let d = simd_dot(normal(c, r), l), s = sunk?(c, r) ?? 0
                guard let place = tone.place(dot: d, sunk: s) else {
                    guard tone.place(dot: d - 0.003, sunk: s) == nil else { continue }
                    let (x, y) = painting.projected(center(c, r))
                    XCTAssertEqual(Array(picture.at(x, y).prefix(3)), shine.1, "quad \(c),\(r) at \(d) is the shine", file: file, line: line)
                    held += 1
                    continue
                }
                guard let near = tone.place(dot: d + 0.003, sunk: s), let far = tone.place(dot: d - 0.003, sunk: s) else { continue }
                let expected: [Double]
                if tone.smooth {
                    let i = Int(place.rounded(.down)), f = place - Double(i), j = min(i + 1, ramp.count - 1)
                    expected = (0 ..< 3).map { Double(ramp[i].1[$0]) * (1 - f) + Double(ramp[j].1[$0]) * f }
                } else {
                    guard near == place, far == place else { continue }
                    expected = ramp[Int(place)].1.map(Double.init)
                }
                let (x, y) = painting.projected(center(c, r))
                let got = picture.at(x, y)
                for k in 0 ..< 3 where abs(Double(got[k]) - expected[k]) > (tone.smooth ? 6 : 2) {
                    XCTFail("quad \(c),\(r) at dot \(d), sunk \(s): CPU place \(place) wants \(expected), painted \(got)", file: file, line: line)
                    break
                }
                held += 1
                seen.insert(Int(place.rounded()))
            }
        }
        return (held, seen)
    }

    func paint(tones: Int, threshold: Double, smooth: Bool = false, shine: Double = 0) -> SurfacePaint {
        SurfacePaint(color: ramp[0].0, shade: ramp[1].0, threshold: threshold, deeper: ramp[2 ..< tones].map(\.0), smooth: smooth,
                     shine: shine > 0 ? SurfacePaint.Shine(color: self.shine.0, width: shine) : nil, light: light)
    }

    /// Five tones stepped, with a cap of shine: every quad is the tone the CPU form gives it, and every tone shows.
    func testSteppedTonesAndShineAreTheShaders() throws {
        let r = try hold(paint(tones: 5, threshold: 0.2, shine: 0.3), mesh: grid())
        XCTAssertGreaterThan(r.held, 100)
        XCTAssertEqual(r.tones, [0, 1, 2, 3, 4])
    }

    /// Two tones and three, at thresholds either side of 0.
    func testFewerTonesAtOtherThresholdsAreTheShaders() throws {
        XCTAssertEqual(try hold(paint(tones: 2, threshold: -0.3), mesh: grid()).tones, [0, 1])
        XCTAssertEqual(try hold(paint(tones: 3, threshold: 0.5), mesh: grid()).tones, [0, 1, 2])
    }

    /// Twelve tones, the most, stepped and smooth: every quad is the tone the CPU form gives it, the last tone among
    /// them.
    func testTwelveTonesAreTheShaders() throws {
        let stepped = try hold(paint(tones: 12, threshold: 0.2), mesh: grid())
        XCTAssertGreaterThan(stepped.held, 60)
        XCTAssertTrue(stepped.tones.contains(11))
        XCTAssertGreaterThanOrEqual(stepped.tones.count, 8)
        XCTAssertGreaterThan(try hold(paint(tones: 12, threshold: 0, smooth: true), mesh: grid()).held, 100)
    }

    /// A surface of more than five tones that tones its hollows steps a sunk quad on into the tones past its own.
    func testHollowsPastFiveTonesAreTheShaders() throws {
        var p = paint(tones: 12, threshold: 0.1)
        p.hollow = 4
        let sunk: (Int, Int) -> Double = { _, r in Double(r % 4) * 1.6 }
        let mesh = grid { c, r in Float(sunk(c, r)) }
        XCTAssertEqual(SurfaceTone(paint: p, mesh: mesh), SurfaceTone(threshold: 0.1, tones: 8, hollow: 12))
        let r = try hold(p, mesh: mesh, sunk: sunk)
        XCTAssertTrue(r.tones.contains(11))
    }

    /// A surface that starts tones down its ramp, stepped, smooth and through its hollows: every quad is the tone
    /// the CPU form gives it, none lighter than the start and the last held where the light's step would pass it.
    func testAToneStartIsTheShaders() throws {
        for start in [1, 3] {
            var p = paint(tones: 6, threshold: 0.2)
            p.toneStart = start
            XCTAssertEqual(SurfaceTone(paint: p, mesh: grid()).start, start)
            let stepped = try hold(p, mesh: grid())
            XCTAssertGreaterThan(stepped.held, 60)
            XCTAssertEqual(stepped.tones, Set(start ... 5), "start \(start)")
        }
        var smooth = paint(tones: 5, threshold: 0, smooth: true)
        smooth.toneStart = 2
        XCTAssertGreaterThan(try hold(smooth, mesh: grid()).held, 100)
        var hollow = paint(tones: 12, threshold: 0.1)
        hollow.hollow = 4
        hollow.toneStart = 2
        let sunk: (Int, Int) -> Double = { _, r in Double(r % 4) * 1.6 }
        let mesh = grid { c, r in Float(sunk(c, r)) }
        let r = try hold(hollow, mesh: mesh, sunk: sunk)
        XCTAssertFalse(r.tones.contains(0))
        XCTAssertFalse(r.tones.contains(1))
        XCTAssertTrue(r.tones.contains(11))
        // A paint with no shade is one tone, whatever its start.
        var flat = SurfacePaint(color: ramp[0].0)
        flat.toneStart = 2
        XCTAssertEqual(SurfaceTone(paint: flat, mesh: grid()).start, 0)
    }

    /// A sample another surface shades steps `shaded` tones deeper, held to the last, its cap of shine shaded too; one
    /// the light reaches is where its facing puts it. Which samples are shaded only the light's picture says, so the
    /// CPU form is told, and `LightShadePictureTests` reads the step from the picture.
    func testAShadedSampleStepsDeeperHeldToTheLast() {
        let tone = SurfaceTone(threshold: 0, tones: 4, shineEdge: 0.9, shaded: 2)
        XCTAssertEqual(tone.tone(dot: 0.5), 0)
        XCTAssertEqual(tone.tone(dot: 0.5, inShade: true), 2)
        XCTAssertEqual(tone.tone(dot: -0.5, inShade: true), 3, "held to the last tone")
        XCTAssertNil(tone.place(dot: 0.95), "the cap of shine in the light")
        XCTAssertEqual(tone.tone(dot: 0.95, inShade: true), 2, "the cap of shine is shaded")
        XCTAssertEqual(SurfaceTone(threshold: 0, tones: 4).tone(dot: 0.5, inShade: true), 0, "a surface that takes no cast shade")
        var p = paint(tones: 4, threshold: 0)
        p.shaded = 1
        XCTAssertEqual(SurfaceTone(paint: p, mesh: grid()).shaded, 1)
        var flat = SurfacePaint(color: ramp[0].0)
        flat.shaded = 1
        XCTAssertEqual(SurfaceTone(paint: flat, mesh: grid()).shaded, 0)
    }

    /// Smooth: each quad is the blend of the two tones its place falls between, by the share past the first.
    func testSmoothTonesAreTheShaders() throws {
        let r = try hold(paint(tones: 4, threshold: 0, smooth: true), mesh: grid())
        XCTAssertGreaterThan(r.held, 100)
    }

    /// A surface that tones its hollows steps a quad sunk under it on past the tones the light reaches.
    func testHollowsAreTheShaders() throws {
        var p = paint(tones: 5, threshold: 0.1)
        p.hollow = 2
        let sunk: (Int, Int) -> Double = { _, r in Double(r % 4) * 0.8 }
        let mesh = grid { c, r in Float(sunk(c, r)) }
        XCTAssertEqual(SurfaceTone(paint: p, mesh: mesh), SurfaceTone(threshold: 0.1, tones: 3, hollow: 5))
        let r = try hold(p, mesh: mesh, sunk: sunk)
        XCTAssertEqual(r.tones, [0, 1, 2, 3, 4])
    }

    /// A paint with no shade is one tone, and a mesh that keeps no sinking tones no hollow.
    func testTheRowIsReadAsThePainterFillsIt() {
        XCTAssertFalse(SurfaceTone(paint: SurfacePaint(color: ramp[0].0), mesh: grid()).toned)
        var p = paint(tones: 4, threshold: 0)
        p.hollow = 1
        XCTAssertEqual(SurfaceTone(paint: p, mesh: grid()).hollow, 0)
        XCTAssertEqual(SurfaceTone(paint: p, mesh: grid()).tones, 4)
        XCTAssertEqual(SurfaceTone(paint: paint(tones: 2, threshold: 0, shine: 0.5), mesh: grid()).shineEdge, cos(0.25 * .pi), accuracy: 1e-12)
    }
}
