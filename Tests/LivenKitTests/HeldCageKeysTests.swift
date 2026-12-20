import XCTest
import LivenEngine
import simd
@testable import LivenKit

/// A held member's cage naming its holder's meshes as `holder/<id>`: in a point's `land` and in the cage's `into`,
/// found up the holder chain nearest first, with what each may not name and what nothing else that names a mesh may.
/// The holder, `held-ball`, holds `held-patch` in its part `arm` beside a ball lofted about the origin; the movie
/// uses the holder as `it`.
final class HeldCageKeysTests: XCTestCase {
    static let ball = """

    [[shape]]
    in = "arm"
    id = "ball"
    kind = "mesh"
    axis = [[0, -40, 0], [0, 40, 0]]
    rings = [{ at = 0, size = [0, 0] }, { at = 0.5, size = [80, 80] }, { at = 1, size = [0, 0] }]
    color = "#cc8866"
    """

    /// The holder: the ball, `more` after it, and a held use of `held` in `arm`.
    func holder(_ more: String = "", ball: String = ball, held: String = "held-patch") -> String {
        """
        [group.body]
        joint = [0, 0, 0]

        [group.arm]
        in = "body"
        joint = [0, 0, 0]
        \(ball)
        \(more)

        [[shape]]
        in = "arm"
        id = "patch"
        cast-member = "\(held)"
        at = [0, 0]
        """
    }

    /// The held member: a cage whose first point lands by `land`, written with `keys` beside it, and `more` after it.
    func patch(_ keys: String = "", land: String = "holder/ball", more: String = "") -> String {
        """
        bingo = \"\"\"
        fn band(round, along) = [20 * sin(360 * round), 60 * along - 30, 20 * cos(360 * round) + 70]
        \"\"\"

        [group.patch]
        joint = [0, 0, 0]

        [[shape]]
        in = "patch"
        id = "skin"
        kind = "mesh"
        color = "#cc8866"
        cage = { points = [{ at = [0, 0, 50], land = [{ mesh = "\(land)", depth = 1 }] }, [10, 0, 50], [0, 10, 50]], faces = [[0, 1, 2]] }
        \(keys)
        \(more)
        """
    }

    /// A member between the holder and the patch, holding the patch in its part `piece`, with `more` beside it.
    func casting(_ more: String = "") -> String {
        """
        [group.piece]
        joint = [0, 0, 0]
        \(more)

        [[shape]]
        in = "piece"
        id = "nose"
        cast-member = "held-patch"
        at = [0, 0]
        """
    }

    static let movie = "size = [300, 400]\nfps = 2\nend = 1\n\n[style]\nname = \"neomod\"\n\n[camera]\n\n[[shape]]\ncast-member = \"held-ball\"\nid = \"it\"\nat = [150, 200]\n"

    /// The movie loaded with the holder and the patch, and any others, beside it by name.
    func scene(holder: String, patch: String, others: [String: String] = [:]) throws -> Scene {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("held-cage-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        let files = others.merging(["held-ball": holder, "held-patch": patch]) { a, _ in a }
        for (name, text) in files { try text.write(to: folder.appendingPathComponent("props/\(name).toml"), atomically: true, encoding: .utf8) }
        try Self.movie.write(to: folder.appendingPathComponent("held.liven"), atomically: true, encoding: .utf8)
        guard let s = try loadDrawing(scene: folder.appendingPathComponent("held.liven")) as? Scene else { throw LivenError("not a scene") }
        return s
    }

    /// The one mesh that is no cage in the use named `use`: its ball.
    func ball(_ s: Scene, in use: String) throws -> Int {
        let rig = try XCTUnwrap(s.useRigs.values.first { $0.name == use }, use)
        return try XCTUnwrap(s.formPlaces.keys.sorted().first { s.formPlaces[$0]?.use == rig.use && (s.actors[$0].shape as? MeshShape)?.cage == nil }, use)
    }

    func assertRefused(holder: String? = nil, patch: String, others: [String: String] = [:], says words: [String],
                       file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertThrowsError(try scene(holder: holder ?? self.holder(), patch: patch, others: others), file: file, line: line) { error in
            for w in words { XCTAssertTrue("\(error)".contains(w), "says \(w): \(error)", file: file, line: line) }
        }
    }

    // MARK: What it reads

    func testAPointAndTheIntoNameTheHoldersBall() throws {
        let s = try scene(holder: holder(), patch: patch("into = \"holder/ball\"\nmeld = 2"))
        let outer = try ball(s, in: "it")
        let cage = try XCTUnwrap(s.cageSources.keys.first)
        XCTAssertEqual(s.cageSources[cage]?.lands.first, [outer])
        XCTAssertEqual(s.cageSources[cage]?.joins, [outer])
    }

    func testTheNearestHolderWithTheMeshWins() throws {
        // The casting between holds a ball of its own, which shadows the outer holder's.
        let inner = Self.ball.replacingOccurrences(of: "in = \"arm\"", with: "in = \"piece\"")
        let s = try scene(holder: holder(held: "held-casting"), patch: patch("into = \"holder/ball\"\nmeld = 2"),
                          others: ["held-casting": casting(inner)])
        let near = try ball(s, in: "it/patch")
        let cage = try XCTUnwrap(s.cageSources.keys.first)
        XCTAssertEqual(s.cageSources[cage]?.lands.first, [near])
        XCTAssertEqual(s.cageSources[cage]?.joins, [near])
    }

    func testTwoLevelsDownReachesTheOuterHolder() throws {
        let s = try scene(holder: holder(held: "held-casting"), patch: patch("into = \"holder/ball\"\nmeld = 2"),
                          others: ["held-casting": casting()])
        let outer = try ball(s, in: "it")
        let cage = try XCTUnwrap(s.cageSources.keys.first)
        XCTAssertEqual(s.cageSources[cage]?.lands.first, [outer])
        XCTAssertEqual(s.cageSources[cage]?.joins, [outer])
    }

    // MARK: With no holder in depth

    /// The patch's cage as it stands with no holder: its points as written, joined to nothing, and the summary's note.
    func assertStandsAsWritten(_ s: Scene, file: StaticString = #filePath, line: UInt = #line) throws {
        let cage = try XCTUnwrap(s.cageSources.keys.first, file: file, line: line)
        XCTAssertEqual(s.cageSources[cage]?.lands.first, [], file: file, line: line)
        XCTAssertEqual(s.cageSources[cage]?.joins, [], file: file, line: line)
        XCTAssertEqual(s.cageSources[cage]?.unheld, ["holder/ball"], file: file, line: line)
        let made = try XCTUnwrap(s.rootedMeshes[cage]?.cage, file: file, line: line)
        XCTAssertTrue(made.landedBy.allSatisfy { $0 == .zero }, "every point stands as written", file: file, line: line)
        XCTAssertNil(made.joining, file: file, line: line)
        let notes = s.summary.filter { $0.contains("names its holder's meshes") }
        XCTAssertEqual(notes.count, 1, "\(s.summary)", file: file, line: line)
        let note = try XCTUnwrap(notes.first, file: file, line: line)
        XCTAssertTrue(note.hasPrefix("note: "), note, file: file, line: line)
        XCTAssertTrue(note.contains(".cage names its holder's meshes (holder/ball), and this use is held by no member in depth; its points stand as written"),
                      note, file: file, line: line)
    }

    func testAPatchUsedByAMovieDirectlyStandsAsWrittenWithANote() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("held-cage-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        try patch("into = \"holder/ball\"\nmeld = 2").write(to: folder.appendingPathComponent("props/held-patch.toml"), atomically: true, encoding: .utf8)
        let movie = Self.movie.replacingOccurrences(of: "held-ball", with: "held-patch")
        try movie.write(to: folder.appendingPathComponent("direct.liven"), atomically: true, encoding: .utf8)
        let s = try XCTUnwrap(try loadDrawing(scene: folder.appendingPathComponent("direct.liven")) as? Scene)
        try assertStandsAsWritten(s)
    }

    func testAPatchDrawnAloneStandsAsWrittenWithANote() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("held-cage-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        let url = folder.appendingPathComponent("props/held-patch.toml")
        try patch("into = \"holder/ball\"\nmeld = 2").write(to: url, atomically: true, encoding: .utf8)
        let s = try loadDrawing(castMember: url, style: "neomod", bake: .later)
        try assertStandsAsWritten(s)
    }

    func testAnIntoOfHolderMeshesAloneStillRequiresMeld() {
        assertRefused(patch: patch("into = \"holder/ball\"", land: "holder/ball"), says: ["meld"])
    }

    // MARK: What it refuses

    func testAHolderWithoutTheMeshIsRefusedNamingTheHolders() {
        assertRefused(patch: patch(land: "holder/bowl"),
                      says: ["land[0].mesh` names `holder/bowl`", "no mesh's `id` in a member that holds this one (`it`)"])
        assertRefused(patch: patch("into = \"holder/bowl\"\nmeld = 2", land: "holder/ball"),
                      says: ["names `holder/bowl`", "no mesh's `id` in a member that holds this one (`it`)"])
        assertRefused(holder: holder(held: "held-casting"), patch: patch(land: "holder/bowl"), others: ["held-casting": casting()],
                      says: ["no mesh's `id` in a member that holds this one (`it/patch`, `it`)"])
    }

    func testAHoldersMeshLeftOutIsRefusedAsLeftOut() {
        let hidden = holder(ball: Self.ball.replacingOccurrences(of: "id = \"ball\"", with: "id = \"ball\"\nhide = \"= 1\""))
        assertRefused(holder: hidden, patch: patch(), says: ["names `holder/ball`, which is left out of the movie", "landed only on meshes the movie holds"])
        assertRefused(holder: hidden, patch: patch("into = \"holder/ball\"\nmeld = 2", land: "holder/ball").replacingOccurrences(of: "{ at = [0, 0, 50], land = [{ mesh = \"holder/ball\", depth = 1 }] }", with: "[0, 0, 50]"),
                      says: ["names `holder/ball`, which is left out of the movie", "shaded only into meshes the movie holds"])
    }

    func testAHoldersReliefAndCageAreRefusedAsTheMembersOwnAre() {
        let relief = "\n[[shape]]\nin = \"arm\"\nid = \"ridge\"\nkind = \"relief\"\nover = \"ball\"\naddress = [0.5, 0]\nwidth = 2\nrise = 1\nthrough = [[0, 0], [4, 0]]"
        assertRefused(holder: holder(relief), patch: patch(land: "holder/ridge"), says: ["`holder/ridge`, a relief", "name its host"])
        assertRefused(holder: holder(relief), patch: patch("into = \"holder/ridge\"\nmeld = 2"), says: ["`holder/ridge`, a relief", "no triangles of its own"])
        let cage = "\n[[shape]]\nin = \"arm\"\nid = \"lid\"\nkind = \"mesh\"\ncolor = \"#cc8866\"\ncage = { points = [[0, 0, 90], [10, 0, 90], [0, 10, 90]], faces = [[0, 1, 2]] }"
        assertRefused(holder: holder(cage), patch: patch(land: "holder/lid"), says: ["`holder/lid`, a cage", "landed on no other cage"])
    }

    func testABareNameOfAHoldersMeshIsRefusedWithAHint() {
        assertRefused(patch: patch(land: "ball"), says: ["names `ball`, which is no mesh's `id` in this member; name its holder's as `holder/ball`"])
        assertRefused(patch: patch("into = \"ball\"\nmeld = 2", land: "holder/ball"),
                      says: ["a mesh of another use: a cage is shaded only into the meshes of its own member; name its holder's as `holder/ball`"])
    }

    func testNothingButACageTakesAHoldersMesh() {
        let wrap = "\n[[shape]]\nin = \"patch\"\nid = \"wrapped\"\nkind = \"mesh\"\ncolor = \"#cc8866\"\naxis = [[0, -50, 0], [0, 50, 0]]\nwrap = [{ mesh = \"holder/ball\", depth = 2 }]"
        assertRefused(patch: patch(more: wrap), says: ["names `holder/ball`, a mesh of the member that holds this one: a wrap wraps only the meshes of its own member"])
        let band = "\n[[shape]]\nin = \"patch\"\nid = \"band\"\nkind = \"mesh\"\nsurface = \"band\"\naround = 16\nstations = 5\ncolor = \"#cc8866\"\n"
        assertRefused(patch: patch(more: band + "land = [{ ring = \"last\", on = [{ mesh = \"holder/ball\", depth = 5 }] }]"),
                      says: ["a mesh of the member that holds this one: a ring is landed only on the meshes of its own member"])
        assertRefused(patch: patch(more: band + "cast = [{ mesh = \"holder/ball\", depth = 5 }]\nbehind = 70"),
                      says: ["a mesh of the member that holds this one: a mesh is cast only onto the meshes of its own member"])
        let loft = "\n[[shape]]\nin = \"patch\"\nid = \"tube\"\nkind = \"mesh\"\ncolor = \"#cc8866\"\naxis = [[0, -50, 30], [0, 50, 30]]\nrings = [{ at = 0, size = [10, 10] }, { at = 1, size = [10, 10] }]\ninto = \"holder/ball\"\nmeld = 2"
        assertRefused(patch: patch(more: loft), says: ["a mesh is shaded only into a mesh of its own member; a cage is shaded into its holder's by its own `into`"])
    }

    func testAMembersOwnIdThatStartsHolderIsRefused() {
        assertRefused(holder: holder(Self.ball.replacingOccurrences(of: "id = \"ball\"", with: "id = \"holder/bowl\"")), patch: patch(),
                      says: ["is `holder/bowl`", "is no shape's own `id`"])
    }
}
