import XCTest
@testable import LivenKit

/// The colors laid under every style are read from a fixed order of carried folders, Tooled's palette whole and
/// then Neomod's own roles, never from whichever folder holds the fallback cast, so giving a folder a cast moves
/// no color any style borrows.
final class StyleUnderlayTests: XCTestCase {
    private func carried(_ name: String) throws -> StyleFolder {
        try XCTUnwrap(StyleFolder.carried.first { $0.name == name }, "the carried `\(name)` folder")
    }

    func testTheUnderlayIsTooledsPaletteThenNeomodsOwnRoles() throws {
        let tooled = try carried("tooled").palette(of: "tooled")
        let neomod = try carried("neomod").palette(of: "neomod")
        let shared = Style().palette
        XCTAssertFalse(tooled.isEmpty)
        var expected = tooled
        for (role, hex) in neomod where tooled[role] == nil && shared[role] == nil { expected[role] = hex }
        for role in ["steel", "brass", "bakelite", "plate"] { XCTAssertNotNil(expected[role], "Neomod's own `\(role)` is laid under every style") }
        for role in ["paper", "graphite", "signal"] { XCTAssertNil(Style.underlay[role], "`\(role)` was Default's, and Default is gone") }
        XCTAssertEqual(Style.underlay, expected)
        XCTAssertEqual(Style.underlay["letter"], "#f6efe0")
        XCTAssertEqual(Style.underlay["line"], "#2a1708")
        XCTAssertEqual(Style.underlay["blue"], "#4a78f0")
    }

    /// A person names its skin `skin`, `skin-gray` or `skin-yellow`. Tooled and Neomod each carry the three, gray
    /// and yellow, never a flesh color; a style with none of them takes Tooled's from under it, and a style's own
    /// wins.
    func testTheSkinRolesAreEachStylesOwnAndLaidUnderEveryStyle() throws {
        let tooled = try carried("tooled").palette(of: "tooled")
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
        }
        // Neomod's own three skin roles, tuned to its slate ground, win over the ones laid under it.
        let neomod = try Style.load(name: "neomod", dir: nil, overrides: [:])
        for role in ["skin", "skin-gray", "skin-yellow"] {
            XCTAssertNotNil(neomod.palette[role], "neomod has its own `\(role)`")
            XCTAssertEqual(try neomod.hex(role), neomod.palette[role], role)
        }
        XCTAssertEqual(neomod.palette["skin"], neomod.palette["skin-gray"], "Neomod's person is gray unless a use says otherwise")
    }

    func testTheUnderlayDoesNotReadTheFallbackCast() throws {
        XCTAssertEqual(StyleCast.underlayOrder, ["tooled", "neomod"])
        XCTAssertEqual(StyleCast.underlayFolders.map(\.name), ["tooled", "neomod"])
        // Whichever folder holds the fallback cast, the underlay starts from Tooled's palette.
        XCTAssertNotNil(StyleCast.fallbackFolder)
        let first = try carried("tooled").palette(of: "tooled")
        for (role, hex) in first { XCTAssertEqual(Style.underlay[role], hex, "`\(role)` is Tooled's") }
    }
}
