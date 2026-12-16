import XCTest
import LivenEngine
import simd
@testable import LivenKit

/// A mesh of rings in space set down whole on other meshes by `cast`: the key's refusals, the meshes it may name,
/// where the cast sheet stands, its span, its offsets, and a cast sheet landed and given a rim.
final class CastKeysTests: XCTestCase {
    static let around = 32, stations = 9
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// A ball of `radius` about `center` in part `part`, lofted along y from rings at the cosine shares of a circle.
    func ball(id: String = "ball", part: String = "body", center: SIMD3<Double> = .zero, radius: Double = 40, more: String = "") -> String {
        let rings = (0 ... 32).map { k -> String in
            let angle = Double.pi * Double(k) / 32
            let at = k == 32 ? 1 : (1 - cos(angle)) / 2, size = k == 0 || k == 32 ? 0 : 2 * radius * sin(angle)
            return "  { at = \(at), size = [\(size), \(size)] },"
        }.joined(separator: "\n")
        return """

        [[shape]]
        in = "\(part)"
        id = "\(id)"
        kind = "mesh"
        axis = [[\(center.x), \(center.y - radius), \(center.z)], [\(center.x), \(center.y + radius), \(center.z)]]
        rings = [
        \(rings)
        ]
        color = "#cc8866"
        shade = "#884433"
        \(more)
        """
    }

    /// The sheet as written: a straight tube 60 out round the y axis, from `y = -half` to `y = half`, so the way
    /// it faces at every point is straight out from the axis.
    func written(half: Double = 30) -> [SIMD3<Double>] {
        (0 ..< Self.stations).flatMap { r in
            (0 ..< Self.around).map { c in
                let round = Double(c) / Double(Self.around), along = Double(r) / Double(Self.stations - 1)
                return SIMD3(60 * sin(2 * .pi * round), -half + 2 * half * along, 60 * cos(2 * .pi * round))
            }
        }
    }

    /// A member in depth with a ball in `body` and the sheet, a tube round it, with its `cast` and what goes with it.
    func member(cast: String, half: Double = 30, more: String = "", fns: String = "", params: String = "", surface: Bool = true) -> String {
        """
        bingo = \"\"\"
        fn sheet(round, along) = [60 * sin(360 * round), \(2 * half) * along - \(half), 60 * cos(360 * round)]
        \(fns)
        \"\"\"
        \(params)

        [group.body]
        joint = [0, 0, 0]
        \(ball())

        [[shape]]
        in = "body"
        id = "sheet"
        kind = "mesh"
        \(surface ? "surface = \"sheet\"\naround = \(Self.around)\nstations = \(Self.stations)" : "axis = [[0, -30, 0], [0, 30, 0]]\nrings = [{ at = 0, size = [120, 120] }, { at = 1, size = [120, 120] }]")
        color = "#6688cc"
        shade = "#334488"
        \(cast)
        \(more)
        """
    }

    let on5 = "cast = [{ mesh = \"ball\", depth = 5 }]\nbehind = 70"
    func movie(with: String = "") -> String {
        "size = [300, 400]\nfps = 2\nend = 1\n\n[style]\nname = \"neomod\"\n\n[camera]\n\n[[shape]]\ncast-member = \"sheeted\"\nid = \"it\"\nat = [150, 200]\n\(with)\n"
    }

    func scene(_ member: String) throws -> Scene {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("cast-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try member.write(to: folder.appendingPathComponent("props/sheeted.toml"), atomically: true, encoding: .utf8)
        try movie().write(to: folder.appendingPathComponent("sheeted.liven"), atomically: true, encoding: .utf8)
        guard let s = try loadDrawing(scene: folder.appendingPathComponent("sheeted.liven")) as? Scene else { throw LivenError("not a scene") }
        return s
    }

    func index(_ s: Scene, _ name: String) throws -> Int {
        try XCTUnwrap(s.actors.indices.first { s.named[name] == .shape($0) }, name)
    }

    /// The sheet's grid as the scene lofted it.
    func grid(_ s: Scene, _ name: String = "it/sheet") throws -> [SIMD3<Double>] {
        try XCTUnwrap(s.rootedMeshes[try index(s, name)]?.loft.spec.free, name).points.points
    }

    /// The sheet's grid as its member's read worked it out, with no `cast`: what a point left as written is, bit for bit.
    func uncast(half: Double = 30) throws -> [SIMD3<Double>] {
        let s = try scene(member(cast: "", half: half))
        return try XCTUnwrap((s.actors[try index(s, "it/sheet")].shape as? MeshShape)?.loft?.spec.free).points.points
    }

    func row(_ points: [SIMD3<Double>], _ r: Int) -> ArraySlice<SIMD3<Double>> { points[r * Self.around ..< (r + 1) * Self.around] }

    func assertRefused(_ member: String, says words: [String], file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertThrowsError(try scene(member), file: file, line: line) { error in
            for w in words { XCTAssertTrue("\(error)".contains(w), "says \(w): \(error)", file: file, line: line) }
        }
    }

    // MARK: The key's refusals

    func testWhatCastDoesNotTakeIsRefusedAtItsPlace() {
        func refused(_ cast: String, _ words: String..., file: StaticString = #filePath, line: UInt = #line) {
            assertRefused(member(cast: cast), says: words, file: file, line: line)
        }
        refused("cast = 3\nbehind = 70", "shape[1].cast`", "one or more `{ mesh = \"<id>\", depth = <px> }`")
        refused("cast = []\nbehind = 70", "shape[1].cast`", "one or more")
        refused("cast = [3]\nbehind = 70", "shape[1].cast[0]`", "a mesh this mesh is set down on")
        refused("cast = [{ mesh = \"ball\", depth = 5, reach = 1 }]\nbehind = 70", "cast[0]", "reach")
        refused("cast = [{ mesh = \"ball\" }]\nbehind = 70", "cast[0].depth`")
        refused("cast = [{ depth = 5 }]\nbehind = 70", "cast[0].mesh`")
        refused("cast = [{ mesh = \"ball\", depth = -1 }]\nbehind = 70", "cast[0].depth`", "0 or more")
        refused("cast = [{ mesh = \"ball\", depth = 5 }]", "shape[1].behind`")
        refused("cast = [{ mesh = \"ball\", depth = 5 }]\nbehind = -1", "shape[1].behind`", "how far in a point may move, 0 or more")
        refused(on5 + "\nbridge = -2", "shape[1].bridge`", "to span its hollows, 0 or more")
        refused(on5 + "\ncast_rows = [2]", "shape[1].cast_rows`", "`[first, last]`", "from 0 to 8")
        refused(on5 + "\ncast_rows = [2, 9]", "shape[1].cast_rows`", "from 0 to 8")
        refused(on5 + "\ncast_rows = [5, 2]", "shape[1].cast_rows`", "`[first, last]`")
        refused(on5 + "\ncast_rows = [1.5, 4]", "shape[1].cast_rows`", "whole numbers")
        refused(on5 + "\ncast_round = [32, 4]", "shape[1].cast_round`", "`first` from 0 to 31")
        refused(on5 + "\ncast_round = [0, 33]", "shape[1].cast_round`", "`count` from 1 to 32")
        refused(on5 + "\ncast_round = [0, 0]", "shape[1].cast_round`", "`count` from 1 to 32")
        refused(on5 + "\ncast_reach = [9, 0]", "shape[1].cast_reach`", "each from 0 to 8")
        refused(on5 + "\ncast_rows = [2, 5]\ncast_reach = [0, 4]", "shape[1].cast_reach`", "each from 0 to 3")
        refused(on5 + "\ncast_reach = [-1, 0]", "shape[1].cast_reach`", "each from 0 to 8")
        refused(on5 + "\ncast_round_reach = [2, 2]", "shape[1].cast_round_reach`", "every point round is cast")
        refused(on5 + "\ncast_round = [4, 8]\ncast_round_reach = [2, 8]", "shape[1].cast_round_reach`", "each from 0 to 7")
    }

    func testCastAndItsKeysGoWithASurfaceAndWithEachOther() {
        assertRefused(member(cast: on5, surface: false), says: ["shape[1].cast`", "this mesh writes no `surface`"])
        for key in ["behind = 70", "cast_rows = [0, 4]", "cast_round = [0, 4]", "cast_reach = [1, 1]", "cast_round_reach = [1, 1]", "cast_offset = \"puff\""] {
            let name = String(key.split(separator: " ")[0])
            assertRefused(member(cast: key), says: ["shape[1].\(name)`", "goes with `cast`", "it writes none"])
            assertRefused(member(cast: key, surface: false), says: ["shape[1].\(name)`", "goes with `cast`", "writes no `surface`"])
        }
        assertRefused(member(cast: "bridge = 4"), says: ["shape[1].bridge`", "or with `cast`", "writes neither"])
    }

    func testAnOffsetThatNamesNoFunctionOrGivesNoNumberIsRefused() {
        func refused(_ fns: String, offset: String = "\"puff\"", _ words: String..., line: UInt = #line) {
            assertRefused(member(cast: on5 + "\ncast_offset = \(offset)", fns: fns), says: ["shape[1].cast_offset`"] + words, line: line)
        }
        refused("fn other(round, along) = 2", "is `puff`, which is no `fn` of its member's `bingo` block")
        refused("fn puff(a) = 2", "written `fn puff(a)`", "`fn <name>(round, along)`")
        refused("fn puff(round, along) = [round, along, 0]", "it gives a distance in px there, a number")
        refused("fn puff(round, along) = 2", offset: "\"not a name\"", "is `not a name`", "the name of a `fn`")
        refused("fn puff(round, along) = 2", offset: "3", "the name of a `fn` of its member's `bingo` block")
    }

    // MARK: The meshes it may name

    func testWhatASheetMayNotBeCastOntoIsRefusedByName() {
        func on(_ name: String) -> String { "cast = [{ mesh = \"ball\", depth = 5 }, { mesh = \"\(name)\", depth = 5 }]\nbehind = 70" }
        assertRefused(member(cast: on("nope")), says: ["cast[1].mesh`", "`nope`", "no mesh's `id`"])
        assertRefused(member(cast: on("sheet")), says: ["cast[1].mesh`", "`sheet`", "the mesh itself", "cast onto other meshes"])
        let ridge = "\n[[shape]]\nin = \"body\"\nid = \"ridge\"\nkind = \"relief\"\nover = \"ball\"\naddress = [0.5, 0]\nd = \"M -10 0 L 10 0\"\nwidth = 6\nrise = 2\n"
        assertRefused(member(cast: on("ridge"), more: ridge), says: ["cast[1].mesh`", "`ridge`", "a relief", "name its host", "cast onto with it"])
        assertRefused(member(cast: on("gone"), more: ball(id: "gone", more: "hide = \"= 1\"")), says: ["cast[1].mesh`", "`gone`", "left out", "cast only onto meshes the movie holds"])
        let skin = "\n[[shape]]\nin = \"body\"\nid = \"skin\"\nkind = \"mesh\"\naxis = [[0, -46, 0], [0, 46, 0]]\nwrap = [{ mesh = \"ball\", depth = 6 }]\ncolor = \"#cc8866\"\n"
        assertRefused(member(cast: on("skin"), more: skin), says: ["cast[1].mesh`", "`skin`", "a mesh that wraps others", "a mesh is cast onto meshes that are made before the wraps"])
        // A mesh of rings in space that is itself cast is made beside the wraps, so nothing is cast onto it.
        let other = "\n[[shape]]\nin = \"body\"\nid = \"other\"\nkind = \"mesh\"\nsurface = \"sheet\"\ncast = [{ mesh = \"ball\", depth = 5 }]\nbehind = 70\ncolor = \"#cc8866\"\n"
        assertRefused(member(cast: on("other"), more: other), says: ["cast[1].mesh`", "`other`", "a mesh of rings in space that lands a ring or is cast is made after the meshes it is landed on or cast onto"])
    }

    func testAMeshIsNotShadedIntoACastOne() {
        let stub = ball(id: "stub", center: SIMD3(0, 0, 45), radius: 6, more: "into = \"sheet\"\nmeld = 4")
        assertRefused(member(cast: on5, more: stub), says: ["into`", "`sheet`", "a mesh is not shaded into a mesh that is cast yet"])
    }

    // MARK: Where the cast sheet stands

    func testACastSheetStandsItsDepthOffItsMeshAtEveryPoint() throws {
        let s = try scene(member(cast: on5))
        let mesh = try XCTUnwrap(s.actors[try index(s, "it/sheet")].shape as? MeshShape)
        XCTAssertNil(mesh.loft, "made by the scene")
        XCTAssertEqual(mesh.free?.cast, MeshShape.FreeSurface.Cast(sources: [.init(mesh: "ball", depth: 5)], measures: SheetCast.Measures(behind: 70)))
        XCTAssertEqual(s.castSources[try index(s, "it/sheet")], [try index(s, "it/ball")])
        XCTAssertTrue(s.landSources.isEmpty)
        let was = written(), now = try grid(s)
        XCTAssertEqual(now.count, was.count)
        for (p, q) in zip(now, was) {
            XCTAssertEqual(simd_length(p), 45, accuracy: 0.05)
            // Each moved straight in toward the axis, the way its written sheet faces.
            XCTAssertEqual(p.y, q.y, accuracy: 1e-9)
            XCTAssertLessThan(simd_length(simd_cross(SIMD3(p.x, 0, p.z), SIMD3(q.x, 0, q.z))), 1e-6)
        }
        XCTAssertFalse(try XCTUnwrap(s.rootedMeshes[try index(s, "it/sheet")]).mesh.indices.isEmpty)
        XCTAssertNoThrow(try s.image(at: 0, panels: []))
    }

    func testAPointWhoseWayMeetsNothingIsAsWritten() throws {
        // The tube runs from y -60 to 60, past the ball grown to 45: its end rings' rays pass over it.
        let was = try uncast(half: 60), now = try grid(try scene(member(cast: on5, half: 60)))
        for r in 0 ..< Self.stations {
            let y = was[r * Self.around].y
            for (p, q) in zip(row(now, r), row(was, r)) {
                if abs(y) > 45 { XCTAssertEqual(p, q, "row \(r)") } else { XCTAssertEqual(simd_length(p), 45, accuracy: 0.05, "row \(r)") }
            }
        }
    }

    func testARayThatStartsPastItsMeshMovesNothing() throws {
        // From 10 px behind a sheet 15 px off the cover, no ray reaches it.
        let was = try uncast(), now = try grid(try scene(member(cast: "cast = [{ mesh = \"ball\", depth = 5 }]\nbehind = 10")))
        // The middle ring stands 15 off the cover and its ray starts 5 short of it; the end rings stand farther.
        XCTAssertEqual(now, was)
    }

    // MARK: Its span

    func testOutsideItsSpanTheSheetIsAsWrittenAndInsideItTakesItsShare() throws {
        let whole = try grid(try scene(member(cast: on5)))
        let spanned = on5 + "\ncast_rows = [2, 7]\ncast_round = [28, 12]\ncast_reach = [2, 0]\ncast_round_reach = [3, 3]"
        let s = try scene(member(cast: spanned))
        let span = SheetCast.Span(rows: 2 ... 7, column: 28, columns: 12, rowReach: SIMD2(2, 0), columnReach: SIMD2(3, 3))
        XCTAssertEqual((s.actors[try index(s, "it/sheet")].shape as? MeshShape)?.free?.cast?.measures.span, span)
        let was = try uncast(), now = try grid(s)
        var outside = 0, eased = 0, full = 0
        for r in 0 ..< Self.stations {
            for c in 0 ..< Self.around {
                let i = r * Self.around + c, w = span.weight(row: r, column: c, around: Self.around)
                if w == 0 {
                    XCTAssertEqual(now[i], was[i], "ring \(r), point \(c)")
                    outside += 1
                } else {
                    XCTAssertLessThan(simd_length(now[i] - was[i] - w * (whole[i] - was[i])), 1e-9, "ring \(r), point \(c)")
                    if w == 1 { full += 1 } else { eased += 1 }
                }
            }
        }
        // Rings 0, 1 and 8 and twenty points round are outside; the span wraps past the last point to the first.
        XCTAssertGreaterThan(outside, 3 * Self.around)
        XCTAssertGreaterThan(eased, 0)
        XCTAssertGreaterThan(full, 0)
        XCTAssertEqual(span.weight(row: 7, column: 2, around: Self.around), 1, "the last ring is cast whole with a reach of 0")
        XCTAssertEqual(span.weight(row: 2, column: 2, around: Self.around), 0, "the first ring stands as written with a reach")
    }

    // MARK: Its bridge and its offsets

    func testABridgedSheetStandsNoNearerThanItsDepth() throws {
        let s = try scene(member(cast: on5 + "\nbridge = 20"))
        XCTAssertEqual((s.actors[try index(s, "it/sheet")].shape as? MeshShape)?.free?.cast?.measures.bridge, 20)
        for p in try grid(s) { XCTAssertGreaterThan(simd_length(p), 45 - 0.05) }
    }

    func testAnOffsetIsAddedAfterTheCastAndNeverUnderTheDepth() throws {
        let out = try grid(try scene(member(cast: on5 + "\ncast_offset = \"puff\"", fns: "fn puff(round, along) = 3")))
        for p in out { XCTAssertEqual(simd_length(p), 48, accuracy: 0.1) }
        let inward = try grid(try scene(member(cast: on5 + "\ncast_offset = \"puff\"", fns: "fn puff(round, along) = -3")))
        for p in inward { XCTAssertEqual(simd_length(p), 45, accuracy: 0.05) }
        // By place: nothing at the first ring, 4 px at the last.
        let sloped = try grid(try scene(member(cast: on5 + "\ncast_offset = \"puff\"", fns: "fn puff(round, along) = 4 * along")))
        for p in row(sloped, 0) { XCTAssertEqual(simd_length(p), 45, accuracy: 0.05) }
        for p in row(sloped, Self.stations - 1) { XCTAssertEqual(simd_length(p), 49, accuracy: 0.15) }
    }

    // MARK: Cast, then landed; and its rim

    func testACastSheetIsLandedAfterItIsCast() throws {
        let land = "\nland = [{ ring = \"last\", on = [{ mesh = \"ball\", depth = 12 }], reach = 0.25 }]"
        let s = try scene(member(cast: on5 + land))
        XCTAssertNotNil(s.castSources[try index(s, "it/sheet")])
        XCTAssertNotNil(s.landSources[try index(s, "it/sheet")])
        let now = try grid(s), end = Self.stations - 1
        // The landed ring stands where `land` puts it, 12 off the ball; the rings past its reach where the cast did.
        for p in row(now, end) { XCTAssertEqual(simd_length(p), 52, accuracy: 0.05) }
        for r in 0 ... end where Double(end - r) / Double(end) >= 0.25 {
            for p in row(now, r) { XCTAssertEqual(simd_length(p), 45, accuracy: 0.05, "row \(r)") }
        }
    }

    func testARimHangsAWallFromACastSheetsFreeRings() throws {
        let bare = try scene(member(cast: on5)), rimmed = try scene(member(cast: on5 + "\nrim = 4"))
        let plain = try XCTUnwrap(bare.rootedMeshes[try index(bare, "it/sheet")]), walled = try XCTUnwrap(rimmed.rootedMeshes[try index(rimmed, "it/sheet")])
        XCTAssertEqual(walled.loft.spec.free?.rim, 4)
        XCTAssertEqual(try grid(rimmed), try grid(bare), "the rim moves no point of the sheet")
        // Two walls, each a top and a foot of a ring's points and one more to close it.
        XCTAssertEqual(walled.mesh.positions.count - plain.mesh.positions.count, 4 * (Self.around + 1))
        // The sheet lies 45 from the ball's center; a wall's foot stands 4 px under its end ring, where the sheet
        // as cast faces, and nothing of the bare sheet does.
        func deep(_ mesh: SurfaceMesh) -> Int { mesh.positions.filter { abs(Double(simd_length($0)) - 41) < 0.3 }.count }
        XCTAssertEqual(deep(plain.mesh), 0)
        XCTAssertEqual(deep(walled.mesh), 2 * (Self.around + 1))
    }

    // MARK: The load

    func testAWarmLoadAtOtherMeasuresEqualsAColdOne() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("cast-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let cast = "cast = [{ mesh = \"ball\", depth = \"$depth\" }]\nbehind = 70\nbridge = \"$bridge\"\ncast_offset = \"puff\""
        try member(cast: cast, fns: "fn puff(round, along) = $puff * along", params: "\n[params]\ndepth = 5\nbridge = 0\npuff = 0\n")
            .write(to: folder.appendingPathComponent("props/sheeted.toml"), atomically: true, encoding: .utf8)
        let url = folder.appendingPathComponent("sheeted.liven")
        try movie().write(to: url, atomically: true, encoding: .utf8)
        func points(_ s: Scene) throws -> [SIMD3<Double>] { try grid(s) }
        let memory = LoadMemory()
        let first = try XCTUnwrap(try loadDrawing(text: movie(), at: url, memory: memory) as? Scene)
        for p in try points(first) { XCTAssertEqual(simd_length(p), 45, accuracy: 0.05) }
        for with in ["with = { depth = 9 }", "with = { depth = 9, bridge = 12 }", "with = { depth = 2, puff = 6 }", ""] {
            let warm = try XCTUnwrap(try loadDrawing(text: movie(with: with), at: url, memory: memory) as? Scene)
            let cold = try XCTUnwrap(try loadDrawing(text: movie(with: with), at: url) as? Scene)
            XCTAssertEqual(try points(warm), try points(cold), with)
            let a = try XCTUnwrap(warm.rootedMeshes[try index(warm, "it/sheet")]).mesh, b = try XCTUnwrap(cold.rootedMeshes[try index(cold, "it/sheet")]).mesh
            XCTAssertEqual(a.positions, b.positions, with)
            XCTAssertEqual(a.indices, b.indices, with)
        }
        let nine = try XCTUnwrap(try loadDrawing(text: movie(with: "with = { depth = 9 }"), at: url, memory: memory) as? Scene)
        for p in try points(nine) { XCTAssertEqual(simd_length(p), 49, accuracy: 0.05) }
    }

    func testAMovieWithNoCastIsMadeAsItWas() throws {
        for name in ["box-set.liven", "follow-in-depth.liven", "bounce-in-depth.liven"] {
            let s = try XCTUnwrap(try loadDrawing(scene: package.appendingPathComponent("Examples/\(name)")) as? Scene, name)
            XCTAssertTrue(s.castSources.isEmpty, name)
        }
        // A mesh of rings in space that writes no `cast` is made where it is read, with the first pass.
        let s = try scene(member(cast: ""))
        XCTAssertTrue(s.castSources.isEmpty)
        XCTAssertNotNil((s.actors[try index(s, "it/sheet")].shape as? MeshShape)?.loft)
        XCTAssertEqual(try XCTUnwrap((s.actors[try index(s, "it/sheet")].shape as? MeshShape)?.loft?.spec.free).points.points.count, written().count)
    }
}
