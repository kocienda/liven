import XCTest
import Foundation
import simd
import LivenEngine
@testable import LivenKit

/// A lit mesh's `occlusion` and `occlusion_reach`: read with their refusals and set aside under the tones, cast once
/// against the meshes of its use at rest onto the surface it is drawn with, and a warm load equal to a cold one.
final class OcclusionKeysTests: XCTestCase {
    /// The style a finish's material is found in: one that writes none, so every material is the one lent to all.
    let lent = try! Style.load(name: "tug", dir: nil, overrides: [:])

    func env() throws -> Env {
        Env(width: 1080, height: 1920, fps: 30, style: try Style.load(name: "tug", dir: nil, overrides: [:]), bindings: Bindings(),
            folder: FileManager.default.temporaryDirectory, lenient: false)
    }

    func read(_ more: [String: Any]) throws -> MeshShape {
        var v: [String: Any] = [
            "kind": "mesh", "id": "tube", "in": "body", "color": "#cc8866", "shade": "#884433",
            "axis": [[0, 0, 0], [0, 100, 0]] as [Any],
            "rings": [["at": 0, "size": [40, 40]], ["at": 1, "size": [40, 40]]] as [Any],
        ]
        for (k, x) in more { v[k] = x }
        let t = Table(v, path: "props/lit.toml.shape[0]")
        let mesh = try MeshShape(t, try env())
        try Scene.checkMesh(t)
        return mesh
    }

    func refusal(_ more: [String: Any]) -> String {
        do {
            _ = try read(more)
            return ""
        } catch {
            return "\(error)"
        }
    }

    // MARK: Keys

    func testItIsOffUnlessWritten() throws {
        let finish = try XCTUnwrap(try read(["finish": "lit"]).finish)
        XCTAssertEqual(finish.occlusion, 0)
        XCTAssertEqual(finish.reach, Occlusion.reach)
        let light = SceneLight(sky: "#336699", from: SceneLight.defaultFrom, amount: 0.6, shine: 0.5, isScene: true)
        XCTAssertEqual(finish.lit(material: nil, style: lent, light: light).occlusion, 0)
    }

    func testTheKeysAreRead() throws {
        let finish = try XCTUnwrap(try read(["finish": "lit", "occlusion": 0.7, "occlusion_reach": 30]).finish)
        XCTAssertEqual(finish.occlusion, 0.7)
        XCTAssertEqual(finish.reach, 30)
        let light = SceneLight(sky: "#336699", from: SceneLight.defaultFrom, amount: 0.6, shine: 0.5, isScene: true)
        XCTAssertEqual(finish.lit(material: nil, style: lent, light: light).occlusion, 0.7)
    }

    func testNumbersOutsideTheirRangeAreRefused() {
        XCTAssertTrue(refusal(["finish": "lit", "occlusion": 1.5]).contains("from 0 to 1"))
        XCTAssertTrue(refusal(["finish": "lit", "occlusion": -0.1]).contains("from 0 to 1"))
        XCTAssertTrue(refusal(["finish": "lit", "occlusion": 1, "occlusion_reach": 0]).contains("more than 0"))
        XCTAssertTrue(refusal(["finish": "lit", "occlusion": 1, "occlusion_reach": -4]).contains("more than 0"))
    }

    func testTheKeysAreSetAsideInTheTones() throws {
        XCTAssertNil(try read(["occlusion": 2, "occlusion_reach": -1]).finish)
        XCTAssertNil(try read(["finish": "toned", "occlusion": 1]).finish)
    }

    // MARK: Cast

    /// A ball of `radius` lofted from rings about `center` in part `part`, with `keys` written on it.
    func ball(_ id: String, part: String, radius: Double, _ keys: String = "") -> String {
        let rings = (0...16).map { k -> String in
            let at = Double(k) / 16
            let size = (2 * radius * sin(Double.pi * at) * 1000).rounded() / 1000
            return "  { at = \(at), size = [\(size), \(size)] },"
        }.joined(separator: "\n")
        return """
        [[shape]]
        in = "\(part)"
        id = "\(id)"
        kind = "mesh"
        axis = [[0, \(-radius), 0], [0, \(radius), 0]]
        rings = [
        \(rings)
        ]
        color = "#c06040"
        \(keys)
        """
    }

    /// A lit ball and, `gap` px to its right, a second ball in another part, the first's finish keys `keys`.
    func member(gap: Double, _ keys: String) -> String {
        """
        [group.body]
        joint = [0, 0, 0]

        [group.side]
        joint = [\(120 + gap), 0, 0]
        in = "body"

        \(ball("ball", part: "body", radius: 60, keys))

        \(ball("wall", part: "side", radius: 60))
        """
    }

    func movie(x: Double = 400) -> String {
        """
        size = [800, 600]
        fps = 2
        end = 1

        [style]
        name = "neomod"

        [light]
        sky = "#202020"
        from = [-1, 0, 1]

        [camera]

        [[shape]]
        cast-member = "pair"
        id = "p"
        at = [\(x), 300]
        """
    }

    /// The scene of the pair with `member` as its file, `movie` as its movie, loaded with `memory`.
    func load(member: String, movie: String, memory: LoadMemory? = nil, in folder: URL) throws -> Scene {
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        try member.write(to: folder.appendingPathComponent("props/pair.toml"), atomically: true, encoding: .utf8)
        let url = folder.appendingPathComponent("pair.liven")
        return try XCTUnwrap(try loadDrawing(text: movie, at: url, memory: memory) as? Scene)
    }

    func folder() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("occlusion-keys-\(UUID().uuidString)")
    }

    /// The surface the lit ball is drawn with at 0, and its points in its own space.
    func drawn(_ s: Scene) throws -> SurfaceMesh {
        let n = try XCTUnwrap(s.actors.indices.first { (s.actors[$0].shape as? MeshShape)?.finish != nil }, "the lit ball")
        let (pose, _) = try XCTUnwrap(s.framePose(s.actors[n], 0))
        return try XCTUnwrap(s.formDrawn(n, pose, at: 0, lens: s.formLens(at: 0))?.surface?.mesh)
    }

    func testTheDrawnSurfaceIsClosedWhereTheOtherBallStands() throws {
        let place = folder()
        defer { try? FileManager.default.removeItem(at: place) }
        let s = try load(member: member(gap: 4, "finish = \"lit\"\nocclusion = 1"), movie: movie(), in: place)
        let surface = try drawn(s)
        let open = try XCTUnwrap(surface.openShare, "a lit mesh with occlusion carries its shares")
        XCTAssertEqual(open.count, surface.positions.count)
        // Facing the other ball, across a gap of 4 px, most of its rays meet it; on the far side, none do.
        var near: [Float] = [], far: [Float] = []
        for (k, p) in surface.positions.enumerated() {
            let normal = surface.normals[k]
            if p.x > 50, normal.x > 0.9 { near.append(open[k]) }
            if p.x < -50, normal.x < -0.9 { far.append(open[k]) }
        }
        XCTAssertFalse(near.isEmpty)
        XCTAssertFalse(far.isEmpty)
        let nearest = try XCTUnwrap(surface.positions.indices.max { surface.positions[$0].x < surface.positions[$1].x })
        XCTAssertLessThan(open[nearest], 0.5, "the point nearest the other ball is mostly closed")
        XCTAssertLessThan(near.reduce(0, +) / Float(near.count), 0.75, "and the side facing it closed more than not")
        XCTAssertEqual(far.min()!, 1, "the side turned from it is wholly open")
    }

    func testNoOcclusionAndTheTonesCastNothing() throws {
        let place = folder()
        defer { try? FileManager.default.removeItem(at: place) }
        XCTAssertNil(try drawn(try load(member: member(gap: 4, "finish = \"lit\""), movie: movie(), in: place)).openShare)
        XCTAssertNil(try drawn(try load(member: member(gap: 4, "finish = \"lit\"\nocclusion = 0"), movie: movie(), in: place)).openShare)
    }

    /// A load kept warm across an edit that moves the use on the frame, and so moves nothing it is cast against, gives
    /// what a cold load gives; and a load in which the other ball stands farther off casts again and opens more.
    func testAWarmLoadEqualsACold() throws {
        let place = folder()
        defer { try? FileManager.default.removeItem(at: place) }
        let keys = "finish = \"lit\"\nocclusion = 1"
        let memory = LoadMemory()
        let first = try drawn(try load(member: member(gap: 4, keys), movie: movie(), memory: memory, in: place))
        let warm = try drawn(try load(member: member(gap: 4, keys), movie: movie(x: 380), memory: memory, in: place))
        let cold = try drawn(try load(member: member(gap: 4, keys), movie: movie(x: 380), in: place))
        XCTAssertEqual(warm.openShare, cold.openShare)
        XCTAssertEqual(warm.openShare, first.openShare, "moving the use moves nothing it is cast against")
        let apart = try drawn(try load(member: member(gap: 12, keys), movie: movie(), in: place))
        let sum = { (s: SurfaceMesh) in s.openShare!.reduce(0, +) }
        XCTAssertGreaterThan(sum(apart), sum(first), "the other ball farther off closes less")
    }
}
