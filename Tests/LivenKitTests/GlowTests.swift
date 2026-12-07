import CoreGraphics
import Foundation
@testable import LivenKit
import LivenEngine
import Metal
import XCTest

/// A shape's `glow`: its own coverage blurred about it in a color, drawn just under it as light. It is read with its
/// refusals, brightens the ground about the shape and nothing else, shows none at `frame.glow = 0`, and is light,
/// which the rule that a shadow darkens a place once does not count.
final class GlowTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    override func setUpWithError() throws {
        try XCTSkipIf(MTLCreateSystemDefaultDevice() == nil, "no Metal device")
    }

    func scene(_ text: String) throws -> Scene {
        try XCTUnwrap(try loadDrawing(text: text, at: package.appendingPathComponent("Examples/hello.toml")) as? Scene)
    }

    func refusal(_ text: String, file: StaticString = #filePath, line: UInt = #line) -> String {
        do {
            _ = try loadDrawing(text: text, at: package.appendingPathComponent("Examples/hello.toml"))
            XCTFail("the movie was read", file: file, line: line)
            return ""
        } catch {
            return "\(error)"
        }
    }

    func pixel(_ b: LookBitmap, _ x: Int, _ y: Int) -> [Int] {
        let i = (y * b.width + x) * 4
        return b.bytes[i ..< i + 3].map(Int.init)
    }

    func picture(_ s: Scene, at t: Double = 0) throws -> LookBitmap {
        try LookBitmap(try s.image(at: t, scale: 1, ground: true))
    }

    /// A white disc 60 px across at the middle of a dark ground, with `keys` on it.
    func lamp(_ keys: String = "") -> String {
        "size = [200, 200]\nend = 1\n[style]\nname = \"tug\"\n[style.ground]\ncolor = \"#202020\"\npattern = \"plain\"\n[style.shadow]\nalpha = 0\n\n"
            + "[[shape]]\nkind = \"disc\"\nid = \"bulb\"\ncolor = \"#ffffff\"\nat = [100, 100]\nsize = [60, 60]\n\(keys)\n"
    }

    let amber = "glow = { color = \"#ffcc00\", blur = 20 }"

    func testTheGlowIsRead() throws {
        let s = try scene(lamp("glow = { color = \"#ffcc00\", blur = 30, amount = 0.5 }"))
        let g = try XCTUnwrap(s.actors[0].glow)
        XCTAssertEqual(g.blur, 30)
        XCTAssertEqual(g.amount, 0.5)
        let plain = try scene(lamp(amber)).actors[0].glow
        XCTAssertEqual(plain?.amount, 1, "a glow's amount is 1 where none is written")
        XCTAssertNil(try scene(lamp()).actors[0].glow)
        XCTAssertTrue(ShapeKinds.listing.contains("glow = { color, blur, amount }"), "`liven shapes` says the glow")
    }

    func testWhatAGlowRefuses() {
        XCTAssertTrue(refusal(lamp("glow = \"amber\"")).contains("it is a table"))
        XCTAssertTrue(refusal(lamp("glow = { blur = 20 }")).contains("needs `color`"))
        XCTAssertTrue(refusal(lamp("glow = { color = \"#ffcc00\", blur = 0 }")).contains("px above 0"))
        XCTAssertTrue(refusal(lamp("glow = { color = \"#ffcc00\", amount = 2 }")).contains("from 0, none, to 1"))
        XCTAssertTrue(refusal(lamp("glow = { color = \"#ffcc00\", spread = 2 }")).contains("spread"))
        XCTAssertTrue(refusal(lamp("glow = { color = \"nowhere\" }")).contains("no color `nowhere`"))
        XCTAssertTrue(refusal(lamp("frame = { glow = \"= 0.5\" }")).contains("the shape gives none"))
        // A group, and a cast member's use, glow as no one shape does: refused.
        let group = lamp("in = \"room\"") + "[group.room]\nat = [0, 0]\nglow = { color = \"#ffcc00\" }\n"
        XCTAssertTrue(refusal(group).contains("a glow is one shape's"))
        let use = lamp() + "[[shape]]\ncast-member = \"lock\"\nat = [100, 100]\nsize = 80\nglow = { color = \"#ffcc00\" }\n"
        XCTAssertTrue(refusal(use).contains("a glow is one shape's"))
    }

    func testAGlowBrightensAboutTheShapeAndNothingElse() throws {
        let plain = try picture(try scene(lamp()))
        let lit = try picture(try scene(lamp(amber)))
        // 10 px outside the disc's edge: the ground, and with the glow the ground lit amber.
        XCTAssertEqual(pixel(plain, 100, 140), [32, 32, 32])
        let near = pixel(lit, 100, 140)
        XCTAssertGreaterThan(near[0], 45, "the glow lights the ground beside the disc: \(near)")
        XCTAssertGreaterThan(near[0], near[2] + 20, "in its own color: \(near)")
        // Brightest at the disc's edge, fading out across its blur.
        XCTAssertGreaterThan(pixel(lit, 100, 133)[0], near[0])
        XCTAssertGreaterThan(near[0], pixel(lit, 100, 155)[0])
        // The disc itself is painted over its glow, and the far corner is the ground.
        XCTAssertEqual(pixel(lit, 100, 100), [255, 255, 255])
        XCTAssertEqual(pixel(lit, 5, 5), [32, 32, 32])
        // Planned as an item of its own just under the disc's.
        let plan = try scene(lamp(amber)).plan(at: 0, scale: 1, ground: true)
        let sources = plan.items.map(\.source)
        let glow = try XCTUnwrap(sources.firstIndex(of: .glow(0)))
        XCTAssertEqual(sources[glow + 1], .shape(0))
        XCTAssertEqual(plan.items[glow].shadow?.light, true)
    }

    func testFrameGlowAtZeroIsNoGlow() throws {
        let none = try picture(try scene(lamp()))
        let off = try picture(try scene(lamp(amber + "\nframe = { glow = \"= 0\" }")))
        XCTAssertEqual(off.bytes, none.bytes)
        // And it moves the amount in each frame: half as much light at half the amount.
        let half = try picture(try scene(lamp(amber + "\nframe = { glow = \"= 0.5\" }")))
        let whole = try picture(try scene(lamp(amber)))
        XCTAssertLessThan(pixel(half, 100, 140)[0], pixel(whole, 100, 140)[0])
        XCTAssertGreaterThan(pixel(half, 100, 140)[0], 32)
    }

    func testAGlowFadesWithItsShape() throws {
        let whole = try picture(try scene(lamp(amber)))
        let faded = try picture(try scene(lamp(amber + "\nopacity = 0.3")))
        XCTAssertLessThan(pixel(faded, 100, 140)[0], pixel(whole, 100, 140)[0])
    }

    /// Two squares' shadows overlapping on the ground with a faint glow listed between them that reaches the overlap:
    /// the glow is light, so it does not let the second shadow darken the overlap again, hard or soft.
    func testAGlowLeavesTheShadowsRuleAlone() throws {
        for blur in [0.0, 4.0] {
            let text = "size = [200, 200]\n[style]\nname = \"tug\"\n[style.ground]\ncolor = \"#808080\"\npattern = \"plain\"\n"
                + "[style.shadow]\ndx = 30\ndy = -30\nblur = \(blur)\nalpha = 0.5\n\n"
                + "[[shape]]\nkind = \"rect\"\nradius = 0\ncolor = \"#ffffff\"\nat = [60, 60]\nsize = [40, 40]\n\n"
                + "[[shape]]\nkind = \"disc\"\ncolor = \"#808080\"\nshadow = false\nat = [180, 20]\nsize = [4, 4]\nglow = { color = \"#808080\", blur = 120, amount = 0.05 }\n\n"
                + "[[shape]]\nkind = \"rect\"\nradius = 0\ncolor = \"#ffffff\"\nat = [80, 60]\nsize = [40, 40]\n"
            let b = try picture(try scene(text))
            let overlap = pixel(b, 100, 95), alone = pixel(b, 120, 95)
            XCTAssertTrue(zip(overlap, alone).allSatisfy { abs($0 - $1) <= 4 }, "blur \(blur): the overlap is \(overlap), b's shadow alone \(alone)")
            XCTAssertLessThan(alone[0], 80, "blur \(blur): the shadow still darkens: \(alone)")
        }
    }

    func testUnderACameraAGlowDraws() throws {
        let s = try scene(lamp(amber) + "[camera]\n")
        XCTAssertTrue(try s.plan(at: 0, scale: 1, ground: true).deep)
        let b = try picture(s)
        XCTAssertGreaterThan(pixel(b, 100, 140)[0], 45)
        XCTAssertEqual(pixel(b, 100, 100), [255, 255, 255])
    }
}
