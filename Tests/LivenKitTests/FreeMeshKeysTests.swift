import XCTest
import LivenEngine
import simd
@testable import LivenKit

/// A mesh written as a surface of rings in space: its function sampled when its member is read, the keys it
/// reads and refuses, and what lies on it.
final class FreeMeshKeysTests: XCTestCase {
    /// A member in depth with a part `lid` under `body`, a `bingo` block that gives the band, and the band itself:
    /// a tube round the y axis, 60 tall, its radius 30 at its foot and 40 at its top, plus the param `swell`.
    func member(bingo: String? = nil, surface: String = "band", band: String = "", more: String = "") -> String {
        let block = bingo ?? "let wide = 30 + $swell\nfn radius(along) = wide + 10 * along\nfn band(round, along) = [radius(along) * sin(360 * round), 60 * along - 30, radius(along) * cos(360 * round)]"
        return """
        bingo = \"\"\"
        \(block)
        \"\"\"

        [params]
        swell = 0

        [group.body]
        joint = [0, 0, 0]

        [group.lid]
        in = "body"
        joint = [0, 10, 0]

        [[shape]]
        in = "body"
        id = "band"
        kind = "mesh"
        surface = "\(surface)"
        color = "#cc8866"
        \(band)
        \(more)
        """
    }

    let movie = "size = [300, 400]\nfps = 2\nend = 1\n\n[style]\nname = \"neomod\"\n\n[camera]\n\n[[shape]]\ncast-member = \"ringed\"\nid = \"it\"\nat = [150, 200]\n"

    func folder(member: String, movie: String) throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("rings-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        try member.write(to: folder.appendingPathComponent("props/ringed.toml"), atomically: true, encoding: .utf8)
        try movie.write(to: folder.appendingPathComponent("ringed.liven"), atomically: true, encoding: .utf8)
        return folder
    }

    func scene(member: String, movie: String? = nil) throws -> Scene {
        let folder = try folder(member: member, movie: movie ?? self.movie)
        defer { try? FileManager.default.removeItem(at: folder) }
        guard let s = try loadDrawing(scene: folder.appendingPathComponent("ringed.liven")) as? Scene else { throw LivenError("not a scene") }
        return s
    }

    func index(_ s: Scene, _ name: String) throws -> Int {
        try XCTUnwrap(s.actors.indices.first { s.named[name] == .shape($0) }, name)
    }

    func loft(_ s: Scene, _ name: String) throws -> Loft {
        let n = try index(s, name)
        return try XCTUnwrap(s.rootedMeshes[n]?.loft ?? (s.actors[n].shape as? MeshShape)?.loft, name)
    }

    func band(around: Int, stations: Int, swell: Double = 0) -> [SIMD3<Double>] {
        (0 ..< stations).flatMap { r in
            (0 ..< around).map { c in
                let round = Double(c) / Double(around), along = Double(r) / Double(stations - 1)
                let radius = 30 + swell + 10 * along
                return SIMD3(radius * sin(2 * .pi * round), 60 * along - 30, radius * cos(2 * .pi * round))
            }
        }
    }

    func assertRefused(_ member: String, movie: String? = nil, says words: [String], file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertThrowsError(try scene(member: member, movie: movie), file: file, line: line) { error in
            for w in words { XCTAssertTrue("\(error)".contains(w), "says \(w): \(error)", file: file, line: line) }
        }
    }

    func assertClose(_ a: [SIMD3<Double>], _ b: [SIMD3<Double>], file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(a.count, b.count, file: file, line: line)
        var worst = 0.0
        for (p, q) in zip(a, b) { worst = max(worst, simd_length(p - q)) }
        XCTAssertLessThan(worst, 1e-9, file: file, line: line)
    }

    // MARK: The sampling

    func testABandLoadsWithItsFunctionsPoints() throws {
        let s = try scene(member: member(band: "around = 24\nstations = 5\nsteps = 3\nrim = 2"))
        let mesh = try XCTUnwrap(s.actors[try index(s, "it/band")].shape as? MeshShape)
        let free = try XCTUnwrap(try loft(s, "it/band").spec.free)
        XCTAssertEqual(free.around, 24)
        XCTAssertEqual(free.rows, 5)
        XCTAssertEqual(free.rim, 2)
        XCTAssertEqual(mesh.free?.spec.steps, 3)
        XCTAssertEqual(mesh.free?.lands, false)
        assertClose(free.points.points, band(around: 24, stations: 5))
        XCTAssertEqual(mesh.girth, 80, accuracy: 1e-9, "twice the farthest a point stands from its ring's mean")
        XCTAssertFalse(mesh.mesh.indices.isEmpty)
        // The surface passes through its written points.
        let at = try loft(s, "it/band").point(at: SurfaceAddress(0.5, 90))
        XCTAssertEqual(simd_length(at.vector - SIMD3(35, 0, 0)), 0, accuracy: 1e-6)
    }

    func testItsDefaultsAreSixtyFourRoundSixteenRings() throws {
        let s = try scene(member: member())
        let spec = try loft(s, "it/band").spec
        XCTAssertEqual(spec.free?.around, 64)
        XCTAssertEqual(spec.free?.rows, 16)
        XCTAssertEqual(spec.steps, 2)
        XCTAssertEqual(spec.free?.rim, 0)
    }

    func testAParamTheFunctionReadsGivesTwoUsesTwoGrids() throws {
        let two = movie + "\n[[shape]]\ncast-member = \"ringed\"\nid = \"other\"\nat = [150, 200]\nwith = { swell = 6 }\n"
        let s = try scene(member: member(band: "around = 16\nstations = 4"), movie: two)
        let a = try XCTUnwrap(try loft(s, "it/band").spec.free), b = try XCTUnwrap(try loft(s, "other/band").spec.free)
        assertClose(a.points.points, band(around: 16, stations: 4))
        assertClose(b.points.points, band(around: 16, stations: 4, swell: 6))
        XCTAssertNotEqual(a.points, b.points)
    }

    func testTwoUsesGivenTheSameParamsShareOneGrid() throws {
        let two = movie + "\n[[shape]]\ncast-member = \"ringed\"\nid = \"other\"\nat = [100, 200]\n"
        let s = try scene(member: member(band: "around = 16\nstations = 4"), movie: two)
        let a = try XCTUnwrap(try loft(s, "it/band").spec.free), b = try XCTUnwrap(try loft(s, "other/band").spec.free)
        XCTAssertTrue(a.points === b.points)
    }

    // MARK: The function's refusals

    func testAFunctionThatGivesNoPointInDepthIsRefusedWithItsRingAndPlace() {
        assertRefused(member(bingo: "fn band(round, along) = round + along"),
                      says: ["shape[0].surface` is `band`", "ring 0, place 0 round", "a number", "point in depth"])
        assertRefused(member(bingo: "fn band(round, along) = [round, along]"),
                      says: ["shape[0].surface` is `band`", "ring 0, place 0 round", "a flat point"])
        // Whole until the third ring's ninth place.
        assertRefused(member(bingo: "fn band(round, along) = if along > 0.5 then (if round > 0.49 then [round, along] else [sin(360 * round), along, cos(360 * round)]) else [sin(360 * round), along, cos(360 * round)]", band: "around = 16\nstations = 4"),
                      says: ["ring 2, place 8 round", "a flat point"])
    }

    func testAFunctionThatFailsAtOnePlaceIsRefusedWithItsRingAndPlace() {
        assertRefused(member(bingo: "fn band(round, along) = [sqrt(1.25 - round - along), along, round]", band: "around = 10\nstations = 3"),
                      says: ["shape[0].surface` is `band`", "ring 1, place 8 round", "band(0.8, 0.5)"])
    }

    func testASurfaceNamingNoFunctionIsRefused() {
        assertRefused(member(bingo: "fn other(round, along) = [round, along, 0]"), says: ["shape[0].surface` is `band`", "no `fn`"])
        assertRefused(member(bingo: "fn band(round) = [round, 0, 0]"), says: ["shape[0].surface` is `band`", "fn band(round)", "two numbers"])
        assertRefused(member(surface: "= 1 + 1"), says: ["surface", "written as it stands"])
        assertRefused(member(surface: "a b"), says: ["surface", "the name of a `fn`"])
    }

    func testItsCountsAreHeldToTheirRanges() {
        assertRefused(member(band: "around = 7"), says: ["shape[0].around`", "from 8 to 256"])
        assertRefused(member(band: "around = 12.5"), says: ["shape[0].around`", "whole number"])
        assertRefused(member(band: "stations = 1"), says: ["shape[0].stations`", "from 2 to 128"])
        assertRefused(member(band: "stations = 129"), says: ["shape[0].stations`", "from 2 to 128"])
        assertRefused(member(band: "steps = 0"), says: ["shape[0].steps`", "from 1 to 64"])
        assertRefused(member(band: "rim = -1"), says: ["shape[0].rim`", "0 or more"])
    }

    func testAFileThatWritesTheGridIsRefused() {
        assertRefused(member(band: "surface-grid = [[0, 0, 0]]"), says: ["surface-grid", "is not a key here"])
    }

    func testASurfaceOutsideAMemberIsRefused() {
        let outside = movie + "\n[[shape]]\nkind = \"mesh\"\nsurface = \"band\"\ncolor = \"#cc8866\"\n"
        XCTAssertThrowsError(try scene(member: member(), movie: outside))
    }

    // MARK: The keys refused beside `surface`

    let path = "props/ringed.toml.shape[0]"

    func values(_ more: [String: Any] = [:]) -> [String: Any] {
        var v: [String: Any] = ["kind": "mesh", "id": "band", "in": "body", "color": "#cc8866", "shade": "#884433", "surface": "band",
                                MeshShape.gridKey: FreePoints(band(around: 64, stations: 16))]
        for (k, x) in more { v[k] = x }
        return v
    }

    func read(_ v: [String: Any]) throws -> MeshShape {
        let env = Env(width: 1080, height: 1920, fps: 30, style: try Style.load(name: "tug", dir: nil, overrides: [:]), bindings: Bindings(),
                      folder: FileManager.default.temporaryDirectory, lenient: false)
        let t = Table(v, path: path)
        let mesh = try MeshShape(t, env)
        try Scene.checkMesh(t)
        return mesh
    }

    func assertKeyRefused(_ v: [String: Any], at key: String, says words: String, checked: Bool = true, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertThrowsError(try read(v), file: file, line: line) { error in
            let said = "\(error)"
            XCTAssertTrue(said.contains("`\(path).\(key)`"), "names `\(key)`: \(said)", file: file, line: line)
            XCTAssertTrue(said.contains(words), said, file: file, line: line)
        }
        if checked { XCTAssertThrowsError(try Scene.checkMesh(Table(v, path: path)), file: file, line: line) }
    }

    func testAWellFormedSurfaceReads() throws {
        let mesh = try read(values(["hollow": 2, "press": 3, "tones": 3, "inside": "#222222", "pattern": ["kind": "bands", "count": 4, "color": "#224466"] as [String: Any]]))
        XCTAssertNotNil(mesh.loft)
        XCTAssertEqual(mesh.loft?.spec.hollow, 2)
        XCTAssertEqual(mesh.hollow, 2)
        XCTAssertEqual(mesh.press, 3)
        XCTAssertEqual(mesh.toneCount, 3)
        XCTAssertNotNil(mesh.inside)
        XCTAssertNotNil(mesh.pattern)
        XCTAssertNil(mesh.over)
        XCTAssertNil(mesh.bend)
        XCTAssertNil(mesh.wrap)
    }

    func testAMeshIsMadeOneWay() {
        let words = "a mesh is made one way"
        assertKeyRefused(values(["rings": [["at": 0, "size": [10, 10]]] as [Any]]), at: "rings", says: words)
        assertKeyRefused(values(["wrap": [["mesh": "upper", "depth": 4]] as [Any]]), at: "wrap", says: words)
        assertKeyRefused(values(["d": "M 0 0 L 10 0 L 10 10 Z"]), at: "d", says: words)
    }

    func testItTakesNoAxisBendCutBridgeHostOrSlabKey() {
        assertKeyRefused(values(["axis": [[0, 0, 0], [0, 10, 0]] as [Any]]), at: "axis", says: "has no axis")
        assertKeyRefused(values(["front": [1, 0, 0] as [Any]]), at: "front", says: "has no axis")
        assertKeyRefused(values(["blend": 0.5]), at: "blend", says: "bends through none")
        for key in ["cut", "cut_and"] { assertKeyRefused(values([key: [0, 1, 0] as [Any]]), at: key, says: "its ends are open already") }
        for key in ["cut_at", "cut_and_at"] { assertKeyRefused(values([key: 4]), at: key, says: "its ends are open already") }
        assertKeyRefused(values(["bridge": 10]), at: "bridge", says: "goes with `wrap`")
        assertKeyRefused(values(["over": "ball", "address": [0.5, 0] as [Any]]), at: "over", says: "grows from no mesh")
        assertKeyRefused(values(["address": [0.5, 0] as [Any]]), at: "address", says: "grows from no mesh")
        assertKeyRefused(values(["thick": 4]), at: "thick", says: "extruded from a path")
        assertKeyRefused(values(["rule": "evenodd"]), at: "rule", says: "extruded from a path")
        assertKeyRefused(values(["meld": 4]), at: "meld", says: "grows from none and crosses none", checked: false)
    }

    func testLandOnAMeshWithNoSurfaceIsRefused() {
        let rings: [String: Any] = ["kind": "mesh", "id": "ball", "in": "body", "color": "#cc8866", "shade": "#884433", "axis": [[0, -10, 0], [0, 10, 0]] as [Any],
                                    "rings": [["at": 0, "size": [10, 10]], ["at": 1, "size": [10, 10]]] as [Any],
                                    "land": [["ring": "first", "on": [["mesh": "ball", "depth": 0]]]] as [Any]]
        assertKeyRefused(rings, at: "land", says: "this mesh writes no `surface`")
    }

    func testOneThatLandsARingWaitsForTheScene() throws {
        let mesh = try read(values(["land": [["ring": "first", "on": [["mesh": "ball", "depth": 0]]]] as [Any]]))
        XCTAssertNil(mesh.loft)
        XCTAssertTrue(mesh.mesh.indices.isEmpty)
        XCTAssertEqual(mesh.free?.lands, true)
        XCTAssertEqual(mesh.free?.spec.free?.rows, 16)
    }

    // MARK: What lies on it, and what may not wrap it

    let grown = """

        [[shape]]
        in = "body"
        id = "ridge"
        kind = "relief"
        over = "band"
        address = [0.5, 0]
        d = "M -10 0 L 10 0"
        width = 6
        rise = 2

        [[shape]]
        in = "body"
        id = "flap"
        kind = "region"
        over = "band"
        address = [0.5, 180]
        d = "M -12 -8 L 12 -8 L 12 8 L -12 8 Z"
        lip = 4
        carrier = "lid"

        [[shape]]
        in = "body"
        id = "dot"
        kind = "disc"
        over = "band"
        address = [0.5, 90]
        at = [0, 0]
        size = [8, 8]
        color = "black"

        [[shape]]
        in = "body"
        id = "patch"
        kind = "mesh"
        over = "band"
        address = [0.5, 270]
        d = "M -8 -6 L 8 -6 L 8 6 L -8 6 Z"
        rise = 3
        color = "#2255cc"

        [[shape]]
        in = "body"
        id = "tuft"
        kind = "mesh"
        over = "band"
        address = [0.7, 45]
        axis = [[0, 0, 0], [0, 0, 12]]
        rings = [{ at = 0, size = [8, 8] }, { at = 1, size = [0, 0] }]
        color = "#553311"

        """

    func testAReliefARegionAMarkAShellAndALockOverItLoad() throws {
        let s = try scene(member: member(band: "around = 32\nstations = 8", more: grown))
        let host = try loft(s, "it/band")
        XCTAssertEqual(host.spec.reliefs.count, 1)
        XCTAssertEqual(host.spec.carried.count, 1)
        XCTAssertNotNil(host.spec.free)
        // The lock stands on the band: its foot at the band's surface there, its tip 12 px out.
        let tuft = try loft(s, "it/tuft")
        let foot = host.point(at: SurfaceAddress(0.7, 45)), out = host.normal(at: SurfaceAddress(0.7, 45))
        let tip = tuft.point(at: SurfaceAddress(1, 0))
        XCTAssertEqual(simd_length(tip.vector - (foot.vector + 12 * out.vector)), 0, accuracy: 0.5)
        XCTAssertFalse(try XCTUnwrap(s.rootedMeshes[try index(s, "it/patch")]).mesh.indices.isEmpty)
        XCTAssertNoThrow(try s.image(at: 0, panels: []))
        XCTAssertTrue(s.surfaceListing(at: 0).rows.contains { $0.name == "it/band" && $0.kind == "rings in space" })
    }

    /// A mesh of rings in space that neither lands a ring nor is cast is lofted when it is read, as a mesh of rings
    /// is, so a wrap may be made from it. One that lands or is cast is refused (`LandKeysTests`).
    func testAWrapMayBeMadeFromAMeshOfRingsInSpaceThatWaitsOnNothing() throws {
        let skin = "\n[[shape]]\nin = \"body\"\nid = \"skin\"\nkind = \"mesh\"\naxis = [[0, -30, 0], [0, 30, 0]]\nwrap = [{ mesh = \"band\", depth = 4 }]\ncolor = \"#cc8866\"\n"
        let s = try scene(member: member(more: skin))
        XCTAssertEqual(s.wrapSources[try index(s, "it/skin")], [try index(s, "it/band")])
        XCTAssertFalse(try loft(s, "it/skin").spec.free != nil, "the skin is lofted from rings the wrap worked out")
    }

    // MARK: Kept work and cost

    func testAWarmLoadEqualsAColdOne() throws {
        let folder = try folder(member: member(band: "around = 32\nstations = 8", more: grown), movie: movie)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("ringed.liven")
        let memory = LoadMemory()
        _ = try loadDrawing(text: movie, at: url, memory: memory)
        let edited = movie.replacingOccurrences(of: "at = [150, 200]", with: "at = [140, 210]")
        let warm = try XCTUnwrap(try loadDrawing(text: edited, at: url, memory: memory) as? Scene)
        let cold = try XCTUnwrap(try loadDrawing(text: edited, at: url) as? Scene)
        XCTAssertEqual(try loft(warm, "it/band").spec.free?.points, try loft(cold, "it/band").spec.free?.points)
        XCTAssertEqual(try loft(warm, "it/band").spec, try loft(cold, "it/band").spec)
        let a = try XCTUnwrap(try warm.image(at: 0, panels: []).dataProvider?.data as Data?)
        let b = try XCTUnwrap(try cold.image(at: 0, panels: []).dataProvider?.data as Data?)
        XCTAssertEqual(a, b)
    }

    /// The largest grid, 256 round by 128 rings, of a function that reads a `let` and calls a second `fn`: the `let`
    /// sums 200,000 terms, so working it once a point, 32,768 times, would take minutes.
    func testSamplingTheLargestGridWorksItsLetOnce() throws {
        let bingo = """
            let wide = 30 + sum(k, 1000, sum(j, 200, 1)) / 200000
            fn radius(along) = wide + 10 * along
            fn band(round, along) = [radius(along) * sin(360 * round), 60 * along - 30, radius(along) * cos(360 * round)]
            """
        let folder = try folder(member: member(bingo: bingo, band: "around = 256\nstations = 128\nsteps = 1"), movie: movie)
        defer { try? FileManager.default.removeItem(at: folder) }
        let (drawing, seconds) = try cpuSeconds { try loadDrawing(scene: folder.appendingPathComponent("ringed.liven")) }
        let s = try XCTUnwrap(drawing as? Scene)
        let free = try XCTUnwrap(try loft(s, "it/band").spec.free)
        XCTAssertEqual(free.points.points.count, 256 * 128)
        XCTAssertEqual(simd_length(free.points.points[0] - SIMD3(0, -30, 31)), 0, accuracy: 1e-9)
        XCTAssertLessThan(seconds, 2)
    }
}
