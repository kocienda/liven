import XCTest
@testable import LivenKit

/// `echo`: a shape's or a group's earlier selves drawn behind it, each the thing whole as it stood at its moment,
/// the farthest faintest; and what it refuses.
final class EchoTests: XCTestCase {
    let url = URL(fileURLWithPath: "/tmp/echo-scene.toml")

    func scene(_ text: String) throws -> Scene {
        guard let s = try loadDrawing(text: "size = [1080, 1080]\nfps = 30\nend = 1\n" + text, at: url) as? Scene else { throw LivenError("not a scene") }
        return s
    }

    func refusal(_ text: String) -> String {
        do { _ = try scene(text); return "" } catch { return "\(error)" }
    }

    /// The frame at `t` with no ground, read as premultiplied RGBA: a pixel's red, green, blue and alpha.
    func pixels(_ s: Scene, _ t: Double) throws -> (Double, Double) -> (r: Int, g: Int, b: Int, a: Int) {
        let image = try s.image(at: t, scale: 1, ground: false)
        let w = image.width, h = image.height
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = try XCTUnwrap(CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        return { x, y in
            let i = (Int(y.rounded()) * w + Int(x.rounded())) * 4
            return (Int(data[i]), Int(data[i + 1]), Int(data[i + 2]), Int(data[i + 3]))
        }
    }

    /// A blue disc 60 across moving right at 1000 px/s from `[100, 540]` over the first 0.8 s, with `keys`.
    func mover(_ keys: String) -> String {
        "\n[[shape]]\nkind = \"disc\"\nid = \"mover\"\ncolor = \"#0000ff\"\nshadow = false\nat = [100, 540]\nsize = 60\nmove = { at = 0, dur = 0.8, to = [900, 540], ease = \"linear\" }\n\(keys)\n"
    }

    func testCopiesStandWhereTheThingWasAndFadeWithDistance() throws {
        let s = try scene(mover("echo = { count = 4, gap = 0.1 }"))
        let px = try pixels(s, 0.6)
        let now = px(700, 540)
        XCTAssertEqual(now.b, 255, "the disc itself at full strength")
        XCTAssertEqual(now.a, 255)
        for j in 1...4 {
            let x = 700 - 100 * Double(j)
            let want = Double(5 - j) / 5 * 255
            XCTAssertEqual(Double(px(x, 540).a), want, accuracy: 2, "copy \(j) at \(x)")
            XCTAssertEqual(px(x, 540).r, 0)
        }
        XCTAssertEqual(px(200, 540).a, 0, "no fifth copy")
    }

    func testWithoutFadeTheCopiesAreAtTheThingsOwnStrength() throws {
        let px = try pixels(try scene(mover("echo = { count = 4, gap = 0.1, fade = false }")), 0.6)
        for j in 1...4 { XCTAssertEqual(px(700 - 100 * Double(j), 540).a, 255, "copy \(j)") }
    }

    func testAGroupsCopiesAreDrawnBeforeAnyOfItsShapes() throws {
        // `a` (red) first, `b` (blue) 100 to its right; the group's copy one gap back puts `b`'s copy where `a`
        // stands now, which `a` covers only when every copy is drawn before the group's first shape.
        let group = "\n[group.pair]\nat = [200, 540]\nmove = { at = 0, dur = 0.8, to = [1000, 540], ease = \"linear\" }\necho = { count = 1, gap = 0.1 }\n"
        let rect = { (id: String, color: String, x: Int) in
            "\n[[shape]]\nkind = \"rect\"\nid = \"\(id)\"\nin = \"pair\"\nradius = 0\nshadow = false\ncolor = \"\(color)\"\nat = [\(x), 0]\nsize = [60, 60]\n"
        }
        let s = try scene(group + rect("a", "#ff0000", 0) + rect("b", "#0000ff", 100))
        XCTAssertEqual(s.echoStarts[0], [0])
        let px = try pixels(s, 0.5)
        let a = px(700, 540)
        XCTAssertEqual(a.r, 255); XCTAssertEqual(a.b, 0); XCTAssertEqual(a.a, 255)
        let aCopy = px(600, 540)
        XCTAssertEqual(aCopy.r, 255 / 2, accuracy: 2, "`a`'s copy, at half strength")
        XCTAssertEqual(aCopy.b, 0)
        XCTAssertEqual(px(800, 540).b, 255, "`b` itself")
    }

    func testASimulatedThingsCopiesStandWhereTheBakeHadIt() throws {
        let s = try scene("\n[[shape]]\nkind = \"disc\"\nid = \"ball\"\ncolor = \"#0000ff\"\nshadow = false\nat = [540, 100]\nsize = 40\nphysics = { gravity = [0, 2000] }\necho = { count = 2, gap = 0.15, fade = false }\n")
        let i = try XCTUnwrap(s.actors[0].simulation)
        let px = try pixels(s, 0.6)
        for j in 1...2 {
            let p = try XCTUnwrap(s.simulatedPlace(i, at: 0.6 - 0.15 * Double(j)))
            XCTAssertEqual(px(p.x, p.y).a, 255, "copy \(j) at \(p)")
        }
        let now = try XCTUnwrap(s.simulatedPlace(i, at: 0.6))
        XCTAssertEqual(px(now.x, now.y).a, 255)
        XCTAssertEqual(px(540, 100).a, 0, "nothing where it started")
    }

    func testAHiddenThingDrawsNoCopies() throws {
        let px = try pixels(try scene(mover("hide = true\necho = { count = 4, gap = 0.1 }")), 0.6)
        for x in stride(from: 100.0, through: 900, by: 50) { XCTAssertEqual(px(x, 540).a, 0, "at \(x)") }
    }

    func testEachCopyIsClippedAsItStoodThen() throws {
        // A hidden window 100 wide rides with the disc, so a copy is inside the window only as the window stood at
        // the copy's moment.
        let window = "\n[[shape]]\nkind = \"rect\"\nid = \"window\"\nhide = true\nradius = 0\nat = [100, 540]\nsize = [100, 100]\nmove = { at = 0, dur = 0.8, to = [900, 540], ease = \"linear\" }\n"
        let px = try pixels(try scene(window + mover("clip = \"window\"\necho = { count = 2, gap = 0.1, fade = false }")), 0.6)
        XCTAssertEqual(px(700, 540).a, 255)
        XCTAssertEqual(px(600, 540).a, 255, "copy 1 inside the window as it stood at 0.5 s")
        XCTAssertEqual(px(500, 540).a, 255, "copy 2 inside the window as it stood at 0.4 s")
    }

    func testABadEchoIsRefused() {
        XCTAssertTrue(refusal(mover("echo = 3")).contains("`shape[0].echo` is 3: it is a table, as `echo = { count = 6, gap = 0.04 }`"), refusal(mover("echo = 3")))
        XCTAssertTrue(refusal(mover("echo = { count = 0 }")).contains("`shape[0].echo.count` is a whole number from 1 to 32"))
        XCTAssertTrue(refusal(mover("echo = { count = 40 }")).contains("`shape[0].echo.count` is a whole number from 1 to 32"))
        XCTAssertTrue(refusal(mover("echo = { gap = 0 }")).contains("`shape[0].echo.gap` is a number of seconds above 0"))
        XCTAssertTrue(refusal(mover("echo = { size = 2 }")).contains("`shape[0].echo.size` is not a key here"), refusal(mover("echo = { size = 2 }")))
    }
}
