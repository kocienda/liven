import XCTest
import CoreGraphics
import simd
import LivenEngine
@testable import LivenKit

/// A carried region, a part of a lofted mesh's own surface a part of its member carries: what it refuses, and the
/// carried egg (`Fixtures/carried/`) read with its region onto its host.
final class CarriedRegionShapeTests: XCTestCase {
    /// A tube 100 tall and 40 across in the part `body`, the host, with a part `jaw` below it and `arm` beside it.
    let parts = """
        [group.body]
        joint = [0, 0, 0]

        [group.jaw]
        in = "body"
        joint = [0, -20, 20]

        [group.arm]
        in = "body"
        joint = [30, 0, 0]

        [[shape]]
        in = "body"
        id = "tube"
        kind = "mesh"
        axis = [[0, -50, 0], [0, 50, 0]]
        rings = [{ at = 0, size = [40, 40] }, { at = 1, size = [40, 40] }]
        color = "#cc2222"

        """

    /// A region on the tube's front carried by the jaw.
    let region = """

        [[shape]]
        in = "body"
        id = "chin"
        kind = "region"
        over = "tube"
        address = [0.4, 0]
        d = "M -10 -10 L 10 -10 L 10 10 L -10 10 Z"
        lip = 4
        carrier = "jaw"

        """

    func scene(member: String) throws -> Scene {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("region-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        try member.write(to: folder.appendingPathComponent("props/carrying.toml"), atomically: true, encoding: .utf8)
        let url = folder.appendingPathComponent("carrying.liven")
        try "size = [300, 400]\nfps = 2\nend = 1\n\n[style]\nname = \"neomod\"\n\n[camera]\n\n[[shape]]\ncast-member = \"carrying\"\nid = \"it\"\nat = [150, 300]\n"
            .write(to: url, atomically: true, encoding: .utf8)
        guard let s = try loadDrawing(scene: url) as? Scene else { throw LivenError("not a scene") }
        return s
    }

    func assertRefused(_ member: String, says words: String..., file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertThrowsError(try scene(member: member), file: file, line: line) { error in
            for w in words { XCTAssertTrue("\(error)".contains(w), "\(error) lacks \(w)", file: file, line: line) }
        }
    }

    /// The tube and the region with `more` lines after it.
    func with(_ more: String) -> String { parts + region + more }

    /// The tube and the region with `old` replaced by `new`, and `more` after it.
    func with(_ old: String, as new: String, _ more: String = "") -> String {
        parts + region.replacingOccurrences(of: old + "\n", with: new.isEmpty ? "" : new + "\n") + more
    }

    func testARegionLoads() throws {
        let s = try scene(member: with(""))
        let tube = try XCTUnwrap(s.actors.indices.first { s.actors[$0].shape is MeshShape })
        let rooted = try XCTUnwrap(s.rootedMeshes[tube])
        XCTAssertEqual(rooted.loft.spec.carried.count, 1)
        XCTAssertNotNil(rooted.mesh.carried, "the host's mesh keeps its shares")
    }

    func testWhatARegionRefuses() {
        let path = "carrying: shape[1]"
        // Its carrier.
        assertRefused(with("carrier = \"jaw\"", as: ""), says: path, "give it `carrier`")
        assertRefused(with("carrier = \"jaw\"", as: "carrier = \"neck\""), says: path, ".carrier`", "names `neck`, which is no part of its member", "`jaw`")
        assertRefused(with("carrier = \"jaw\"", as: "carrier = \"body\""), says: path, ".carrier`", "the mesh's own part")
        // The mesh in `arm`, beside `jaw` and not above it.
        assertRefused(with("").replacingOccurrences(of: "in = \"body\"\nid = \"tube\"", with: "in = \"arm\"\nid = \"tube\"")
                        .replacingOccurrences(of: "in = \"body\"\nid = \"chin\"", with: "in = \"arm\"\nid = \"chin\""),
                      says: ".carrier`", "names `jaw`, which does not hang below the mesh's own part `arm`")
        // Its edge and lip.
        assertRefused(with("lip = 4", as: ""), says: path, "give it `lip`")
        assertRefused(with("lip = 4", as: "lip = 0"), says: ".lip`", "more than 0")
        assertRefused(with("lip = 4", as: "lip = 4\nedge = \"wall\""), says: ".lip`", "a `wall` carries whole")
        assertRefused(with("lip = 4", as: "lip = 4\nedge = \"soft\""), says: ".edge`", "not `soft`")
        // Its host.
        assertRefused(with("over = \"tube\"", as: "over = \"nothing\""), says: ".over`", "no mesh's `id` in the region's own part")
        assertRefused(parts + """

            [[shape]]
            in = "body"
            id = "slab"
            kind = "mesh"
            d = "M -10 -10 L 10 -10 L 10 10 L -10 10 Z"
            thick = 4
            color = "#2244cc"

            """ + region.replacingOccurrences(of: "over = \"tube\"", with: "over = \"slab\""),
                      says: ".over`", "a mesh extruded from a path `d`", "a region is carried on only a mesh lofted from rings")
        assertRefused(with("""

            [[shape]]
            in = "body"
            id = "patch"
            kind = "mesh"
            over = "tube"
            address = [0.5, 0]
            d = "M -10 -10 L 10 -10 L 10 10 L -10 10 Z"
            rise = 4
            color = "#2244cc"

            [[shape]]
            in = "body"
            kind = "region"
            over = "patch"
            address = [0.5, 0]
            d = "M -5 -5 L 5 -5 L 5 5 L -5 5 Z"
            lip = 2
            carrier = "jaw"
            """), says: ".over`", "a shell", "a region is carried on only a mesh lofted from rings")
        // Its seam.
        assertRefused(with("carrier = \"jaw\"", as: "carrier = \"jaw\"\nseam = \"slit\""), says: ".seam`", "names `slit`, which is no relief's `id` over `tube`")
        assertRefused(with("carrier = \"jaw\"", as: "carrier = \"jaw\"\nseam = \"bump\"", """

            [[shape]]
            in = "body"
            id = "bump"
            kind = "relief"
            over = "tube"
            address = [0.5, 0]
            d = "M -5 -5 L 5 -5 L 5 5 L -5 5 Z"
            rise = 2
            """), says: ".seam`", "names `bump`, a relief that is not open")
        // It never moves, and nothing is laid over it.
        assertRefused(with("lip = 4", as: "lip = 4\nframe.at = \"= [0, 0]\""), says: ".frame`", "takes no `frame`")
        assertRefused(with("lip = 4", as: "lip = 4\ncolor = \"#ffffff\""), says: ".color`", "is not a key here")
        assertRefused(with("""

            [[shape]]
            in = "body"
            kind = "disc"
            over = "chin"
            address = [0.4, 0]
            at = [0, 0]
            size = [6, 6]
            color = "#ffffff"
            """), says: ".over`", "names `chin`, a region", "lay the mark over that mesh")
    }

    /// A bar out through the region on the tube's front, shaded into the tube or, with `into` empty, not.
    func bar(_ into: String) -> String {
        """

            [[shape]]
            in = "body"
            id = "bar"
            kind = "mesh"
            axis = [[0, -10, 8], [0, -10, 34]]
            rings = [{ at = 0, size = [8, 8] }, { at = 1, size = [8, 8] }]
            \(into)
            color = "#2244cc"

            """
    }

    /// A mesh is shaded into a host that carries regions, the join worked against the host as written, at rest:
    /// it loads, its normals near the crossing are blended toward the host's, and the host still carries.
    func testAMeshIsShadedIntoAHostThatCarriesRegions() throws {
        func made(_ into: String) throws -> (bar: Scene.Rooted, tube: Scene.Rooted) {
            let s = try scene(member: with(bar(into)))
            guard case .shape(let bar)? = s.named["it/bar"], case .shape(let tube)? = s.named["it/tube"] else { throw LivenError("no bar") }
            let plain = (s.actors[bar].shape as? MeshShape).flatMap { m in m.loft.map { Scene.Rooted(loft: $0, mesh: m.mesh) } }
            return (try XCTUnwrap(s.rootedMeshes[bar] ?? plain), try XCTUnwrap(s.rootedMeshes[tube]))
        }
        let shaded = try made("into = \"tube\"\nmeld = 4"), plain = try made("")
        XCTAssertEqual(shaded.bar.loft.spec.joins.map(\.share), [1])
        XCTAssertNil(shaded.bar.carried, "the joined mesh carries nothing of its own")
        XCTAssertNotNil(shaded.tube.carried, "the host still carries its region")
        XCTAssertEqual(shaded.tube.mesh.normals, plain.tube.mesh.normals, "a one-way join leaves the host as it was")
        // The same grid, with the normals within the reach of the crossing (z = 20 on the tube's front) turned.
        XCTAssertEqual(shaded.bar.mesh.positions, plain.bar.mesh.positions)
        var near = 0, turned = 0, far = 0
        for (k, p) in shaded.bar.mesh.positions.enumerated() {
            let differs = simd_distance(shaded.bar.mesh.normals[k], plain.bar.mesh.normals[k]) > 0.05
            if abs(p.z - 20) < 2, p.z > 20 { near += 1; if differs { turned += 1 } }
            if p.z > 28, differs { far += 1 }
        }
        XCTAssertGreaterThan(near, 0)
        XCTAssertGreaterThan(turned, near / 4, "normals just outside the crossing are blended toward the host's")
        XCTAssertEqual(far, 0, "past the reach the bar's normals are its own")
    }

    /// A mesh carries regions by at most `SurfaceBones.mostCarriers` parts, and one more is refused naming the host.
    func testSeventeenCarriersAreRefused() {
        let count = SurfaceBones.mostCarriers + 1
        var member = parts
        for k in 0 ..< count {
            member += "\n[group.p\(k)]\nin = \"body\"\njoint = [0, 0, 0]\n"
        }
        for k in 0 ..< count {
            member += region.replacingOccurrences(of: "id = \"chin\"", with: "id = \"r\(k)\"").replacingOccurrences(of: "carrier = \"jaw\"", with: "carrier = \"p\(k)\"")
        }
        assertRefused(member, says: ".carrier`", "carried by \(count) parts", "at most \(SurfaceBones.mostCarriers)")
    }

    // MARK: The carried egg

    let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/carried")

    func load(_ name: String) throws -> Scene {
        try XCTUnwrap(try loadDrawing(scene: folder.appendingPathComponent(name)) as? Scene)
    }

    func index(_ s: Scene, _ name: String) throws -> Int {
        try XCTUnwrap(s.actors.indices.first { s.named[name] == .shape($0) }, name)
    }

    /// The egg is lofted once with its slit and its chin, the chin carried by the jaw with the slit its seam.
    func testTheEggLoadsWithItsRegion() throws {
        let s = try load("egg.liven")
        let egg = try index(s, "shut/egg")
        let rooted = try XCTUnwrap(s.rootedMeshes[egg])
        let spec = rooted.loft.spec
        XCTAssertEqual(spec.carried.count, 1)
        XCTAssertEqual(spec.carried.first?.carrier, 0)
        XCTAssertEqual(spec.carried.first?.seam, 0, "the chin's seam is the slit, the egg's one relief")
        XCTAssertTrue(spec.reliefs.first?.open ?? false)
        let carried = try XCTUnwrap(rooted.carried)
        let rig = try XCTUnwrap(s.useRigs[s.formPlaces[egg]!.use])
        XCTAssertEqual(carried.parts, [try XCTUnwrap(rig.names.firstIndex(of: "jaw"))])
        XCTAssertEqual(carried.part, try XCTUnwrap(rig.names.firstIndex(of: "head")))
        XCTAssertNotNil(rooted.mesh.carried, "the egg's mesh keeps its shares")
    }

    /// Shut, the jaw at rest carries nothing anywhere: the egg paints byte for byte as the same egg with no region
    /// (`bare.liven`, its chin left out by `hide`).
    func testAtRestTheRegionPaintsAsNone() throws {
        let shut = try load("shut.liven"), bare = try load("bare.liven")
        let egg = try index(shut, "shut/egg")
        XCTAssertEqual(shut.rootedMeshes[egg]?.loft.spec.carried.count, 1, "the shut egg carries its chin")
        XCTAssertNil(bare.rootedMeshes[try index(bare, "shut/egg")]?.carried, "the bare egg carries nothing")
        let a = try LookBitmap(try shut.image(at: 0, scale: 1, ground: true)), b = try LookBitmap(try bare.image(at: 0, scale: 1, ground: true))
        XCTAssertEqual(a.bytes, b.bytes)
    }
}
