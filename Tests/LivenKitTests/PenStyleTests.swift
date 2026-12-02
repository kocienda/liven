import Foundation
import XCTest
@testable import LivenKit

/// A style's `[pen]`: the paints a diagram or a chart is drawn in, `tug`'s in code and each carried look's in its own
/// `style.toml`, every color a role the look has.
final class PenStyleTests: XCTestCase {
    func style(_ text: String) throws -> Style { try Style(Table(try TOML.parse(text), path: "style")) }

    func message(_ body: () throws -> Void) -> String {
        do { try body(); return "" } catch { return "\(error)" }
    }

    func testTugsPenIsTheDefaultsAndEveryLookWithoutOneTakesThem() throws {
        XCTAssertEqual(try Style.load(name: "tug", dir: nil, overrides: [:]).pen, Style.Pen())
        XCTAssertEqual(try Style.load(name: "liven", dir: nil, overrides: [:]).pen, Style.Pen())
        let pen = Style.Pen()
        XCTAssertEqual(pen.band, "#24272d")
        XCTAssertEqual(pen.rule, "#3a3f47")
        XCTAssertNil(pen.core)
        XCTAssertNil(pen.outline)
        XCTAssertFalse(pen.edge)
        XCTAssertFalse(pen.shadow)
        XCTAssertEqual(pen.series, ["blue", "amber", "green", "pink", "teal", "violet", "orange", "red"])
    }

    func testNeomodsPenIsEnamelWithNoLineAndItsHardShadow() throws {
        let pen = try Style.load(name: "neomod", dir: nil, overrides: [:]).pen
        var expected = Style.Pen()
        expected.band = "hood"; expected.cell = "plate"; expected.chip = "cream"; expected.name = "letter"
        expected.sub = "steel"; expected.text = "black"; expected.cellSub = "steel-shade"; expected.rule = nil
        expected.connector = "cream"; expected.core = nil; expected.outline = nil; expected.edge = false; expected.shadow = true
        expected.good = "green"; expected.bad = "red"; expected.caution = "amber"; expected.outside = "navy"; expected.accent = "orange"
        expected.series = ["orange", "turquoise", "gold", "rose", "green", "blue", "red", "brass"]
        XCTAssertEqual(pen, expected)
    }

    func testTooledsPenIsCutHideWithItsLightEdgeAndTubes() throws {
        let pen = try Style.load(name: "tooled", dir: nil, overrides: [:]).pen
        var expected = Style.Pen()
        expected.band = "hide"; expected.cell = "cream"; expected.chip = "cream"; expected.name = "line"
        expected.sub = "walnut"; expected.text = "line"; expected.cellSub = "walnut"; expected.rule = "line"
        expected.connector = "line"; expected.core = "cream"; expected.outline = "line"; expected.edge = true; expected.shadow = false
        expected.good = "leaf"; expected.bad = "barn"; expected.caution = "sun"; expected.outside = "edge"; expected.accent = "cobalt"
        expected.series = ["cobalt", "barn", "sun", "leaf", "peony", "walnut", "cream", "hide"]
        XCTAssertEqual(pen, expected)
    }

    func testEveryColorOfEachBuiltInLooksPenResolves() throws {
        for name in Style.builtIn {
            let style = try Style.load(name: name, dir: nil, overrides: [:])
            XCTAssertEqual(style.pen.series.count, 8, name)
            for (key, role) in style.pen.roles {
                XCTAssertNoThrow(try style.hex(role), "\(name) pen.\(key) = \(role)")
            }
        }
    }

    func testABrokenPenIsRefusedNamingItsKey() {
        XCTAssertTrue(message { _ = try self.style("[pen]\nseries = [\"blue\"]\n") }.contains("`style.pen.series`"))
        XCTAssertTrue(message { _ = try self.style("[pen]\nseries = [1, 2, 3, 4, 5, 6, 7, 8]\n") }.contains("`style.pen.series`"))
        let band = message { _ = try self.style("[pen]\nband = \"nope\"\n") }
        XCTAssertTrue(band.contains("`style.pen.band` is `nope`"), band)
        XCTAssertTrue(message { _ = try self.style("[pen]\nseries = [\"blue\", \"amber\", \"green\", \"pink\", \"teal\", \"violet\", \"orange\", \"nope\"]\n") }
            .contains("`style.pen.series[7]` is `nope`"))
        XCTAssertTrue(message { _ = try self.style("[pen]\nwat = 1\n") }.contains("`style.pen.wat` is not a key here"))
        XCTAssertTrue(message { _ = try self.style("[pen]\nedge = \"yes\"\n") }.contains("`style.pen.edge`"))
    }

    func testAPenWritesNoneForAColorItDrawsNotAndHexForOneOutsideThePalette() throws {
        let pen = try style("[pen]\nrule = \"none\"\noutline = \"#102030\"\n").pen
        XCTAssertNil(pen.rule)
        XCTAssertEqual(pen.outline, "#102030")
    }

    func testASceneOverridesOneKeyOfItsLooksPen() throws {
        let neomod = try Style.load(name: "neomod", dir: nil, overrides: [:])
        let over = try Style.load(name: "neomod", dir: nil, overrides: ["pen": ["band": "navy"]])
        XCTAssertEqual(over.pen.band, "navy")
        var rest = over.pen
        rest.band = neomod.pen.band
        XCTAssertEqual(rest, neomod.pen)
    }

    func testAPrintedStyleReadsBackWithTheSamePen() throws {
        for name in Style.builtIn {
            let style = try Style.load(name: name, dir: nil, overrides: [:])
            let back = try Style(Table(try TOML.parse(style.toml), path: "style"))
            XCTAssertEqual(back.pen, style.pen, name)
        }
        let file = try Style.resolve(nil, style: "neomod", styles: nil)
        XCTAssertEqual(try style(file.toml).pen, file.pen)
    }

    func testAStyleFileHoldingOnlyAPenIsAStyleFile() {
        XCTAssertTrue(Style.fileKeys.contains("pen"))
    }
}
