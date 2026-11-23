import XCTest
@testable import LivenKit

/// `opacity` at rest on a shape or a group, and as a move's target: it multiplies every alpha the acts give, a
/// group's reaching its children, and a move's holds until another move names one.
final class OpacityTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private func scene(_ text: String) throws -> Drawing {
        try loadDrawing(text: "size = [400, 300]\n" + text, at: package.appendingPathComponent("Examples/hello.toml"))
    }

    private func bytes(_ d: Drawing, at t: Double = 0) throws -> Data {
        try XCTUnwrap(try d.image(at: t, panels: []).dataProvider?.data as Data?)
    }

    /// One pixel's red, green and blue at `t`, read from the middle of the frame.
    private func pixel(_ d: Drawing, at t: Double = 0, x: Int = 200, y: Int = 150) throws -> [Int] {
        let image = try d.image(at: t, panels: [])
        let w = image.width, h = image.height
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = try XCTUnwrap(CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        let scale = w / 400
        let i = ((y * scale) * w + x * scale) * 4
        return [Int(data[i]), Int(data[i + 1]), Int(data[i + 2])]
    }

    private func rect(_ keys: String = "") -> String {
        "\n[[shape]]\nkind = \"rect\"\nradius = 0\ncolor = \"#000000\"\nshadow = false\nat = [200, 150]\nsize = [200, 100]\n\(keys)"
    }

    /// Black at `share` of full strength over the ground, channel by channel.
    private func assertShare(_ px: [Int], _ ground: [Int], _ share: Double, accuracy: Double = 1, _ line: UInt = #line) {
        for c in 0..<3 {
            XCTAssertEqual(Double(px[c]), Double(ground[c]) * (1 - share), accuracy: accuracy, "channel \(c)", line: line)
        }
    }

    func testARestingOpacityDrawsTheShapeThatMuchOverTheGround() throws {
        let ground = try pixel(try scene(""))
        assertShare(try pixel(try scene(rect("opacity = 0.4\n"))), ground, 0.4)
    }

    func testOpacityOneIsTheSamePictureAsNone() throws {
        XCTAssertEqual(try bytes(try scene(rect())), try bytes(try scene(rect("opacity = 1\n"))))
        let group = "[group.card]\nat = [0, 0]\n"
        XCTAssertEqual(try bytes(try scene(group + rect("in = \"card\"\n"))), try bytes(try scene(group + "opacity = 1\n" + rect("in = \"card\"\n"))))
    }

    func testAGroupsOpacityMultipliesItsChildrens() throws {
        let ground = try pixel(try scene(""))
        let text = "[group.card]\nat = [0, 0]\nopacity = 0.5\n" + rect("in = \"card\"\nopacity = 0.5\n")
        assertShare(try pixel(try scene(text)), ground, 0.25)
    }

    func testAMoveArrivesAtAnOpacityAndHoldsIt() throws {
        let ground = try pixel(try scene(""))
        let d = try scene("end = 5\n" + rect("move = [{ at = 1, dur = 1, opacity = 0 }, { at = 3, dur = 0.5, to = [210, 150] }]\n"))
        assertShare(try pixel(d, at: 0.99), ground, 1)
        assertShare(try pixel(d, at: 1.5), ground, 0.5, accuracy: 3)
        XCTAssertEqual(try pixel(d, at: 2.5), ground)
        // A later move that names no opacity leaves it where the first put it.
        XCTAssertEqual(try pixel(d, at: 3.25), ground)
        XCTAssertEqual(try pixel(d, at: 4), ground)
    }

    func testARestingOpacityIsWhereAMoveStartsFrom() throws {
        let ground = try pixel(try scene(""))
        let d = try scene("end = 3\n" + rect("opacity = 0\nmove = { at = 1, dur = 1, opacity = 1 }\n"))
        XCTAssertEqual(try pixel(d, at: 0.5), ground)
        assertShare(try pixel(d, at: 2.5), ground, 1)
    }

    func testOpacityOutsideZeroToOneIsRefused() throws {
        XCTAssertThrowsError(try scene(rect("opacity = 1.5\n"))) { e in
            XCTAssertTrue("\(e)".contains("opacity` is from 0 (not there) to 1 (as painted)"), "\(e)")
        }
        XCTAssertThrowsError(try scene("[group.card]\nat = [0, 0]\nopacity = -0.1\n")) { e in
            XCTAssertTrue("\(e)".contains("group.card.opacity"), "\(e)")
        }
        XCTAssertThrowsError(try scene(rect("move = { at = 1, opacity = 2 }\n"))) { e in
            XCTAssertTrue("\(e)".contains("move.opacity"), "\(e)")
        }
    }

    func testFadeBesideOpacityOnOneMoveIsRefused() throws {
        XCTAssertThrowsError(try scene(rect("move = { at = 1, fade = 0.5, opacity = 0.5 }\n"))) { e in
            XCTAssertTrue("\(e)".contains("fade` beside `opacity`: a move fades out to nothing or arrives at an opacity, not both"), "\(e)")
        }
    }
}
