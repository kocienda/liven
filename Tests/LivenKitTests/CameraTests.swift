import XCTest
import LivenEngine
@testable import LivenKit

/// A movie's `[camera]` and a shot's `[shot.<name>.camera]`: read once as the light is, with their refusals, and
/// the picture planned through it. A bare `[camera]` sees the frame face on and draws the flat picture.
final class CameraTests: XCTestCase {
    var scratch: URL!
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-camera-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func scene(_ text: String) throws -> Scene {
        let at = scratch.appendingPathComponent("s-\(UUID().uuidString).liven")
        try Data(text.utf8).write(to: at)
        guard let s = try loadDrawing(scene: at) as? Scene else { throw LivenError("not a movie") }
        return s
    }

    func refusal(_ text: String) -> String {
        do { _ = try scene(text); return "" } catch { return "\(error)" }
    }

    func picture(_ s: Drawing, _ t: Double = 0) throws -> LookBitmap {
        try LookBitmap(try s.image(at: t, scale: 1, ground: true))
    }

    func pixel(_ b: LookBitmap, _ x: Int, _ y: Int) -> [UInt8] {
        let i = (y * b.width + x) * 4
        return Array(b.bytes[i..<i + 4])
    }

    func near(_ a: [UInt8], _ hex: String) -> Bool {
        guard let (rgb, _) = Shade.parse(hex) else { return false }
        let want = [rgb.x, rgb.y, rgb.z].map { Int(($0 * 255).rounded()) }
        return zip(a.prefix(3), want).allSatisfy { abs(Int($0) - $1) <= 3 }
    }

    /// A 400 by 400 movie in Neomod with one red square, 100 on a side, with no shadow, at the frame's middle.
    let square = """
    size = [400, 400]
    [style]
    name = "neomod"
    [[shape]]
    kind = "rect"
    id = "square"
    at = [200, 200]
    size = [100, 100]
    color = "red"
    shadow = false

    """

    func testABareCameraDrawsTheFlatPicture() throws {
        for (name, t, style, styles) in [("hello.toml", 2.6, "paper", "Looks/shorts"), ("neomod.liven", 2.0, nil, nil), ("chirp.toml", 2.5, nil, nil)] as [(String, Double, String?, String?)] {
            let url = package.appendingPathComponent("Examples/\(name)")
            let text = try String(contentsOf: url, encoding: .utf8)
            let folder = styles.map { package.appendingPathComponent($0) }
            let flat = try loadDrawing(text: text, at: url, style: style, styles: folder)
            let seen = try loadDrawing(text: text + "\n[camera]\n", at: url, style: style, styles: folder)
            XCTAssertNotNil((seen as? Scene)?.camera(at: t), "\(name) states a camera")
            XCTAssertNil((flat as? Scene)?.camera(at: t), "\(name) as written states none")
            let result = LookComparison.compare(try picture(flat, t), try picture(seen, t))
            XCTAssertTrue(result.passes, "\(name) under a bare camera: \(result)")
        }
    }

    func testTheDefaultsFillThePicture() throws {
        for (w, h) in [(1920.0, 1080.0), (1000.0, 1000.0), (1080.0, 1920.0)] {
            let s = try scene("size = [\(Int(w)), \(Int(h))]\n[camera]\n")
            let camera = try XCTUnwrap(s.camera(at: 0))
            let clip = camera.clip(aspect: w / h)
            // The frame's corners, as the world has them with y up, land on the picture's corners.
            for (x, y, cx, cy) in [(0.0, 0.0, -1.0, -1.0), (w, 0, 1, -1), (0, h, -1, 1), (w, h, 1, 1)] {
                let p = try XCTUnwrap(clip.applied(to: Point3(x, y, 0)))
                XCTAssertEqual(p.x, cx, accuracy: 1e-6, "\(Int(w)) × \(Int(h))")
                XCTAssertEqual(p.y, cy, accuracy: 1e-6, "\(Int(w)) × \(Int(h))")
            }
            XCTAssertEqual(camera.far / camera.near, SceneCamera.nearRatio, accuracy: 1e-6)
        }
    }

    func testRefusals() {
        let head = "size = [400, 400]\n"
        XCTAssertTrue(refusal(head + "camera = 3\n").contains("`camera` is a table: `[camera]`"))
        XCTAssertTrue(refusal(head + "[camera]\nzoom = 2\n").contains("`camera.zoom` is not a key here"))
        XCTAssertTrue(refusal(head + "[camera]\nat = [200, 200]\n").contains("`camera.at` is where the camera stands, three numbers in the world"))
        XCTAssertTrue(refusal(head + "[camera]\nlook = \"middle\"\n").contains("`camera.look` is the point the camera looks at, three numbers in the world"))
        XCTAssertTrue(refusal(head + "[camera]\nat = [200, 200, 0]\n").contains("`camera.at` is where `camera.look` is"))
        XCTAssertTrue(refusal(head + "[camera]\nlens = 0\n").contains("`camera.lens` is a focal length in millimeters"))
        XCTAssertTrue(refusal(head + "[camera]\nkind = \"fisheye\"\n").contains("`camera.kind` is \"fisheye\": a camera's kind is \"perspective\" or \"orthographic\""))
        XCTAssertTrue(refusal(head + "[camera]\nlens = \"= 20 + 15\"\n").contains("`camera.lens` is fixed where it is written, so it takes a value, not `=`"))
        XCTAssertTrue(refusal(head + "[camera]\nmove = { at = 1, to = \"= [0, 0, 900]\" }\n").contains("`camera.move.to` takes a value, not `=`"))
        XCTAssertTrue(refusal(head + "[camera]\nmove = { at = 1, dur = 2 }\n").contains("`camera.move` gives none of `to`, `look`, `lens`, `roll`, `view`, `aperture` and `focus`"))
        XCTAssertTrue(refusal(head + "[camera]\nmove = [{ at = 1, lens = 35 }, { at = 2, zoom = 3 }]\n").contains("`camera.move[1].zoom` is not a key here"))
        XCTAssertTrue(refusal(head + "[camera]\nmove = 4\n").contains("`camera.move` is a camera's move, one table or a list of them"))
        XCTAssertTrue(refusal(head + "[camera.frame]\nkind = \"= 1\"\n").contains("`camera.frame.kind` is not a key a camera's formula sets"))
        // What a move and a formula say is kept as written until it is read, and refuses nothing well formed.
        XCTAssertEqual(refusal(head + "[camera]\nmove = { at = 1, dur = 2, lens = 35 }\n"), "")
    }

    /// A camera nearer to what it looks at than a thousandth of a px draws nothing, so it is refused as one standing
    /// where it looks is; a thousandth away is kept.
    func testACameraNearerThanAThousandthToItsLookIsRefused() throws {
        let head = "size = [400, 400]\n"
        for kind in ["perspective", "orthographic"] {
            XCTAssertTrue(refusal(head + "[camera]\nkind = \"\(kind)\"\nat = [200, 200, 0.00001]\nlook = [200, 200, 0]\n").contains("`camera.at` is where `camera.look` is, or nearer to it than 0.001 px"))
            XCTAssertTrue(refusal(head + "[camera]\nkind = \"\(kind)\"\nat = [200, 200, 600]\nmove = { at = 0.5, to = [200, 200, 0.0001] }\nlook = [200, 200, 0]\n").contains("`camera` stands where it looks at "))
            XCTAssertEqual(refusal(head + "[camera]\nkind = \"\(kind)\"\nat = [200, 200, 0.002]\nlook = [200, 200, 0]\n"), "")
        }
    }

    /// A roll is one turn whatever it is written as: a huge roll draws as its remainder of 360, not as nothing.
    func testAHugeRollIsItsRemainder() throws {
        let roll = 1e308, rest = 1e308.truncatingRemainder(dividingBy: 360)
        let huge = try scene(square + "[camera]\nroll = \(roll)\n")
        let reduced = try scene(square + "[camera]\nroll = \(rest)\n")
        let a = try XCTUnwrap(huge.camera(at: 0)), b = try XCTUnwrap(reduced.camera(at: 0))
        XCTAssertEqual(a.roll, b.roll)
        XCTAssertTrue(a.roll.isFinite)
        XCTAssertEqual(try picture(huge).bytes, try picture(reduced).bytes)
        // And it draws something: the square at the middle is not the ground at the corner.
        let seen = try picture(huge)
        XCTAssertNotEqual(pixel(seen, 200, 200), pixel(seen, 5, 5))
    }

    /// The square's movie, four seconds at ten frames a second, with a camera 600 back from the frame's middle.
    var timed: String {
        "end = 4\nfps = 10\n" + square + "[camera]\nat = [200, 200, 600]\nlook = [200, 200, 0]\n"
    }

    func testAMoveEasesEachKeyItGives() throws {
        let s = try scene(timed + "move = { at = 1, dur = 2, ease = \"linear\", to = [400, 200, 600], lens = 100, roll = 90 }\n")
        func seen(_ t: Double) throws -> Camera { try XCTUnwrap(s.camera(at: t)) }
        // Before it and at its start the camera rests; half way each key it gives is half way; after it, arrived.
        for t in [0, 1.0] {
            XCTAssertEqual(try seen(t).eye, Point3(200, 200, 600))
            XCTAssertEqual(try seen(t).lens, Lens.perspective(focalLength: 50, aspect: 1))
            XCTAssertEqual(try seen(t).roll, 0)
        }
        XCTAssertEqual(try seen(2).eye.x, 300, accuracy: 1e-9)
        XCTAssertEqual(try seen(2).lens, Lens.perspective(focalLength: 75, aspect: 1))
        XCTAssertEqual(try seen(2).roll, .pi / 4, accuracy: 1e-9)
        for t in [3, 3.9] {
            XCTAssertEqual(try seen(t).eye, Point3(400, 200, 600))
            XCTAssertEqual(try seen(t).lens, Lens.perspective(focalLength: 100, aspect: 1))
            XCTAssertEqual(try seen(t).roll, .pi / 2, accuracy: 1e-9)
        }
        // A key the move does not give stays where it rests.
        for t in [0, 2, 3.5] { XCTAssertEqual(try seen(t).target, Point3(200, 200, 0)) }
        // A move with no `ease` goes by the curve a thing's move does, and a second move starts where the first left it.
        let two = try scene(timed + "move = [{ at = 0, dur = 1, to = [300, 200, 600] }, { at = 2, dur = 1, ease = \"linear\", to = [500, 200, 600] }]\n")
        XCTAssertEqual(try XCTUnwrap(two.camera(at: 0.5)).eye.x, 250, accuracy: 1e-9)
        XCTAssertLessThan(try XCTUnwrap(two.camera(at: 0.25)).eye.x, 225)
        XCTAssertEqual(try XCTUnwrap(two.camera(at: 2.5)).eye.x, 400, accuracy: 1e-9)
        // A time is seconds or a marker's name, and a move that brings the camera to where it looks is refused.
        let marked = try scene(timed.replacingOccurrences(of: "[camera]", with: "[beats]\ngo = 1.5\n[camera]") + "move = { at = \"go+0.5\", dur = 1, ease = \"linear\", lens = 100 }\n")
        XCTAssertEqual(try XCTUnwrap(marked.camera(at: 2.5)).lens, Lens.perspective(focalLength: 75, aspect: 1))
        XCTAssertTrue(refusal(timed + "move = { at = \"never\", lens = 35 }\n").contains("`camera.move.at` names the beat `never`"))
        XCTAssertTrue(refusal(timed + "move = { dur = 1, lens = 35 }\n").contains("`camera.move` gives no `at`"))
        XCTAssertTrue(refusal(timed + "move = [{ at = 0, lens = 35 }, { at = 1, to = [1, 2] }]\n").contains("`camera.move[1].to` is where the camera arrives, three numbers"))
        XCTAssertTrue(refusal(timed + "move = { at = 1, to = [200, 200, 0] }\n").contains("`camera` stands where it looks at"))
    }

    func testAFrameFormulaReadsTimeAndPose() throws {
        let s = try scene(timed + "[camera.frame]\nlook = \"= pose + [10 * t, 0, 0]\"\n")
        XCTAssertEqual(try XCTUnwrap(s.camera(at: 0)).target, Point3(200, 200, 0))
        XCTAssertEqual(try XCTUnwrap(s.camera(at: 2)).target, Point3(220, 200, 0))
        XCTAssertEqual(try XCTUnwrap(s.camera(at: 2)).eye, Point3(200, 200, 600))
        // `pose` is what the moves gave the key.
        let both = try scene(timed + "move = { at = 0, dur = 2, ease = \"linear\", lens = 100 }\n[camera.frame]\nlens = \"= pose + 5\"\n")
        XCTAssertEqual(try XCTUnwrap(both.camera(at: 1)).lens, Lens.perspective(focalLength: 80, aspect: 1))
        // A formula reads where a thing stands in the world, never its place on its own plane, which names the reader
        // to use; and it gives its key's kind of value.
        let reads = refusal(timed + "[camera.frame]\nlook = \"= at('square')\"\n")
        XCTAssertTrue(reads.contains("`camera.frame.look`") && reads.contains("a camera reads where a thing stands with `world('square')`"), reads)
        XCTAssertTrue(refusal(timed + "[camera.frame]\nlens = \"= [1, 2, 3]\"\n").contains("a camera's `lens` is a number"))
        XCTAssertTrue(refusal(timed + "[camera.frame]\nat = \"= 3\"\n").contains("a camera's `at` is a point in the world"))
        XCTAssertTrue(refusal(timed + "[camera.frame]\nlens = \"= 0 - 20\"\n").contains("a focal length is more than 0"))
        XCTAssertTrue(refusal(timed + "[camera.frame]\nlens = 35\n").contains("a value under `frame` is a formula"))
        // In a draw, a formula that gives no lens keeps what the moves gave.
        let late = try scene(timed + "[camera.frame]\nlens = \"= 50 - 20 * t\"\n")
        XCTAssertEqual(try XCTUnwrap(late.camera(at: 3)).lens, Lens.perspective(focalLength: 50, aspect: 1))
    }

    func testACameraMoveStirsThePicture() throws {
        let s = try scene(timed + "move = { at = 1, dur = 1, to = [300, 200, 600] }\n")
        let keys = s.frameKeys
        // The frames before the move share one picture, each frame of it is its own, and those after share another.
        XCTAssertEqual(Array(keys[0...9]), Array(repeating: 0, count: 10))
        XCTAssertEqual(Array(keys[10...20]), Array(10...20))
        XCTAssertEqual(Array(keys[21..<keys.count]), Array(repeating: 21, count: keys.count - 21))
        // A camera at rest stirs nothing, and one with a formula of the time stirs every frame.
        XCTAssertEqual(Set(try scene(timed).frameKeys), [0])
        let formula = try scene(timed + "[camera.frame]\nroll = \"= 10 * t\"\n")
        XCTAssertEqual(formula.frameKeys, Array(0..<formula.frames))
        XCTAssertEqual(Set(try scene(timed + "[camera.frame]\nroll = \"= pose + 10\"\n").frameKeys), [0])
    }

    func testAShotsCameraRunsOnTheShotsTime() throws {
        let head = """
        size = [400, 400]
        fps = 10
        [style]
        name = "neomod"
        [shots]
        shoot = "camera"
        [shot.one]
        kind = "graphic"
        length = 3
        [shot.two]
        kind = "graphic"
        length = 2
        [camera]
        at = [200, 200, 600]

        """
        let s = try scene(head + "[shot.two.camera]\nmove = { at = 0.5, dur = 1, ease = \"linear\", to = [300, 200, 600] }\n")
        // The shot starts at 3 s, so its move at 0.5 is a tenth under way at 3.6 s; the shot before it has none.
        XCTAssertEqual(try XCTUnwrap(s.camera(at: 3.6)).eye.x, 210, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(s.camera(at: 3.4)).eye.x, 200)
        XCTAssertEqual(try XCTUnwrap(s.camera(at: 0.6)).eye.x, 200)
        XCTAssertEqual(try XCTUnwrap(s.camera(at: 4.9)).eye.x, 300)
        // Its stir is the move's stretch in the movie's time.
        XCTAssertEqual(s.frameKeys[34], 31)
        XCTAssertEqual(Array(s.frameKeys[35...45]), Array(35...45))
        // The movie's moves run in each shot that takes them, from that shot's start, and a marker is the shot's own.
        let both = try scene(head + "move = { at = \"cut-1\", dur = 1, ease = \"linear\", to = [300, 200, 600] }\n")
        XCTAssertEqual(try XCTUnwrap(both.camera(at: 2.5)).eye.x, 250, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(both.camera(at: 3.5)).eye.x, 200)
        XCTAssertEqual(try XCTUnwrap(both.camera(at: 4.5)).eye.x, 250, accuracy: 1e-9)
        // A formula's time is the shot's too.
        let formula = try scene(head + "[shot.two.camera.frame]\nroll = \"= 10 * t\"\n")
        XCTAssertEqual(try XCTUnwrap(formula.camera(at: 4)).roll, 10 * .pi / 180, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(formula.camera(at: 2)).roll, 0)
        // The first shot's frames after its cut share one picture; every frame of the shot with the formula is its own.
        XCTAssertEqual(formula.frameKeys[29], 1)
        XCTAssertEqual(formula.frameKeys[35], 35)
    }

    func testAPosterOfPanelsIsRefusedUnderACamera() throws {
        let s = try scene(square + "[camera]\n")
        XCTAssertThrowsError(try s.image(at: 0, panels: [Panel(t: 0, scale: 0.5, from: 200, to: 100)])) { error in
            XCTAssertTrue("\(error)".contains("a poster of panels is flat"), "\(error)")
        }
    }

    let shots = """
    size = [400, 400]
    [style]
    name = "neomod"
    [shots]
    shoot = "camera"
    [shot.one]
    kind = "graphic"
    length = 1
    [shot.two]
    kind = "graphic"
    length = 1
    [shot.three]
    kind = "camera"
    length = 1

    """

    func testAShotsCameraLiesOverTheMovies() throws {
        let s = try scene(shots + "[camera]\nat = [200, 200, 900]\nlens = 35\n[shot.two.camera]\nlens = 85\n")
        // The movie's camera in a shot that states none; the shot's lens over the movie's place in one that does.
        let one = try XCTUnwrap(s.camera(at: 0.5)), two = try XCTUnwrap(s.camera(at: 1.5))
        XCTAssertEqual(one.eye, Point3(200, 200, 900))
        XCTAssertEqual(two.eye, Point3(200, 200, 900))
        XCTAssertEqual(one.lens, Lens.perspective(focalLength: 35, aspect: 1))
        XCTAssertEqual(two.lens, Lens.perspective(focalLength: 85, aspect: 1))
        // A shot a real camera films is flat, whatever the movie states.
        XCTAssertNil(s.camera(at: 2.5))
        XCTAssertTrue(s.summary.contains("camera: perspective, 35 mm, 1 shot has its own"), "\(s.summary)")
        // A shot's own camera with none of the movie's.
        let alone = try scene(shots + "[shot.one.camera]\nkind = \"orthographic\"\n")
        XCTAssertNotNil(alone.camera(at: 0.5))
        XCTAssertNil(alone.camera(at: 1.5))
        XCTAssertTrue(refusal(shots + "[shot.three.camera]\nlens = 35\n").contains("`shot.three.camera` is in a camera shot, which a real camera films: leave it out"))
        XCTAssertTrue(refusal(shots + "[shot.two.camera]\nzoom = 2\n").contains("`shot.two.camera.zoom` is not a key here"))
    }

    func testACameraSeesFromWhereItStands() throws {
        // The default camera stands 400 · 50 / 36 back; moved 200 right, still looking straight ahead, it sees the
        // square 200 px left of the middle, at its own size.
        let back = 400 * 50.0 / 36
        let s = try scene(square + "[camera]\nat = [400, 200, \(back)]\nlook = [400, 200, 0]\n")
        let p = try picture(s)
        let red = try s.env.style.hex("red"), ground = try s.env.style.hex(s.env.style.ground.color)
        XCTAssertTrue(near(pixel(p, 0, 200), red), "the square's middle is at the picture's left edge")
        XCTAssertTrue(near(pixel(p, 46, 200), red), "inside its right edge")
        XCTAssertTrue(near(pixel(p, 20, 154), red), "inside its top edge")
        XCTAssertTrue(near(pixel(p, 54, 200), ground), "past its right edge")
        XCTAssertTrue(near(pixel(p, 20, 146), ground), "above its top edge")
        XCTAssertTrue(near(pixel(p, 200, 200), ground), "nothing where it stands flat")
        // An orthographic camera in the same place sees the same picture of the picture plane.
        let flat = try picture(try scene(square + "[camera]\nat = [400, 200, \(back)]\nlook = [400, 200, 0]\nkind = \"orthographic\"\n"))
        XCTAssertTrue(LookComparison.compare(p, flat).passes)
    }

    func testTheGroundFillsThePictureUnderAnyCamera() throws {
        // Moved, turned, rolled and through a long lens, then a wide one from close by.
        for camera in ["at = [900, 520, 1400]\nlook = [150, 180, 0]\nroll = 30\nlens = 135\n",
                       "at = [200, 200, 300]\nlook = [200, 260, 0]\nlens = 18\nroll = -70\n",
                       "at = [-300, 200, 400]\nkind = \"orthographic\"\n"] {
            let s = try scene(square + "[camera]\n" + camera)
            let p = try picture(s)
            let ground = try s.env.style.hex(s.env.style.ground.color)
            for (x, y) in [(0, 0), (399, 0), (0, 399), (399, 399), (200, 2), (2, 200)] {
                XCTAssertTrue(near(pixel(p, x, y), ground), "\(camera): the ground at \(x), \(y) is \(pixel(p, x, y))")
            }
        }
        // And it hides nothing that stands in front of it: the square on the picture plane is painted over it.
        let s = try scene(square + "[camera]\nat = [200, 200, 300]\nroll = 45\nlens = 24\n")
        let p = try picture(s)
        XCTAssertTrue(near(pixel(p, 200, 200), try s.env.style.hex("red")))
        XCTAssertTrue(near(pixel(p, 3, 3), try s.env.style.hex(s.env.style.ground.color)))
    }

    func testLinesNarrowUnderACamera() throws {
        // A stroked square under a bare camera is planned with every line cut in its plane, at its flat width.
        let stroked = square.replacingOccurrences(of: "color = \"red\"", with: "stroke = \"red\"\nstroke_width = 8")
        let s = try scene(stroked + "[camera]\n")
        let plan = try s.plan(at: 0, scale: 1, ground: true)
        XCTAssertNotNil(plan.camera)
        var strokes = 0
        for item in plan.items {
            if case .shape = item.source { XCTAssertEqual(item.plane, Scene.picturePlane) }
            for op in item.ops {
                if case .stroke(_, let style, _, _, _) = op {
                    strokes += 1
                    XCTAssertTrue(style.narrows)
                }
            }
        }
        XCTAssertGreaterThan(strokes, 0)
        let flat = try scene(stroked)
        XCTAssertTrue(LookComparison.compare(try picture(flat), try picture(s)).passes)
    }
}
