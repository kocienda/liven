import XCTest
@testable import LivenKit

/// The colors laid under every style are read from a fixed order of carried folders, Tooled's palette whole and
/// then Default's own roles, never from whichever folder holds the fallback cast, so giving a folder a cast moves
/// no color any style borrows.
final class StyleUnderlayTests: XCTestCase {
    private func carried(_ name: String) throws -> StyleFolder {
        try XCTUnwrap(StyleFolder.carried.first { $0.name == name }, "the carried `\(name)` folder")
    }

    func testTheUnderlayIsTooledsPaletteThenDefaultsOwnRoles() throws {
        let tooled = try carried("tooled").palette(of: "tooled")
        let defaults = try carried("default").palette(of: "default")
        XCTAssertFalse(tooled.isEmpty)
        var expected = tooled
        for role in ["paper", "steel", "graphite", "signal"] {
            XCTAssertNil(tooled[role], "`\(role)` is Default's own, not Tooled's")
            expected[role] = try XCTUnwrap(defaults[role], "Default's palette has `\(role)`")
        }
        XCTAssertEqual(Style.underlay, expected)
        XCTAssertEqual(Style.underlay["letter"], "#f6efe0")
        XCTAssertEqual(Style.underlay["line"], "#2a1708")
        XCTAssertEqual(Style.underlay["blue"], "#4a78f0")
    }

    /// A person names its skin `skin`, `skin-gray` or `skin-yellow`. Default and Tooled each carry the three, gray
    /// and yellow, never a flesh color, with Default's person gray and Tooled's yellow unless a use says otherwise;
    /// a style with none of them takes Tooled's from under it, and a style's own wins.
    func testTheSkinRolesAreEachStylesOwnAndLaidUnderEveryStyle() throws {
        let tooled = try carried("tooled").palette(of: "tooled")
        let defaults = try carried("default").palette(of: "default")
        XCTAssertEqual(defaults["skin-gray"], defaults["steel"])
        XCTAssertEqual(defaults["skin"], defaults["skin-gray"])
        XCTAssertEqual(tooled["skin-gray"], "#9ca5b1")
        XCTAssertEqual(tooled["skin"], tooled["skin-yellow"])
        XCTAssertNotEqual(tooled["skin-yellow"], tooled["sun"], "the yellow is its own, so a sun cowlick reads on a face")
        for role in ["skin", "skin-gray", "skin-yellow"] {
            XCTAssertEqual(Style.underlay[role], tooled[role], role)
            for look in ["liven", "tug"] {
                let style = try Style.load(name: look, dir: nil, overrides: [:])
                XCTAssertNil(style.palette[role], "\(look) has no `\(role)` of its own")
                XCTAssertEqual(try style.hex(role), tooled[role], "\(look) takes Tooled's `\(role)`")
            }
            XCTAssertEqual(try Style.load(name: "default", dir: nil, overrides: [:]).hex(role), defaults[role], role)
        }
        // Neomod's own `skin` wins over the one laid under it; its two tones are borrowed until it has its own.
        let neomod = try Style.load(name: "neomod", dir: nil, overrides: [:])
        XCTAssertEqual(try neomod.hex("skin"), neomod.palette["skin"])
        XCTAssertEqual(try neomod.hex("skin-yellow"), tooled["skin-yellow"])
    }

    func testTheUnderlayDoesNotReadTheFallbackCast() throws {
        XCTAssertEqual(StyleCast.underlayOrder, ["tooled", "default"])
        XCTAssertEqual(StyleCast.underlayFolders.map(\.name), ["tooled", "default"])
        // Whichever folder holds the fallback cast, the underlay starts from Tooled's palette.
        XCTAssertNotNil(StyleCast.fallbackFolder)
        let first = try carried("tooled").palette(of: "tooled")
        for (role, hex) in first { XCTAssertEqual(Style.underlay[role], hex, "`\(role)` is Tooled's") }
    }
}
