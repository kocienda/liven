import XCTest
@testable import LivenKit

/// A cast member drawn standing alone (`loadDrawing(castMember:)`) over `Examples/props/phone.toml`: it draws what a scene
/// holding one use of it draws, its shapes have the cast member file's own addresses, and a picture a cast member names is found
/// beside the cast member.
final class CastMemberDrawingTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var scratch: URL!

    var phone: URL { package.appendingPathComponent("Examples/props/phone.toml") }
    var chirp: URL { package.appendingPathComponent("Examples/chirp.toml") }

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-cast-member-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    /// A scene's text drawn as a file of `Examples/`, so its cast members are `Examples/props`.
    func scene(_ toml: String) throws -> Scene {
        let drawing = try loadDrawing(text: toml, at: package.appendingPathComponent("Examples/one-use.toml"))
        return try XCTUnwrap(drawing as? Scene)
    }

    func pixels(_ d: Drawing, at t: Double) throws -> Data {
        try XCTUnwrap(try d.image(at: t, panels: []).dataProvider?.data as Data?)
    }

    func write(_ text: String, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
    }

    /// A small PNG of one color.
    func writePicture(to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let ctx = try makeCanvas(8, 8)
        ctx.setFillColor(rgb("#ff0000"))
        ctx.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
        try writePNG(try XCTUnwrap(ctx.makeImage()), to: url)
    }

    // MARK: Alone

    func testAloneItIsOneUseOnAFrameFittedToItsShapes() throws {
        let d = try loadDrawing(castMember: phone)
        // The body is 340 × 680 about the origin; a tenth of the longer side is left round it.
        XCTAssertEqual(d.env.width, 476)
        XCTAssertEqual(d.env.height, 816)
        XCTAssertEqual(d.env.style.name, "tug")
        XCTAssertEqual(d.layout(at: 0).origin, SceneLayout.Origin(x: 238, y: 408, scale: 1, tilt: 0))
        // The stripes are the last to arrive, at `lit` + 0.3 for 0.3 × 1.2 s; then half a second.
        XCTAssertEqual(d.until, 0.3 + 0.36 + 0.5, accuracy: 1e-9)
        XCTAssertFalse(d.isStill)
        XCTAssertEqual(d.env.missingBeats, [])
        XCTAssertEqual(d.sources, [phone])

        let same = try scene("""
        size = [476, 816]
        end = \(d.until)

        [[shape]]
        cast-member = "phone"
        at = [238, 408]
        """)
        XCTAssertEqual(d.frames, same.frames)
        for t in [0, 0.2, 0.4, 0.6, d.until] {
            XCTAssertEqual(try pixels(d, at: t), try pixels(same, at: t), "t = \(t)")
        }
    }

    func testAloneInAPoseTheFrameIsFittedToThePose() throws {
        // A 200 × 20 body under a lid of the same size hinged at its right end, which `up` swings straight up.
        let url = scratch.appendingPathComponent("props/bin.toml")
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("""
        [group.lid]
        joint = [100, 0]

        [pose.up]
        lid = { tilt = 90 }

        [[shape]]
        kind = "rect"
        size = [200, 20]
        at = [0, 0]

        [[shape]]
        kind = "rect"
        size = [200, 20]
        at = [0, -10]
        in = "lid"
        """.utf8).write(to: url)
        // At rest the two span 200 × 30; standing up, the lid reaches 200 over the body and 20 past its end.
        let rest = try loadDrawing(castMember: url, pose: "rest")
        XCTAssertEqual([rest.env.width, rest.env.height], [280, 110])
        let up = try loadDrawing(castMember: url, pose: "up")
        XCTAssertEqual([up.env.width, up.env.height], [300, 290])
    }

    func testWithAndSizeReachTheCastMember() throws {
        // The water lit orange: the screen's middle, once it is lit, is the orange of the look.
        let orange = try loadDrawing(castMember: phone, with: ["water": "orange"])
        let image = try orange.image(at: orange.until, panels: [])
        let w = image.width, h = image.height
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = try XCTUnwrap(CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        // A quarter of the way down the screen, clear of the fish.
        let i = ((h * 3 / 10) * w + w / 2) * 4
        let want = try XCTUnwrap(orange.env.style.palette["orange"])
        XCTAssertEqual(String(format: "#%02x%02x%02x", data[i], data[i + 1], data[i + 2]), want.lowercased())
        // A name the cast member does not declare is refused as a scene's use refuses it.
        XCTAssertThrowsError(try loadDrawing(castMember: phone, with: ["nope": 1])) { error in
            XCTAssertEqual("\(error)", "`shape[0].with.nope` is not a param of the cast member `phone` (it has: fish, lit, water)")
        }
        // At a size, a cast member with a height is drawn that tall, on a frame fitted to it with room round it.
        let castMember = scratch.appendingPathComponent("props/bar.toml")
        try FileManager.default.createDirectory(at: castMember.deletingLastPathComponent(), withIntermediateDirectories: true)
        try "height = 240\n\n[[shape]]\nkind = \"rect\"\nat = [0, 0]\nsize = [120, 240]\nshadow = false\n".write(to: castMember, atomically: true, encoding: .utf8)
        let sized = try loadDrawing(castMember: castMember, size: 120)
        let outline = try XCTUnwrap(sized.layout(at: 0).items.compactMap(\.outline).first)
        XCTAssertEqual(outline.h, 120, accuracy: 0.5)
        XCTAssertEqual(sized.env.height, 200, "120 tall and 40 round it")
        XCTAssertEqual(try loadDrawing(castMember: castMember).env.height, 320, "240 tall and 40 round it")
    }

    func testEveryShapeHasItsAddressInTheCastMemberFile() throws {
        let d = try loadDrawing(castMember: phone)
        let layout = d.layout(at: d.until)
        let addresses = (0..<9).map { "shape[\($0)]" }
        XCTAssertEqual(layout.items.map { $0.address?.description }, addresses)
        XCTAssertEqual(layout.items.map(\.kind), [.shape("rect"), .shape("rect"), .shape("rect"), .shape("disc"), .shape("disc"), .shape("rect"), .shape("symbol"), .shape("rect"), .shape("rect")])
        // The file's shapes are in no group a file writes, and belong to no use.
        XCTAssertTrue(layout.items.allSatisfy { $0.parent == nil && $0.use == nil && $0.drawn })
        // The ring is at the cast member's origin, which stands at the frame's center; the earpiece 288 above it.
        XCTAssertEqual(layout.items[0].outline, SceneLayout.Outline(x: 238, y: 408, w: 340, h: 680, tilt: 0))
        XCTAssertEqual(layout.items[2].outline, SceneLayout.Outline(x: 238, y: 120, w: 70, h: 10, tilt: 0))
        XCTAssertEqual(layout.index(of: "shape[6]"), 6)

        let schedule = d.schedule
        XCTAssertEqual(schedule.length, d.until)
        XCTAssertEqual(schedule.items.map(\.address.description), addresses)
        XCTAssertTrue(schedule.items.allSatisfy { $0.parent == nil })
        // The water appears at `lit`, which is 0 by default; the fish 0.15 after.
        XCTAssertEqual(schedule.item(at: "shape[5]")?.acts.map(\.name), ["appear"])
        XCTAssertEqual(schedule.item(at: "shape[5]")?.acts.first?.start, 0)
        XCTAssertEqual(try XCTUnwrap(schedule.item(at: "shape[6]")?.acts.first?.start), 0.15, accuracy: 1e-9)
        XCTAssertEqual(schedule.item(at: "shape[0]")?.acts.count, 0)
    }

    func testAFormIsAddressedInItsTable() throws {
        let url = scratch.appendingPathComponent("props/my-badge.toml")
        try write("""
        lines = "scale"
        height = 240

        [[shape]]
        kind = "rect"
        at = [0, 0]
        size = [240, 240]

        [form.small]
        height = 48
        under = 80

        [[form.small.shape]]
        kind = "disc"
        at = [0, 0]
        size = [48, 48]

        [[form.small.shape]]
        kind = "rect"
        at = [0, 0]
        size = [20, 20]
        """, to: url)
        let small = try loadDrawing(castMember: url, size: 48).layout(at: 0)
        XCTAssertEqual(small.items.map { $0.address?.description }, ["form.small.shape[0]", "form.small.shape[1]"])
        XCTAssertEqual(small.items.map(\.kind), [.shape("disc"), .shape("rect")])
        // At its own size, the full form, addressed as the file's own shapes.
        let full = try loadDrawing(castMember: url).layout(at: 0)
        XCTAssertEqual(full.items.map { $0.address?.description }, ["shape[0]"])
        // A use at 96 is the full form at 0.4, and the fitted frame fits it drawn so.
        let scaled = try loadDrawing(castMember: url, size: 96)
        XCTAssertEqual(scaled.env.height, 96 + 2 * 40)
    }

    func testAScenesOwnLayoutIsMeasuredFromTheFrame() throws {
        let layout = try XCTUnwrap(try loadDrawing(scene: chirp) as? Scene).layout(at: 3)
        XCTAssertEqual(layout.origin, .frame)
        // In a scene the cast member's shapes are still its use's, with no address of their own.
        let use = try XCTUnwrap(layout.items.firstIndex { $0.kind == .castMember(group: "phone", castMember: "phone") })
        XCTAssertEqual(layout.items.filter { $0.use == use }.count, 9)
        XCTAssertTrue(layout.items.filter { $0.use == use }.allSatisfy { $0.address == nil })
    }

    // MARK: In a scene

    func testInASceneItTakesTheScenesLookSizeBeatsAndTheUsesParams() throws {
        let host = try XCTUnwrap(try loadDrawing(scene: chirp) as? Scene)
        let use = try XCTUnwrap(host.layout(at: 0).items.first { $0.kind == .castMember(group: "phone", castMember: "phone") }?.address)
        let d = try loadDrawing(castMember: phone, scene: chirp, use: use)
        XCTAssertEqual(d.env.width, 1920)
        XCTAssertEqual(d.env.height, 1080)
        XCTAssertEqual(d.until, 6.9)
        XCTAssertEqual(d.env.style.ground.pattern, "plain")
        XCTAssertEqual(d.layout(at: 0).origin, SceneLayout.Origin(x: 960, y: 540, scale: 1, tilt: 0))
        XCTAssertEqual(d.env.missingBeats, [])
        XCTAssertEqual(d.sources, [phone, chirp])
        // The use hands in `lit = "chirp"`, and the scene's `chirp` is 1.5 s.
        XCTAssertEqual(d.schedule.item(at: "shape[5]")?.acts.first?.start, 1.5)

        // With no use named it is the scene's first use of the cast member, which is the same one.
        let first = try loadDrawing(castMember: phone, scene: chirp)
        XCTAssertEqual(first.schedule.item(at: "shape[5]")?.acts.first?.start, 1.5)

        let same = try scene("""
        size = [1920, 1080]
        end = 6.9

        [style]
        name = "tug"

        [style.ground]
        pattern = "plain"

        [beats]
        chirp = 1.5

        [[shape]]
        cast-member = "phone"
        at = [960, 540]
        with = { lit = "chirp" }
        """)
        for t in [0, 1.4, 1.7, 1.9, 3] {
            XCTAssertEqual(try pixels(d, at: t), try pixels(same, at: t), "t = \(t)")
        }
    }

    func testAnAddressThatIsNoUseOfTheCastMemberIsRefused() throws {
        for address in ["shape[0]", "shape[999]", "group.cable"] as [SceneFile.Address] {
            XCTAssertThrowsError(try loadDrawing(castMember: phone, scene: chirp, use: address)) {
                XCTAssertTrue("\($0)".contains("is not a use of the cast member `phone`"), "\($0)")
            }
        }
    }

    // MARK: Text, beats and stills

    func testTextIsDrawnInThePlaceOfTheFileAndABeatNothingSuppliesReadsAsZero() throws {
        let text = try String(contentsOf: phone, encoding: .utf8) + """

        [[shape]]
        kind = "disc"
        color = "green"
        shadow = false
        at = [0, -200]
        size = 20
        appear = { at = "ring+0.2", dur = 0.3 }
        """
        let d = try loadDrawing(castMember: phone, text: text)
        XCTAssertEqual(d.layout(at: 0).items.count, 10)
        XCTAssertEqual(d.env.missingBeats, ["ring"])
        XCTAssertEqual(try XCTUnwrap(d.schedule.item(at: "shape[9]")?.acts.first?.start), 0.2, accuracy: 1e-9)
        // A scene is still refused for the same thing.
        XCTAssertThrowsError(try scene("""
        size = [200, 200]
        end = 1

        [[shape]]
        kind = "disc"
        color = "green"
        at = [100, 100]
        size = 20
        appear = { at = "ring+0.2" }
        """)) { XCTAssertTrue("\($0)".contains("names the beat `ring`"), "\($0)") }

        // In a scene that has the beat, it is the scene's.
        let host = scratch.appendingPathComponent("host.toml")
        try write("size = [400, 400]\nend = 3\n\n[beats]\nring = 1\n", to: host)
        let hosted = try loadDrawing(castMember: phone, text: text, scene: host)
        XCTAssertEqual(hosted.env.missingBeats, [])
        XCTAssertEqual(try XCTUnwrap(hosted.schedule.item(at: "shape[9]")?.acts.first?.start), 1.2, accuracy: 1e-9)
    }

    func testACastMemberInWhichNothingMovesIsOneFrameAndAnEmptyOneStillDraws() throws {
        let still = scratch.appendingPathComponent("props/tile.toml")
        try write("""
        [[shape]]
        kind = "rect"
        color = "blue"
        at = [30, 0]
        size = [100, 60]
        """, to: still)
        let d = try loadDrawing(castMember: still)
        XCTAssertTrue(d.isStill)
        XCTAssertEqual(d.frames, 1)
        // The box is centered in the frame, so the origin stands 30 to its left; the sides are even.
        XCTAssertEqual(d.env.width, 180)
        XCTAssertEqual(d.env.height, 140)
        XCTAssertEqual(d.layout(at: 0).origin, SceneLayout.Origin(x: 60, y: 70, scale: 1, tilt: 0))
        XCTAssertEqual(d.layout(at: 0).items[0].outline, SceneLayout.Outline(x: 90, y: 70, w: 100, h: 60, tilt: 0))

        let empty = scratch.appendingPathComponent("props/empty.toml")
        try write("[params]\nlit = 0\n", to: empty)
        let none = try loadDrawing(castMember: empty)
        XCTAssertEqual(none.layout(at: 0).items.count, 0)
        XCTAssertEqual(none.frames, 1)
        XCTAssertNoThrow(try none.image(at: 0, panels: []))
    }

    // MARK: Pictures

    func testAPictureACastMemberNamesIsReadFromTheCastMembersFolder() throws {
        let badge = """
        [[shape]]
        kind = "picture"
        path = "art/my-badge.png"
        shadow = false
        at = [0, 0]
        size = 80
        """
        let use = """
        size = [200, 200]

        [[shape]]
        cast-member = "my-badge"
        at = [100, 100]
        """

        // A cast members folder the caller gives, away from the scene: the picture is beside the cast member there.
        let library = scratch.appendingPathComponent("library/props")
        try write(badge, to: library.appendingPathComponent("my-badge.toml"))
        try writePicture(to: library.appendingPathComponent("art/my-badge.png"))
        let far = scratch.appendingPathComponent("scenes/far.toml")
        try write(use, to: far)
        let drawn = try loadDrawing(scene: far, props: library)
        XCTAssertEqual(drawn.sources.map(\.path), [far.path, library.appendingPathComponent("my-badge.toml").path, library.appendingPathComponent("art/my-badge.png").path])
        XCTAssertNoThrow(try drawn.image(at: 0, panels: []))

        // `props/` beside the scene: beside the cast member is `props/art`, not the scene's own `art`.
        let near = scratch.appendingPathComponent("near/scene.toml")
        try write(use, to: near)
        try write(badge, to: scratch.appendingPathComponent("near/props/my-badge.toml"))
        XCTAssertThrowsError(try loadDrawing(scene: near)) {
            XCTAssertTrue("\($0)".contains("near/props/art/my-badge.png"), "\($0)")
        }
        try writePicture(to: scratch.appendingPathComponent("near/props/art/my-badge.png"))
        XCTAssertNoThrow(try loadDrawing(scene: near))

        // The cast member alone finds it the same way.
        let alone = try loadDrawing(castMember: library.appendingPathComponent("my-badge.toml"))
        XCTAssertEqual(alone.sources.map(\.path), [library.appendingPathComponent("my-badge.toml").path, library.appendingPathComponent("art/my-badge.png").path])

        // A picture the scene itself names is still read from the scene's folder.
        let own = scratch.appendingPathComponent("near/own.toml")
        try write("size = [200, 200]\n\n[[shape]]\nkind = \"picture\"\npath = \"props/art/my-badge.png\"\nat = [100, 100]\nsize = 80\n", to: own)
        XCTAssertNoThrow(try loadDrawing(scene: own))
    }

    /// A cast member's note, its top-level `about`, is read as its note and changes nothing it draws, in a scene or alone;
    /// one that is not a string is refused.
    func testACastMemberWithAnAboutReadsAndDrawsAsBefore() throws {
        let text = try String(contentsOf: phone, encoding: .utf8)
        let noted = scratch.appendingPathComponent("props/phone.toml")
        try write("about = \"an original iPhone\"\n" + text, to: noted)
        XCTAssertEqual(try CastMemberFile(contentsOf: noted).about, "an original iPhone")
        XCTAssertNil(try CastMemberFile(contentsOf: phone).about)
        XCTAssertEqual(try CastMemberFile(contentsOf: noted).params, try CastMemberFile(contentsOf: phone).params)

        let use = try String(contentsOf: chirp, encoding: .utf8)
        try write(use, to: scratch.appendingPathComponent("chirp.toml"))
        let plain = try loadDrawing(scene: chirp)
        let withNote = try loadDrawing(scene: scratch.appendingPathComponent("chirp.toml"))
        for t in [0.0, 1.5, 3.0] { XCTAssertEqual(try pixels(withNote, at: t), try pixels(plain, at: t), "t = \(t)") }
        XCTAssertEqual(try pixels(try loadDrawing(castMember: noted), at: 1), try pixels(try loadDrawing(castMember: phone), at: 1))

        try write("about = 3\n" + text, to: noted)
        XCTAssertThrowsError(try CastMemberFile(contentsOf: noted))
        XCTAssertThrowsError(try loadDrawing(scene: scratch.appendingPathComponent("chirp.toml")))
    }

    func testACastMemberBesideASceneRunsOnItsUsesClock() throws {
        let castMember = scratch.appendingPathComponent("props/dot.toml")
        try write("[[shape]]\nkind = \"disc\"\ncolor = \"#0000ff\"\nsize = 10\nat = [0, 0]\nappear = { at = 0, dur = 0.25 }\n", to: castMember)
        let host = scratch.appendingPathComponent("host.liven")
        try write("size = [400, 400]\nfps = 30\nend = 3\n\n[[shape]]\ncast-member = \"dot\"\nat = [200, 200]\nclock = { start = 1 }\n", to: host)

        let beside = try loadDrawing(castMember: castMember, scene: host)
        XCTAssertEqual(try XCTUnwrap(beside.schedule.item(at: "shape[0]")?.acts.first).start, 1, accuracy: 1e-12)
        XCTAssertNil(beside.framePose(beside.actors[0], 0.5), "on the use's clock the disc has not appeared at 0.5")

        let alone = try loadDrawing(castMember: castMember)
        XCTAssertEqual(try XCTUnwrap(alone.schedule.item(at: "shape[0]")?.acts.first).start, 0, accuracy: 1e-12)
    }

    // MARK: Data

    func testInItsHostItReadsTheHostsDataAndAUseWithEachIsItsFirstCopy() throws {
        let board = scratch.appendingPathComponent("props/board.toml")
        try write("""
        [params]
        rows = [{ name = "Sample", score = 1 }]
        tag = "No."

        [[shape]]
        each = "$rows"
        kind = "text"
        color = "ink"
        at = [0, "= i * 10"]
        size = [40, 10]
        text = "$tag $name"

        """, to: board)
        let host = scratch.appendingPathComponent("host.liven")
        let data = """
        size = [200, 200]

        [data]
        none = []

        [[data.team]]
        name = "Ann"
        score = 40

        [[data.team]]
        name = "Raj"
        score = 12


        """
        func texts(_ s: Scene) -> [String] { s.actors.compactMap { ($0.shape as? Word)?.text } }
        // The use names the host's `team`, which the cast member drawn there resolves.
        try write(data + "[[shape]]\ncast-member = \"board\"\nat = [100, 100]\nwith = { rows = \"team\" }\n", to: host)
        XCTAssertEqual(texts(try loadDrawing(castMember: board, scene: host)), ["No. Ann", "No. Raj"])
        // A use with `each` over `team` is drawn as its first copy, its `with` filled with the first row.
        try write(data + "[[shape]]\ncast-member = \"board\"\neach = \"team\"\nat = [100, 100]\nwith = { tag = \"$name:\" }\n", to: host)
        XCTAssertEqual(texts(try loadDrawing(castMember: board, scene: host)), ["Ann: Sample"])
        // Over an empty list there is no first copy, so the cast member draws with its own defaults.
        try write(data + "[[shape]]\ncast-member = \"board\"\neach = \"none\"\nat = [100, 100]\nwith = { tag = \"$name:\" }\n", to: host)
        XCTAssertEqual(texts(try loadDrawing(castMember: board, scene: host)), ["No. Sample"])
    }
}
