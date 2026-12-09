import XCTest
import CoreGraphics
import LivenEngine
@testable import LivenKit

/// A shell, a mesh that lies on a region of another: what it refuses, and that it stands on its host's plane.
final class ShellTests: XCTestCase {
    /// A lofted tube 100 tall and 40 across standing in the part `body`, the host.
    let host = """
        [[shape]]
        in = "body"
        id = "tube"
        kind = "mesh"
        axis = [[0, 0, 0], [0, 100, 0]]
        rings = [{ at = 0, size = [40, 40] }, { at = 1, size = [40, 40] }]
        color = "#cc2222"

        """

    /// A shell on the tube: a patch 20 by 20 at its front, 4 px off it.
    let shell = """

        [[shape]]
        in = "body"
        id = "patch"
        kind = "mesh"
        over = "tube"
        address = [0.5, 0]
        d = "M -10 -10 L 10 -10 L 10 10 L -10 10 Z"
        rise = 4
        color = "#2244cc"

        """

    /// The member: its part, then `shapes`.
    func member(_ shapes: String) -> String {
        "[group.body]\njoint = [0, 0, 0]\n\n" + shapes
    }

    func scene(member: String) throws -> Scene {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("shell-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        try member.write(to: folder.appendingPathComponent("props/shelled.toml"), atomically: true, encoding: .utf8)
        let url = folder.appendingPathComponent("shelled.liven")
        try "size = [300, 400]\nfps = 2\nend = 1\n\n[style]\nname = \"neomod\"\n\n[camera]\n\n[[shape]]\ncast-member = \"shelled\"\nid = \"it\"\nat = [150, 300]\n"
            .write(to: url, atomically: true, encoding: .utf8)
        guard let s = try loadDrawing(scene: url) as? Scene else { throw LivenError("not a scene") }
        return s
    }

    func assertRefused(_ member: String, says words: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertThrowsError(try scene(member: member), file: file, line: line) { error in
            XCTAssertTrue("\(error)".contains(words), "\(error)", file: file, line: line)
        }
    }

    /// The tube and the shell with `more` lines after it.
    func with(_ more: String) -> String { member(host + shell + more) }

    /// The tube and the shell with `line` taken out and `more` after it.
    func without(_ line: String, _ more: String = "") -> String {
        member(host + shell.replacingOccurrences(of: line + "\n", with: "") + more)
    }

    func testAShellLoads() throws {
        let s = try scene(member: with(""))
        guard case .shape(let n)? = s.named["it/patch"] else { return XCTFail("no shell") }
        let rooted = try XCTUnwrap(s.rootedMeshes[n])
        XCTAssertNotNil(rooted.shell)
        XCTAssertGreaterThan(rooted.mesh.positions.count, 0)
        XCTAssertNotNil((s.actors[n].shape as? MeshShape)?.shell)
    }

    func testWhatAShellRefuses() {
        // A slab's keys and a loft's.
        assertRefused(with("thick = 10\n"), says: "a shell stands off the mesh it lies on, so write `rise`")
        assertRefused(with("at = [0, 0, 0]\n"), says: "`at` stands a slab in its part; a shell lies on the mesh `over` names at its `address`, and takes no `at`")
        assertRefused(with("side = \"left\"\n"), says: "a shell lies on the mesh `over` names at its `address`, and takes no `side`")
        assertRefused(with("rings = [{ at = 0, size = [5, 5] }, { at = 1, size = [5, 5] }]\n"), says: "not lofted, and takes no `rings`")
        assertRefused(with("axis = [[0, 0, 0], [0, 20, 0]]\n"), says: "not lofted, and takes no `axis`")
        assertRefused(with("around = 16\n"), says: "a shell is cut as fine as the mesh it lies on, and takes no `around`")
        assertRefused(with("steps = 4\n"), says: "a shell is cut as fine as the mesh it lies on, and takes no `steps`")
        assertRefused(with("blend = 0.5\n"), says: "a shell bends with the mesh it lies on, by that mesh's `blend`, and takes none of its own")
        assertRefused(with("pattern = { kind = \"stripes\", count = 4, color = \"cream\" }\n"), says: "a shell is painted in the tones of its one color, and takes no `pattern`")
        // It is pressed with its host.
        assertRefused(with("press = 3\n"), says: "a shell is pressed with the mesh it lies on, by its host's `press`, and takes none of its own")
        assertRefused(with("frame = { press = \"= 3\" }\n"), says: "frame.press`: a shell is pressed with the mesh it lies on")
        // Its region.
        assertRefused(with("of = [\"tube\"]\n"), says: "a shell's region is its path `d`, its points `through` or built from art by `of`, one of the three")
        assertRefused(with("op = \"union\"\n"), says: "op` needs `of`: the `id`s of the art whose outlines it combines into the shell's region")
        assertRefused(with("rule = \"odd\"\n"), says: "is nonzero or evenodd, not `odd`")
        assertRefused(member(host + shell.replacingOccurrences(of: "M -10 -10 L 10 -10 L 10 10 L -10 10 Z", with: "M 0 0 L 10 0 Z")), says: "d`: a shell's region fills nothing on the mesh it lies on")
        // Where it lies.
        assertRefused(without("address = [0.5, 0]"), says: "lies on the mesh `over` names: give it `address = [along, around]`")
        assertRefused(member(host + shell.replacingOccurrences(of: "address = [0.5, 0]", with: "address = [1.5, 0]")), says: "is `[along, around]`: the share of the host's axis from 0 to 1")
        assertRefused(member(host + shell.replacingOccurrences(of: "over = \"tube\"", with: "over = \"pipe\"")), says: "names `pipe`, which is no mesh's `id`")
        // How far it stands off and how its edge comes down.
        assertRefused(without("rise = 4"), says: "is a shell: give it `rise`, how far it stands off the mesh it lies on")
        assertRefused(member(host + shell.replacingOccurrences(of: "rise = 4", with: "rise = 0")), says: "is how far the shell stands off the mesh it lies on, px, more than 0")
        assertRefused(with("edge = \"sharp\"\n"), says: "is how the shell's edge comes down, wall, round or taper, not `sharp`")
        assertRefused(with("edge = \"wall\"\nlip = 3\n"), says: "`lip` is the width a `round` or a `taper` comes down over, and a `wall` comes straight down")
        assertRefused(with("lip = 0\n"), says: "is the width from its edge the shell comes down over, px, more than 0")
        // Its swells.
        let swell = "{ at = [0, 0], rise = 2, reach = 5 }"
        assertRefused(with("swell = [\(Array(repeating: swell, count: 9).joined(separator: ", "))]\n"), says: "holds 9 swells, and a shell takes at most 8")
        assertRefused(with("swell = [{ at = [0, 0], rise = 2, reach = 0 }]\n"), says: "swell[0].reach` is how far from its `at` the swell reaches, px, more than 0")
        assertRefused(with("swell = [{ at = [0, 0], rise = 2, reach = 5, width = 3 }]\n"), says: "swell[0].width` is not a key here")
        assertRefused(with("swell = { at = [0, 0], rise = 2, reach = 5 }\n"), says: "is a list of swells, each `{ at = [x, y], rise, reach }`")
        // Its paint is a mesh's.
        assertRefused(with("fill = false\n"), says: "a `mesh` is drawn by its surface, which is always filled")
        // Its host is lofted from rings: no slab, and no shell.
        let slab = "[[shape]]\nin = \"body\"\nid = \"tube\"\nkind = \"mesh\"\nd = \"M -50 -50 L 50 -50 L 50 50 L -50 50 Z\"\nthick = 20\ncolor = \"#cc2222\"\n"
        assertRefused(member(slab + shell), says: "names `tube`, a mesh extruded from a path `d`: a shell lies only on a mesh lofted from rings")
        let second = shell.replacingOccurrences(of: "id = \"patch\"", with: "id = \"second\"").replacingOccurrences(of: "over = \"tube\"", with: "over = \"patch\"")
        assertRefused(member(host + shell + second), says: "names `patch`, a shell: a shell lies only on a mesh lofted from rings")
    }

    /// Art on the tube at the shell's address: a disc 16 across named `id`, hidden, with `more` lines after it.
    func art(_ id: String, over: String = "tube", address: String = "[0.5, 0]", at: String = "[0, 0]", _ more: String = "") -> String {
        "\n[[shape]]\nin = \"body\"\nid = \"\(id)\"\nkind = \"disc\"\nover = \"\(over)\"\naddress = \(address)\nat = \(at)\nsize = [16, 16]\ncolor = \"#000000\"\nhide = true\n\(more)"
    }

    /// The shell with its region built from art: `d` taken out, and `lines` in its place.
    func built(_ lines: String = "op = \"union\"\nof = [\"one\", \"two\"]\n") -> String {
        shell.replacingOccurrences(of: "d = \"M -10 -10 L 10 -10 L 10 10 L -10 10 Z\"\n", with: lines)
    }

    /// A region built by `op` from two discs is their union: the shell stands where either is, and nowhere else.
    func testARegionIsBuiltFromArt() throws {
        let s = try scene(member: member(host + art("one", at: "[-6, 0]") + art("two", at: "[6, 0]") + built()))
        guard case .shape(let n)? = s.named["it/patch"], case .shape(let tube)? = s.named["it/tube"] else { return XCTFail("no shell") }
        XCTAssertEqual(s.actors[n].operands.count, 2)
        let shell = try XCTUnwrap(s.rootedMeshes[n]?.shell)
        let loft = try XCTUnwrap((s.actors[tube].shape as? MeshShape)?.loft)
        let ways = loft.tangents(at: SurfaceAddress(0.5, 0))
        func height(_ x: Double, _ y: Double) -> Double { shell.height(at: SurfaceAddress(0.5 - y / ways.perShare, x / ways.perDegree)) }
        XCTAssertEqual(height(-6, 0), 4 + SurfaceArt.lift, accuracy: 0.01)
        XCTAssertEqual(height(6, 0), 4 + SurfaceArt.lift, accuracy: 0.01)
        XCTAssertEqual(height(0, 7.5), 0, "between the two discs, past where they overlap")
        XCTAssertEqual(height(16, 0), 0)
        // Drawn large, it is cut again from the same region.
        XCTAssertNotNil(s.sized(n, step: 4)?.shell)
        XCTAssertEqual(s.sized(n, step: 4)?.shell?.spec.elements, shell.spec.elements)
    }

    func testWhatARegionByOpRefuses() {
        let one = art("one", at: "[-6, 0]"), two = art("two", at: "[6, 0]")
        // How it is written.
        assertRefused(member(host + one + two + built("of = [\"one\", \"two\"]\n")), says: "of` needs `op`: union, subtract, intersect, exclude")
        assertRefused(member(host + one + two + built("op = \"difference\"\nof = [\"one\", \"two\"]\n")), says: "op` is one of union, subtract, intersect, exclude, not `difference`")
        // One piece of art is the region alone: `op` combines two or more.
        assertRefused(member(host + one + two + built("op = \"union\"\nof = [\"one\"]\n")), says: "`of` names one piece of art, whose outline is the region; `op` combines two or more")
        assertRefused(member(host + one + two + built() + "rule = \"evenodd\"\n"), says: "a region built from art is filled as its art is, and takes no `rule`")
        // What it names.
        assertRefused(member(host + one + built()), says: "of[1]` names `two`, which no shape's `id` is")
        assertRefused(member(host + one + two + built("op = \"union\"\nof = [\"one\", \"tube\"]\n")), says: "of[1]` names `it/tube`, a `mesh`, which has no outline")
        // Art at another address, and on another mesh.
        assertRefused(member(host + one + art("two", address: "[0.6, 0]") + built()),
                      says: "of[1]` names `it/two`, which is not art over `tube` at the shell's `address`")
        let pipe = host.replacingOccurrences(of: "id = \"tube\"", with: "id = \"pipe\"").replacingOccurrences(of: "[0, 0, 0], [0, 100, 0]", with: "[60, 0, 0], [60, 100, 0]")
        assertRefused(member(host + pipe + one + art("two", over: "pipe") + built()),
                      says: "of[1]` names `it/two`, which is not art over `tube` at the shell's `address`")
        // Art that moves, by an act or by a formula.
        assertRefused(member(host + one + art("two", at: "[6, 0]", "move = { at = 0.2, dur = 0.3, to = [9, 0] }\n") + built()),
                      says: "of[1]` names `it/two`, which moves: a shell's region is made once when the movie is read")
        assertRefused(member(host + one + art("two", at: "[6, 0]", "frame = { scale = \"= 1 + t\" }\n") + built()),
                      says: "of[1]` names `it/two`, which moves")
        // A region that leaves nothing.
        assertRefused(member(host + one + art("two", at: "[-6, 0]") + built("op = \"subtract\"\nof = [\"one\", \"two\"]\n")),
                      says: "of`: a shell's region fills nothing on the mesh it lies on")
    }

    /// Art and a lock over a shell are addressed on the shell's host, and stand on its plane with it.
    func testAShellHostsArtAndALock() throws {
        let mark = "\n[[shape]]\nin = \"body\"\nid = \"dot\"\nkind = \"disc\"\nover = \"patch\"\naddress = [0.5, 0]\nat = [0, 0]\nsize = [6, 6]\ncolor = \"#000000\"\n"
        let lock = "\n[[shape]]\nin = \"body\"\nid = \"hair\"\nkind = \"mesh\"\nover = \"patch\"\naddress = [0.5, 0]\naxis = [[0, 0, 0], [0, 0, 10]]\nrings = [{ at = 0, size = [4, 4] }, { at = 1, size = [0, 0] }]\ncolor = \"#222222\"\n"
        let s = try scene(member: with(mark + lock))
        func shape(_ id: String) throws -> Int {
            guard case .shape(let n)? = s.named["it/" + id] else { throw LivenError("no `\(id)`") }
            return n
        }
        let tube = try shape("tube"), patch = try shape("patch"), dot = try shape("dot"), hair = try shape("hair")
        XCTAssertEqual(s.formPlaces[dot]?.over, patch)
        XCTAssertEqual(s.formPlaces[hair]?.root, patch)
        XCTAssertEqual(s.formPlane(dot), tube)
        XCTAssertEqual(s.formPlane(hair), tube)
        // The lock starts 4.25 px out of the tube's front, at the patch's surface, and runs 10 px on.
        let axis = try XCTUnwrap(s.rootedMeshes[hair]?.loft.spec.axis)
        XCTAssertEqual(axis[0].z, 20 + 4 + SurfaceArt.lift, accuracy: 0.05)
        XCTAssertEqual(axis[1].z, 30 + 4 + SurfaceArt.lift, accuracy: 0.05)
        // The art is drawn over the patch, nearer than it, and stands off the tube by the patch's height.
        let lens = s.formLens(at: 0)
        let (own, _) = try XCTUnwrap(s.framePose(s.actors[dot], 0)), (under, _) = try XCTUnwrap(s.framePose(s.actors[patch], 0))
        let drawn = try XCTUnwrap(s.formDrawn(dot, own, at: 0, lens: lens)), shell = try XCTUnwrap(s.formDrawn(patch, under, at: 0, lens: lens))
        XCTAssertLessThan(drawn.near, shell.near)
        let positions = try XCTUnwrap(drawn.surface).mesh.positions
        XCTAssertGreaterThan(positions.count, 3)
        for p in positions { XCTAssertEqual(Double(hypot(p.x, p.z)), 20 + 4 + 2 * SurfaceArt.lift, accuracy: 0.03) }
    }

    /// A shell, the mesh it lies on and a mark over that mesh are one group under a camera: all on the host's plane.
    func testAShellIsOnItsHostsPlane() throws {
        let mark = "\n[[shape]]\nin = \"body\"\nid = \"dot\"\nkind = \"disc\"\nover = \"tube\"\naddress = [0.8, 0]\nat = [0, 0]\nsize = [6, 6]\ncolor = \"#000000\"\n"
        let s = try scene(member: with(mark))
        func shape(_ id: String) throws -> Int {
            guard case .shape(let n)? = s.named["it/" + id] else { throw LivenError("no `\(id)`") }
            return n
        }
        let tube = try shape("tube"), patch = try shape("patch"), dot = try shape("dot")
        XCTAssertEqual(s.formPlaces[patch]?.root, tube)
        XCTAssertNil(s.formPlaces[patch]?.over, "a shell is a mesh, not a mark")
        XCTAssertEqual(s.formPlane(patch), tube)
        XCTAssertEqual(s.formPlane(dot), tube)
        XCTAssertEqual(s.formPlane(tube), tube)
        // It is drawn where its host is, and nearer.
        let lens = s.formLens(at: 0)
        let (hostPose, _) = try XCTUnwrap(s.framePose(s.actors[tube], 0)), (own, _) = try XCTUnwrap(s.framePose(s.actors[patch], 0))
        let under = try XCTUnwrap(s.formDrawn(tube, hostPose, at: 0, lens: lens)), drawn = try XCTUnwrap(s.formDrawn(patch, own, at: 0, lens: lens))
        XCTAssertEqual(drawn.solid?.matrix, under.solid?.matrix)
        XCTAssertLessThan(drawn.near, under.near)
        XCTAssertEqual(drawn.surface?.art, false)
    }
}
