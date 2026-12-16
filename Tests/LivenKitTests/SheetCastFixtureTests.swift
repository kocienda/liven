import XCTest
import CoreGraphics
import simd
import LivenEngine
@testable import LivenKit

/// The cast sheet, `Fixtures/sheet-cast/`: a mesh of rings in space set down whole on two balls that cross and a bar
/// down their fronts, held by numbers. The sheet is read from the loft the scene made, its grid as cast, and its
/// pictures by their pixels.
final class SheetCastFixtureTests: XCTestCase {
    static let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/sheet-cast")
    static let around = 64, stations = 21
    /// The last ring cast whole: the cast eases over the four rings past it to the last, which stands as written.
    static let whole = 16

    nonisolated(unsafe) static var loaded: [String: Scene] = [:]
    static func scene(_ movie: String) throws -> Scene {
        if let s = loaded[movie] { return s }
        guard let s = try loadDrawing(scene: folder.appendingPathComponent("\(movie).liven")) as? Scene else { throw LivenError("not a scene") }
        loaded[movie] = s
        return s
    }

    /// One use of the member: its meshes by `id`.
    struct Use {
        let s: Scene
        let name: String

        func index(_ id: String) throws -> Int {
            guard case .shape(let n)? = s.named["\(name)/\(id)"] else { throw LivenError("no shape `\(name)/\(id)`") }
            return n
        }

        /// A mesh as the scene made it, or for one that grows from nothing and waits for nothing, as it was read.
        func rooted(_ id: String) throws -> Scene.Rooted {
            let n = try index(id)
            if let made = s.rootedMeshes[n] { return made }
            let mesh = try XCTUnwrap(s.actors[n].shape as? MeshShape, id)
            return Scene.Rooted(loft: try XCTUnwrap(mesh.loft, id), mesh: mesh.mesh)
        }
        func loft(_ id: String) throws -> Loft { try rooted(id).loft }

        /// The sheet's grid as the scene lofted it, row by row.
        func grid() throws -> [SIMD3<Double>] { try XCTUnwrap(try loft("sheet").spec.free, name).points.points }

        /// What the sheet is cast onto, each with where its part stands in the sheet's.
        func sources() throws -> [(rooted: Scene.Rooted, at: SIMD3<Double>)] {
            [(try rooted("high"), SIMD3(0, 30, 0)), (try rooted("low"), SIMD3(0, -30, 0)), (try rooted("rod"), SIMD3(0, 0, 48))]
        }
    }

    static func use(_ movie: String, _ name: String) throws -> Use { Use(s: try scene(movie), name: name) }

    /// The sheet as written: a tube round the y axis, 104 out across and 92 front to back.
    static func written(_ r: Int, _ c: Int) -> SIMD3<Double> {
        let round = 2 * Double.pi * Double(c) / Double(around)
        return SIMD3(104 * sin(round), 132 * Double(r) / Double(stations - 1) - 66, 92 * cos(round))
    }

    /// How far a point stands from a loft's smooth surface: from the nearest vertex of its mesh, stepped onto the
    /// surface by its own ways there.
    static func distance(_ p: SIMD3<Double>, to rooted: Scene.Rooted) -> Double {
        var best = 0, least = Float.infinity
        let q = SIMD3<Float>(p)
        for (i, v) in rooted.mesh.positions.enumerated() {
            let d = simd_distance_squared(v, q)
            if d < least { (best, least) = (i, d) }
        }
        let start = SurfaceAddress(Double(rooted.mesh.addresses[best].x), Double(rooted.mesh.addresses[best].y))
        var at = rooted.loft.nearestAddress(to: p, from: start)
        at = rooted.loft.nearestAddress(to: p, from: at)
        return simd_distance(p, rooted.loft.point(at: at).vector)
    }

    /// How far each point of a use's sheet stands off the nearest of what it is cast onto.
    static func clearances(_ use: Use) throws -> [Double] {
        let sources = try use.sources()
        return try use.grid().map { p in sources.map { distance(p - $0.at, to: $0.rooted) }.min()! }
    }

    static func address(_ a: SIMD2<Float>) -> SurfaceAddress { SurfaceAddress(Double(a.x), Double(a.y)) }

    // MARK: Where the sheet stands

    /// With no bridge every point cast whole stands its depth off the outermost of the two balls and the bar, within
    /// a twentieth of a px, and no point of the sheet stands nearer: at 4 px, at 9, and cast to its last ring.
    func testEachCastPointStandsItsDepthOffItsCover() throws {
        for (name, depth, last) in [("plain", 4.0, Self.whole), ("deep", 9.0, Self.whole), ("whole", 4.0, Self.stations - 1)] {
            let use = try Self.use("measures", name)
            let off = try Self.clearances(use)
            XCTAssertEqual(off.count, Self.around * Self.stations)
            for (i, d) in off.enumerated() {
                let here = "\(name): ring \(i / Self.around), point \(i % Self.around)"
                if i / Self.around <= last { XCTAssertEqual(d, depth, accuracy: 0.05, here) } else { XCTAssertGreaterThan(d, depth - 0.05, here) }
            }
            // It was written well clear of all three, and a ring of it lies on each: the bar's at its front.
            let grid = try use.grid(), sources = try use.sources()
            XCTAssertGreaterThan(simd_length(Self.written(5, 0)) - simd_length(grid[5 * Self.around]), 15, name)
            XCTAssertEqual(Self.distance(grid[5 * Self.around] - sources[2].at, to: sources[2].rooted), depth, accuracy: 0.05, "\(name): on the bar")
            XCTAssertEqual(Self.distance(grid[5 * Self.around + 32] - sources[1].at, to: sources[1].rooted), depth, accuracy: 0.05, "\(name): on the lower ball")
            XCTAssertEqual(Self.distance(grid[15 * Self.around + 32] - sources[0].at, to: sources[0].rooted), depth, accuracy: 0.05, "\(name): on the upper ball")
        }
    }

    /// The bridge spans the crease: in the plane the balls cross in, away from the bar, the sheet with no bridge
    /// stands its depth off both balls at once, and the bridged sheet stands well off both; nowhere does the bridge
    /// bring a point nearer than its depth, and on a ball's open side it moves nothing.
    func testTheBridgeSpansTheCrease() throws {
        let plain = try Self.use("measures", "plain"), bridged = try Self.use("measures", "bridged")
        let (a, b) = (try plain.grid(), try bridged.grid()), sources = try plain.sources()
        let crease = 10 * Self.around
        XCTAssertEqual(a[crease].y, 0, accuracy: 1e-9)
        for c in 16 ... 48 {
            for ball in 0 ... 1 {
                XCTAssertEqual(Self.distance(a[crease + c] - sources[ball].at, to: sources[ball].rooted), 4, accuracy: 0.05, "point \(c), in the crease")
                XCTAssertGreaterThan(Self.distance(b[crease + c] - sources[ball].at, to: sources[ball].rooted), 5, "point \(c), over the crease")
            }
        }
        for (i, d) in try Self.clearances(bridged).enumerated() { XCTAssertGreaterThan(d, 4 - 0.05, "ring \(i / Self.around), point \(i % Self.around)") }
        // At the back of the lower ball's widest ring there is no hollow within the ball's reach.
        for c in 24 ... 40 { XCTAssertLessThan(simd_distance(a[5 * Self.around + c], b[5 * Self.around + c]), 0.1, "point \(c)") }
        XCTAssertEqual((bridged.s.actors[try bridged.index("sheet")].shape as? MeshShape)?.free?.cast?.measures.bridge, 12)
    }

    /// The pinned border: the last ring is where it was written, and the rings the cast eases over stand between.
    func testThePinnedBorderIsWhereItWasWritten() throws {
        let use = try Self.use("measures", "plain"), grid = try use.grid()
        let span = try XCTUnwrap((use.s.actors[try use.index("sheet")].shape as? MeshShape)?.free?.cast?.measures.span)
        XCTAssertEqual(span, SheetCast.Span(rows: 0 ... 20, column: 0, columns: Self.around, rowReach: SIMD2(0, 4)))
        for c in 0 ..< Self.around {
            XCTAssertLessThan(simd_distance(grid[20 * Self.around + c], Self.written(20, c)), 1e-9, "point \(c)")
            var out = simd_length(SIMD2(grid[Self.whole * Self.around + c].x, grid[Self.whole * Self.around + c].z))
            for r in Self.whole + 1 ... 20 {
                let p = grid[r * Self.around + c], far = simd_length(SIMD2(p.x, p.z))
                XCTAssertGreaterThan(far, out, "ring \(r), point \(c) stands farther out than the ring before")
                XCTAssertEqual(p.y, Self.written(r, c).y, accuracy: 1e-9)
                out = far
            }
        }
        // With no ring pinned the last ring is cast as the rest are.
        let whole = try Self.use("measures", "whole").grid()
        XCTAssertGreaterThan(simd_distance(whole[20 * Self.around], Self.written(20, 0)), 40)
    }

    /// An offset is added after the cast, along the way the cast sheet faces: nothing at the first ring, and at the
    /// last ring cast whole its share of 6 px.
    func testAnOffsetIsAddedAlongTheWayTheSheetFaces() throws {
        let off = try Self.clearances(try Self.use("measures", "puffed"))
        for c in 0 ..< Self.around { XCTAssertEqual(off[c], 4, accuracy: 0.05, "point \(c) of the first ring") }
        // At the back of the upper ball, where the sheet faces straight out of the ball.
        let share = 6 * Double(15) / Double(Self.stations - 1)
        for c in 28 ... 36 { XCTAssertEqual(off[15 * Self.around + c], 4 + share, accuracy: 0.2, "point \(c) of ring 15") }
    }

    // MARK: Nothing shows through it

    static let views = (0 ..< 8).map { "h\($0 * 45)" }
    /// The scale the pictures are drawn at.
    static let scale = 2.0

    /// Whether a pixel shows what the sheet covers. The balls and the bar are green and nothing else of the member or
    /// the ground is: in the sheet's color in any tone, its inside and the ground, red or blue stands over green.
    static func showsSource(_ r: UInt8, _ g: UInt8, _ b: UInt8) -> Bool { Int(g) - max(Int(r), Int(b)) > 30 }

    /// For each of a scene's sixteen views, upper row then lower: the pixels whose centers lie inside the sheet's
    /// outline as the picture shows it, the cells between its rings cast whole that face the viewer, and how many of them
    /// show a ball or the bar.
    static func sourceSeen(_ s: Scene) throws -> [(view: String, inside: Int, source: Int)] {
        let bitmap = try LookBitmap(try s.image(at: 0, scale: scale, ground: true))
        let lens = s.formLens(at: 0)
        var out: [(String, Int, Int)] = []
        for name in views + views.map({ "low-\($0)" }) {
            let use = Use(s: s, name: name), n = try use.index("sheet")
            let (pose, _) = try XCTUnwrap(s.framePose(s.actors[n], 0))
            let solid = try XCTUnwrap(try XCTUnwrap(s.formDrawn(n, pose, at: 0, lens: lens)).solid)
            let grid = try use.grid()
            // Each point in the world, z toward the viewer, and on the picture.
            let world = grid.map { solid.moved(Point3($0.x, $0.y, $0.z)).vector }
            let seen = try world.map { p -> SIMD2<Double> in
                let at = try XCTUnwrap(lens.seen(Point3(p.x, p.y, p.z))).point
                return SIMD2(at.x * scale, at.y * scale)
            }
            var marked = Set<Int>()
            // From its second ring on: a pixel on the first ring's own line is part what lies past the sheet's end.
            for r in 1 ..< whole {
                for c in 0 ..< around {
                    let i = [r * around + c, r * around + (c + 1) % around, (r + 1) * around + (c + 1) % around, (r + 1) * around + c]
                    // The way round crossed with the way along faces out of the sheet.
                    guard simd_cross(world[i[1]] - world[i[0]], world[i[3]] - world[i[0]]).z > 0 else { continue }
                    let q = i.map { seen[$0] }
                    let low = q.reduce(q[0]) { simd_min($0, $1) }, high = q.reduce(q[0]) { simd_max($0, $1) }
                    guard Int(low.y) <= Int(high.y), Int(low.x) <= Int(high.x) else { continue }
                    for y in max(0, Int(low.y)) ... min(bitmap.height - 1, Int(high.y)) {
                        for x in max(0, Int(low.x)) ... min(bitmap.width - 1, Int(high.x)) {
                            let p = SIMD2(Double(x) + 0.5, Double(y) + 0.5)
                            var within = false
                            for k in 0 ..< 4 {
                                let a = q[k], b = q[(k + 1) % 4]
                                if (a.y > p.y) != (b.y > p.y), p.x < a.x + (p.y - a.y) / (b.y - a.y) * (b.x - a.x) { within.toggle() }
                            }
                            if within { marked.insert(y * bitmap.width + x) }
                        }
                    }
                }
            }
            let source = marked.filter { showsSource(bitmap.bytes[$0 * 4], bitmap.bytes[$0 * 4 + 1], bitmap.bytes[$0 * 4 + 2]) }.count
            out.append((name, marked.count, source))
        }
        return out
    }

    /// From eight headings, level and from below, no pixel inside the sheet's outline shows a ball or the bar.
    func testNothingShowsThroughTheSheet() throws {
        let seen = try Self.sourceSeen(try Self.scene("sheet"))
        XCTAssertEqual(seen.count, 16)
        for view in seen {
            XCTAssertGreaterThan(view.inside, 8000, "\(view.view): the sheet's outline is counted")
            XCTAssertEqual(view.source, 0, "\(view.view): px of what it covers inside the sheet's outline, of \(view.inside)")
        }
        // What it covers is in the picture, past the sheet's ends, and is told by its color.
        let bitmap = try LookBitmap(try Self.scene("sheet").image(at: 0, scale: 1, ground: true))
        let green = stride(from: 0, to: bitmap.bytes.count, by: 4).filter { Self.showsSource(bitmap.bytes[$0], bitmap.bytes[$0 + 1], bitmap.bytes[$0 + 2]) }.count
        XCTAssertGreaterThan(green, 5000)
    }

    /// The count can fail: with the sheet no depth off them, the balls and the bar show through it.
    func testWithNoDepthWhatItCoversShowsThrough() throws {
        let url = Self.folder.appendingPathComponent("sheet.liven")
        let text = try String(contentsOf: url, encoding: .utf8).replacingOccurrences(of: "size = 150", with: "size = 150\nwith = { depth = 0, bridge = 0 }")
        let s = try XCTUnwrap(try loadDrawing(text: text, at: url) as? Scene)
        let seen = try Self.sourceSeen(s)
        XCTAssertGreaterThan(seen.filter { $0.source > 200 }.count, 8, "\(seen)")
    }

    /// The balls and the bar alone: with `skin = 0` the sheet is left out and none of its color is drawn.
    func testWithNoSkinTheBallsAndTheBarStandAlone() throws {
        let s = try Self.scene("bare")
        XCTAssertTrue(s.castSources.isEmpty)
        XCTAssertNil(s.named["h0/sheet"].flatMap { thing -> Int? in if case .shape(let n) = thing, s.rootedMeshes[n] != nil { return n } else { return nil } })
        let bitmap = try LookBitmap(try s.image(at: 0, scale: 1, ground: true))
        var green = 0, skin = 0
        for i in stride(from: 0, to: bitmap.bytes.count, by: 4) {
            let (r, g, b) = (bitmap.bytes[i], bitmap.bytes[i + 1], bitmap.bytes[i + 2])
            if Self.showsSource(r, g, b) { green += 1 }
            if r > 150, r > g, g > b { skin += 1 }
        }
        XCTAssertGreaterThan(green, 20_000)
        XCTAssertEqual(skin, 0)
    }

    // MARK: Its borders

    /// The sheet's `rim` is in its mesh: under each end ring a wall 2 px deep, hung from the ring's own vertices where
    /// the cast put them, its feet a tone and more deeper by `hollow`.
    func testEachFreeBorderHasItsWall() throws {
        let sheet = try Self.use("measures", "plain").rooted("sheet")
        let mesh = sheet.mesh, sunk = try XCTUnwrap(mesh.sunk)
        for (end, share) in [("first", Float(0)), ("last", Float(1))] {
            let edge = mesh.positions.indices.filter { mesh.addresses[$0].x == share }
            let feet = edge.filter { sunk[$0] > 1.5 }
            XCTAssertGreaterThanOrEqual(feet.count, Self.around, "\(end): a foot a column")
            for i in feet {
                XCTAssertEqual(sunk[i], 2, accuracy: 1e-3, "\(end): a foot is its rim over its hollow past its top's 1")
                let at = Self.address(mesh.addresses[i])
                let under = sheet.loft.ringedPosition(at: at) - 2 * sheet.loft.ringedNormal(at: at)
                XCTAssertLessThan(simd_distance(SIMD3<Double>(mesh.positions[i]), under), 1e-3, "\(end): 2 px under its edge")
            }
        }
        XCTAssertEqual(sheet.loft.spec.free?.rim, 2)
        // The first ring's wall hangs where the cast set the ring down, on the lower ball's cover, not where it was written.
        let first = mesh.positions.indices.filter { mesh.addresses[$0].x == 0 && sunk[$0] > 1.5 }
        for i in first { XCTAssertLessThan(simd_length(SIMD3<Double>(mesh.positions[i]) - SIMD3(0, -30, 0)), 54, "vertex \(i)") }
    }

    // MARK: What lies on it

    /// The relief stands its rise, 2 px, off the surface the cast rings give at its address.
    func testAReliefStandsItsRiseOffTheSheet() throws {
        let sheet = try Self.use("extras", "left").loft("sheet")
        XCTAssertEqual(sheet.spec.reliefs.count, 1)
        XCTAssertEqual(sheet.spec.carried.count, 1)
        let at = SurfaceAddress(0.3, 90)
        let out = sheet.point(at: at).vector - sheet.ringedPosition(at: at)
        XCTAssertEqual(simd_dot(out, sheet.ringedNormal(at: at)), 2, accuracy: 1e-6)
        XCTAssertEqual(simd_length(out), 2, accuracy: 1e-6)
        XCTAssertTrue(try Self.use("measures", "bridged").loft("sheet").spec.reliefs.isEmpty, "left out with no extras")
        // What lies on it moves no point of its grid.
        XCTAssertEqual(try Self.use("extras", "left").grid(), try Self.use("measures", "bridged").grid())
    }

    /// The mark's art stands a quarter px off the sheet where it is laid.
    func testAMarkLiesOnTheSheet() throws {
        let use = try Self.use("extras", "right")
        let n = try use.index("sheet"), dot = try use.index("dot")
        let address = try XCTUnwrap(use.s.formPlaces[dot]?.address)
        let drawn = try XCTUnwrap(use.s.markDrawn(dot, over: n, side: nil, address: address, at: 0, lens: use.s.formLens(at: 0)))
        let art = try XCTUnwrap(drawn.surface).mesh
        let loft = try XCTUnwrap(XCTUnwrap(use.s.sized(n, step: try XCTUnwrap(drawn.surface).step)).loft)
        XCTAssertGreaterThan(art.positions.count, 8)
        for (i, p) in art.positions.enumerated() {
            let (point, normal) = loft.pointAndNormal(at: Self.address(art.addresses[i]))
            XCTAssertEqual(simd_dot(SIMD3<Double>(p) - point, normal), 0.25, accuracy: 0.02, "corner \(i)")
        }
    }

    /// The lock grows from the sheet at its address, along the sheet's normal there, and the patch stands on the
    /// sheet with its skirt reaching just inside it.
    func testALockAndAShellStandOnTheSheet() throws {
        let use = try Self.use("extras", "left")
        let sheet = try use.loft("sheet"), tuft = try use.loft("tuft")
        let at = SurfaceAddress(0.5, 120)
        func middle(_ along: Double) -> SIMD3<Double> {
            (tuft.point(at: SurfaceAddress(along, 0)).vector + tuft.point(at: SurfaceAddress(along, 180)).vector) / 2
        }
        XCTAssertLessThan(simd_distance(middle(0), sheet.point(at: at).vector), 1e-6, "the lock's foot is on the sheet")
        XCTAssertLessThan(simd_distance(tuft.point(at: SurfaceAddress(1, 0)).vector, sheet.point(at: at).vector + 8 * sheet.normal(at: at).vector), 1e-6)
        // Its foot is over the crease, on the bridge: off both balls by more than the sheet's depth.
        for ball in try use.sources().prefix(2) { XCTAssertGreaterThan(Self.distance(middle(0) - ball.at, to: ball.rooted), 5) }

        let patch = try use.rooted("patch")
        let shell = try XCTUnwrap(patch.shell)
        func height(_ i: Int) -> Double {
            let (point, normal) = patch.loft.pointAndNormal(at: Self.address(shell.mesh.addresses[i]))
            return simd_dot(SIMD3<Double>(shell.mesh.positions[i]) - point, normal)
        }
        XCTAssertGreaterThan(shell.topCount, 8)
        XCTAssertEqual((0 ..< shell.topCount).map(height).max()!, 1.75, accuracy: 0.02, "its rise and art's lift at its middle")
        let feet = (shell.topCount ..< shell.mesh.positions.count).map(height).filter { $0 < 0 }
        XCTAssertGreaterThan(feet.count, 8)
        for h in feet { XCTAssertEqual(h, -0.5, accuracy: 0.02, "a skirt's foot stands just inside the sheet") }
    }

    /// The flap carries its strip of the sheet: turned 20 degrees, the vertices well inside the region stand where
    /// the flap's place from rest puts them, and those outside it stand where they stood.
    func testTheFlapCarriesItsRegion() throws {
        let open = try Self.use("extras", "open"), rest = try Self.use("extras", "left")
        func flap(_ use: Use) throws -> (Transform3, SurfaceBones?) {
            let n = try use.index("sheet"), place = try XCTUnwrap(use.s.formPlaces[n])
            let rig = try XCTUnwrap(use.s.useRigs[place.use]), pose = try XCTUnwrap(use.s.skeleton(of: place.use, at: 0))
            let core = try XCTUnwrap(rig.names.firstIndex(of: "core")), flap = try XCTUnwrap(rig.names.firstIndex(of: "flap"))
            return (try XCTUnwrap(pose.worlds[core].inverse) * pose.worlds[flap], Scene.surfaceBones(try use.rooted("sheet"), pose: pose))
        }
        let (turned, bones) = try flap(open), (still, _) = try flap(rest)
        let place = turned * (try XCTUnwrap(still.inverse))
        let carried = try XCTUnwrap(bones, "the sheet is carried")
        let mesh = try open.rooted("sheet").mesh, shares = try XCTUnwrap(mesh.carried)
        XCTAssertEqual(try open.loft("sheet").spec, try rest.loft("sheet").spec, "the pose casts and lofts nothing again")
        var whole = 0, none = 0, farthest = 0.0
        for i in mesh.positions.indices {
            let p = Point3(Double(mesh.positions[i].x), Double(mesh.positions[i].y), Double(mesh.positions[i].z))
            let w = (0 ..< CarriedShare.most).reduce(0.0) { $0 + Double(shares[i].share[$1]) }
            let now = carried.carried(p, along: Double(mesh.addresses[i].x), shares: shares[i])
            if w > 1 - 1e-6 {
                whole += 1
                XCTAssertLessThan(now.distance(to: place.moved(p)), 1e-3, "vertex \(i) goes with the flap")
                farthest = max(farthest, now.distance(to: p))
            } else if w == 0 {
                none += 1
                XCTAssertLessThan(now.distance(to: p), 1e-9, "vertex \(i) stays")
            }
        }
        XCTAssertGreaterThan(whole, 3)
        XCTAssertGreaterThan(none, 1000)
        XCTAssertGreaterThan(farthest, 5, "the flap has turned")
        XCTAssertNoThrow(try open.s.image(at: 0, scale: 1, ground: true))
    }

    // MARK: Cost and kept work

    /// Loading the sheet's sixteen views, one cast and one bridge shared by sixteen uses, holds a processor-time
    /// bound several times what it takes: 0.15 s cold by `liven timing --load`.
    func testTheFixtureLoadsInBoundedTime() throws {
        let (s, seconds) = try cpuSeconds { try loadDrawing(scene: Self.folder.appendingPathComponent("sheet.liven")) }
        XCTAssertNotNil(s as? Scene)
        XCTAssertLessThan(seconds, 3, "loading the cast sheet costs \(seconds) s of processor time")
    }

    /// A load that takes what the load before it kept makes the sheet a cold load makes, moved and at other measures.
    func testAWarmLoadEqualsAColdOne() throws {
        let url = Self.folder.appendingPathComponent("extras.liven")
        let text = try String(contentsOf: url, encoding: .utf8)
        let memory = LoadMemory()
        _ = try loadDrawing(text: text, at: url, memory: memory)
        for (was, now) in [("at = [190, 190]", "at = [200, 180]"), ("with = { extras = 1 }", "with = { extras = 1, depth = 7, bridge = 5 }")] {
            let edited = text.replacingOccurrences(of: was, with: now)
            XCTAssertNotEqual(edited, text)
            let warm = try XCTUnwrap(try loadDrawing(text: edited, at: url, memory: memory) as? Scene)
            let cold = try XCTUnwrap(try loadDrawing(text: edited, at: url) as? Scene)
            for name in ["left", "right", "open"] {
                XCTAssertEqual(try Use(s: warm, name: name).loft("sheet").spec, try Use(s: cold, name: name).loft("sheet").spec, name)
            }
            let a = try XCTUnwrap(try warm.image(at: 0, panels: []).dataProvider?.data as Data?)
            let b = try XCTUnwrap(try cold.image(at: 0, panels: []).dataProvider?.data as Data?)
            XCTAssertEqual(a, b, now)
        }
    }
}
