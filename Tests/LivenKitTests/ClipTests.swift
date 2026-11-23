import XCTest
@testable import LivenKit

/// `clip`: a shape or a group drawn only inside another shape's outline as that shape stands in each frame, so the
/// mask's own acts animate it; a hidden mask that still clips; a group's clip over everything in it; and what it
/// refuses.
final class ClipTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var url: URL { package.appendingPathComponent("Examples/hello.toml") }

    private func scene(_ text: String) throws -> Drawing {
        try loadDrawing(text: "size = [400, 300]\nend = 5\n" + text, at: url)
    }

    /// One pixel's colour as hex at `t`.
    private func pixels(_ d: Drawing, _ t: Double) throws -> (Int, Int) -> String {
        let image = try d.image(at: t, panels: [])
        let w = image.width, h = image.height
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = try XCTUnwrap(CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        let scale = w / 400
        return { x, y in
            let i = ((y * scale) * w + x * scale) * 4
            return String(format: "#%02x%02x%02x", data[i], data[i + 1], data[i + 2])
        }
    }

    /// A red rect over the whole frame, with `keys`.
    private func cover(_ keys: String) -> String {
        "\n[[shape]]\nkind = \"rect\"\nradius = 0\ncolor = \"#ff0000\"\nat = [200, 150]\nsize = [400, 300]\nshadow = false\n\(keys)\n"
    }

    private let red = "#ff0000"

    func testAMovingRectIsAWipe() throws {
        // The mask, hidden, 200 wide from x 0 to 200, slides right by 200 over a second.
        let wipe = "\n[[shape]]\nkind = \"rect\"\nid = \"wipe\"\nradius = 0\nat = [100, 150]\nsize = [200, 300]\nhide = true\nmove = { at = 1, dur = 1, to = [300, 150], ease = \"linear\" }\n"
        let s = try scene(cover("clip = \"wipe\"") + wipe)
        let ground = try pixels(try scene(""), 0)
        let before = try pixels(s, 0.5)
        XCTAssertEqual(before(190, 150), red)
        XCTAssertEqual(before(210, 150), ground(210, 150))
        let middle = try pixels(s, 1.5)
        XCTAssertEqual(middle(90, 150), ground(90, 150))
        XCTAssertEqual(middle(110, 150), red)
        XCTAssertEqual(middle(290, 150), red)
        XCTAssertEqual(middle(310, 150), ground(310, 150))
        // The hidden mask draws nothing of its own: where it is and the cover is not, the ground.
        let after = try pixels(s, 3)
        XCTAssertEqual(after(190, 150), ground(190, 150))
        XCTAssertEqual(after(390, 150), red)
    }

    func testAGrowingDiscIsAnIris() throws {
        let iris = "\n[[shape]]\nkind = \"disc\"\nid = \"iris\"\nat = [200, 150]\nsize = 20\nhide = true\nmove = { at = 1, dur = 1, size = [300, 300] }\n"
        let s = try scene(cover("clip = \"iris\"") + iris)
        let ground = try pixels(try scene(""), 0)
        let shut = try pixels(s, 0.5)
        XCTAssertEqual(shut(200, 150), red)
        XCTAssertEqual(shut(240, 150), ground(240, 150))
        let open = try pixels(s, 3)
        XCTAssertEqual(open(320, 150), red)
        XCTAssertEqual(open(395, 295), ground(395, 295))
    }

    func testAMaskThatIsNotHiddenIsDrawnAsWell() throws {
        let mask = "\n[[shape]]\nkind = \"rect\"\nid = \"mask\"\nradius = 0\ncolor = \"#0000ff\"\nat = [300, 150]\nsize = [100, 100]\nshadow = false\n"
        let s = try scene(cover("clip = \"mask\"") + mask)
        let ground = try pixels(try scene(""), 0)
        let px = try pixels(s, 0)
        XCTAssertEqual(px(300, 150), "#0000ff")
        XCTAssertEqual(px(100, 150), ground(100, 150))
        // Drawn before the cover, the mask is under it, and the cover shows only over it.
        let under = try pixels(try scene(mask + cover("clip = \"mask\"")), 0)
        XCTAssertEqual(under(300, 150), red)
        XCTAssertEqual(under(100, 150), ground(100, 150))
    }

    func testAGroupsClipReachesEveryShapeInIt() throws {
        let text = """

            [group.outer]
            at = [0, 0]
            clip = "window"

            [group.inner]
            at = [0, 0]
            in = "outer"

            [[shape]]
            kind = "rect"
            id = "window"
            radius = 0
            at = [200, 150]
            size = [100, 100]
            hide = true

            [[shape]]
            kind = "rect"
            radius = 0
            color = "#ff0000"
            at = [150, 150]
            size = [200, 300]
            in = "outer"
            shadow = false

            [[shape]]
            kind = "rect"
            radius = 0
            color = "#00ff00"
            at = [300, 150]
            size = [200, 300]
            in = "inner"
            shadow = false

            """
        let s = try scene(text)
        let ground = try pixels(try scene(""), 0)
        let px = try pixels(s, 0)
        XCTAssertEqual(px(160, 150), red)
        XCTAssertEqual(px(60, 150), ground(60, 150))
        XCTAssertEqual(px(240, 150), "#00ff00")
        XCTAssertEqual(px(340, 150), ground(340, 150))
        XCTAssertEqual(px(240, 50), ground(240, 50))
    }

    func testAMaskNotInTheFrameLeavesNothingAndAShapeWithNoClipDrawsAsBefore() throws {
        let late = "\n[[shape]]\nkind = \"rect\"\nid = \"late\"\nat = [200, 150]\nsize = [100, 100]\nhide = true\nappear = { at = 2 }\n"
        let s = try scene(cover("clip = \"late\"") + late)
        let ground = try pixels(try scene(""), 0)
        XCTAssertEqual(try pixels(s, 1)(200, 150), ground(200, 150))
        XCTAssertEqual(try pixels(s, 3)(200, 150), red)
        let plain = try scene(cover(""))
        XCTAssertEqual(try plain.image(at: 0, panels: []).dataProvider?.data as Data?,
                       try scene(cover("") + "\n[[shape]]\nkind = \"rect\"\nid = \"unused\"\nat = [0, 0]\nsize = [1, 1]\nhide = true\n").image(at: 0, panels: []).dataProvider?.data as Data?)
    }

    func testWhatAClipRefuses() {
        func message(_ text: String) -> String {
            do { _ = try scene(text); return "" } catch { return "\(error)" }
        }
        XCTAssertEqual(message(cover("id = \"cover\"\nclip = \"nowhere\"")),
                       "`shape[0].clip` names `nowhere`, which no shape's `id` is (there are: cover)")
        XCTAssertEqual(message(cover("id = \"cover\"\nclip = \"cover\"")),
                       "`shape[0].clip` names this shape itself: a clip is another shape's outline")
        XCTAssertEqual(message(cover("clip = \"label\"") + "\n[[shape]]\nkind = \"symbol\"\nid = \"label\"\nname = \"star.fill\"\nat = [200, 150]\nsize = 40\n"),
                       "`shape[0].clip` names `label`, a `symbol`, which has no outline to clip to; a `path`, a `rect`, a `disc` and a `text` have one")
        XCTAssertEqual(message("\n[group.g]\nat = [0, 0]\nclip = \"nowhere\"\n"),
                       "`group.g.clip` names `nowhere`, which no shape's `id` is")
    }
}
