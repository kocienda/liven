import XCTest
@testable import LivenKit

/// The colors laid under every style are read from a fixed order of carried folders, Neomod's palette whole, and
/// under it the roles of Tooled's, retired to a preset, that Neomod lacks (`Style.formerRoles`), so a member painted
/// in them still loads in any look.
final class StyleUnderlayTests: XCTestCase {
    private func carried(_ name: String) throws -> StyleFolder {
        try XCTUnwrap(StyleFolder.carried.first { $0.name == name }, "the carried `\(name)` folder")
    }

    func testTheUnderlayIsNeomodsPaletteThenTheFormerRoles() throws {
        let neomod = try carried("neomod").palette(of: "neomod")
        XCTAssertFalse(neomod.isEmpty)
        var expected = neomod
        for (role, hex) in Style.formerRoles where neomod[role] == nil { expected[role] = hex }
        for role in ["steel", "brass", "bakelite", "plate"] { XCTAssertNotNil(expected[role], "Neomod's own `\(role)` is laid under every style") }
        for role in ["hide", "line", "edge", "cobalt"] { XCTAssertNotNil(expected[role], "Tooled's former `\(role)` is laid under every style") }
        for role in ["paper", "graphite", "signal"] { XCTAssertNil(Style.underlay[role], "`\(role)` was Default's, and Default is gone") }
        XCTAssertEqual(Style.underlay, expected)
        XCTAssertEqual(Style.underlay["letter"], neomod["letter"])
        XCTAssertEqual(Style.underlay["line"], "#2a1708")
        XCTAssertEqual(Style.underlay["blue"], neomod["blue"])
    }

    /// A person names its skin `skin`, `skin-gray` or `skin-yellow`. Neomod carries the three, gray and yellow,
    /// never a flesh color; a style with none of them takes Neomod's from under it, and a style's own wins.
    func testTheSkinRolesAreLaidUnderEveryStyle() throws {
        let neomod = try Style.load(name: "neomod", dir: nil, overrides: [:])
        for role in ["skin", "skin-gray", "skin-yellow"] {
            XCTAssertNotNil(neomod.palette[role], "neomod has its own `\(role)`")
            XCTAssertEqual(Style.underlay[role], neomod.palette[role], role)
            for look in ["liven", "tug"] {
                let style = try Style.load(name: look, dir: nil, overrides: [:])
                XCTAssertNil(style.palette[role], "\(look) has no `\(role)` of its own")
                XCTAssertEqual(try style.hex(role), neomod.palette[role], "\(look) takes Neomod's `\(role)`")
            }
        }
        XCTAssertEqual(neomod.palette["skin"], neomod.palette["skin-gray"], "Neomod's person is gray unless a use says otherwise")
        // Tooled's own skin roles win in Tooled, where a library holds the preset.
        let tooled = try TooledPreset.style()
        XCTAssertEqual(try tooled.hex("skin-yellow"), tooled.palette["skin-yellow"])
        XCTAssertNotEqual(tooled.palette["skin-yellow"], neomod.palette["skin-yellow"])
    }

    func testTheUnderlayIsNeomodsAlone() throws {
        XCTAssertEqual(StyleCast.underlayOrder, ["neomod"])
        XCTAssertEqual(StyleCast.underlayFolders.map(\.name), ["neomod"])
        XCTAssertEqual(StyleCast.fallbackFolder?.name, "neomod")
    }
}
