import XCTest
@testable import LivenKit

/// A color's deeper tones by one rule in OKLab: a role's named shade exactly, the rule near it for any other color,
/// and Bingo's `shade` scaled by the light's amount.
final class ShadeTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-shade-\(UUID().uuidString)")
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

    let disc = "[[shape]]\nkind = \"disc\"\nat = [100, 100]\nsize = 40\n"

    func neomod() throws -> Style { try scene("size = [200, 200]\n[style]\nname = \"neomod\"\n" + disc).env.style }

    /// Neomod's roles that have a `-shade` of its own palette.
    func shaded(_ style: Style) -> [String] {
        style.palette.keys.filter { $0.hasSuffix("-shade") }.map { String($0.dropLast(6)) }.filter { style.palette[$0] != nil }.sorted()
    }

    func testANamedRoleIsItsShadeExactly() throws {
        let style = try neomod()
        let roles = shaded(style)
        XCTAssertGreaterThanOrEqual(roles.count, 17)
        for role in roles {
            let named = try style.hex("\(role)-shade")
            XCTAssertEqual(try Shade.of(role, depth: 1, style: style), named, role)
            // The role's hex finds the first role of that hex, by name, with a shade: its own unless another sorts first.
            let hex = try style.hex(role)
            let first = roles.first { (try? style.hex($0))?.lowercased().prefix(7) == hex.lowercased().prefix(7) }!
            XCTAssertEqual(try Shade.of(hex, depth: 1, style: style), try style.hex("\(first)-shade"), role)
        }
        XCTAssertEqual(try Shade.of("#e2262c", depth: 1, style: style), try style.hex("red-shade"))
        // `white` is `cream`'s hex and has no shade of its own.
        XCTAssertEqual(try style.hex("white"), try style.hex("cream"))
        XCTAssertEqual(try Shade.of("white", depth: 1, style: style), try style.hex("cream-shade"))
    }

    func testTheRuleAloneLandsNearEachNamedShade() throws {
        let style = try neomod()
        for role in shaded(style) {
            let (rgb, _) = try XCTUnwrap(Shade.parse(try style.hex(role)))
            let blue = Int((rgb.z * 255).rounded())
            let nudged = Shade.write(SIMD3(rgb.x, rgb.y, Double(blue == 255 ? 254 : blue + 1) / 255), alpha: nil)
            XCTAssertNil(try Shade.named(nudged, hex: nudged, style: style), role)
            let ruled = try Shade.of(nudged, depth: 1, style: style)
            let d = try XCTUnwrap(Shade.distance(ruled, try style.hex("\(role)-shade")))
            XCTAssertLessThanOrEqual(d, 0.045, "\(role): \(ruled)")
        }
    }

    func testTheThirdToneDepthZeroAndAlpha() throws {
        let style = try neomod()
        XCTAssertLessThanOrEqual(try XCTUnwrap(Shade.distance(try Shade.of("cream", depth: 1.25, style: style), "#b3ab93")), 0.01)
        XCTAssertLessThanOrEqual(try XCTUnwrap(Shade.distance(try Shade.of("cream", depth: 2.4, style: style), "#857e69")), 0.01)
        XCTAssertEqual(try Shade.of("#e0b07a", depth: 0, style: style), "#e0b07a")
        XCTAssertEqual(try Shade.of("cream", depth: 0, style: style), try style.hex("cream"))
        XCTAssertTrue(try Shade.of("#e0b07a80", depth: 1, style: style).hasSuffix("80"))
        XCTAssertEqual(try Shade.of("#e0b07a80", depth: 1, style: style).count, 9)
        XCTAssertNoThrow(try Shade.of("red", depth: 11, style: style), "a mesh's twelfth tone")
        XCTAssertThrowsError(try Shade.of("red", depth: 11.5, style: style))
        XCTAssertThrowsError(try Shade.of("red", depth: -1, style: style))
    }

    func value(_ formula: String, in s: Scene) throws -> Bingo.Value { try Bingo.evaluate("= " + formula, in: s.scope) }

    func testBingoShadeIsScaledByTheLightsAmount() throws {
        let lit = try scene("size = [200, 200]\n[style]\nname = \"neomod\"\n[light]\nsky = \"#b9dfea\"\namount = 0.5\n" + disc)
        XCTAssertEqual(try value("shade('red')", in: lit), .word(try Shade.of("red", depth: 0.5, style: lit.env.style)))
        XCTAssertEqual(try value("shade('red', 2)", in: lit), .word(try Shade.of("red", depth: 1, style: lit.env.style)))
        let panel = try scene("size = [200, 200]\n[style]\nname = \"neomod\"\n" + disc)
        XCTAssertEqual(try value("shade('red')", in: panel), .word(try panel.env.style.hex("red-shade")))
        XCTAssertEqual(try value("shade('#e0b07a', 0)", in: panel), .word("#e0b07a"))
    }

    func testBingoShadeRefusals() throws {
        let s = try scene("size = [200, 200]\n[style]\nname = \"neomod\"\n" + disc)
        for (formula, says) in [("shade(3)", "takes a color"), ("shade('red', 12)", "from 0 to 11"),
                                ("shade('nope')", "neither a color"), ("shade('#12', 1)", "no hex color"),
                                ("shade('red', 'deep')", "its depth is")] {
            XCTAssertThrowsError(try value(formula, in: s), formula) { e in
                XCTAssertTrue("\(e)".contains(says), "\(formula): \(e)")
            }
        }
        // With no style a role is refused and hex is read.
        let bare = Bingo.Scope()
        XCTAssertThrowsError(try Bingo.evaluate("= shade('red')", in: bare)) { e in XCTAssertTrue("\(e)".contains("no"), "\(e)") }
        XCTAssertNoThrow(try Bingo.evaluate("= shade('#e0b07a')", in: bare))
    }

    func testShadeGivesAWordInAnIf() throws {
        let s = try scene("size = [200, 200]\n[style]\nname = \"neomod\"\n" + disc)
        XCTAssertEqual(try value("if 1 > 0 then shade('red') else 'blue'", in: s), .word(try s.env.style.hex("red-shade")))
    }
}
