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

    func testTheUnderlayDoesNotReadTheFallbackCast() throws {
        XCTAssertEqual(StyleCast.underlayOrder, ["tooled", "default"])
        XCTAssertEqual(StyleCast.underlayFolders.map(\.name), ["tooled", "default"])
        // Whichever folder holds the fallback cast, the underlay starts from Tooled's palette.
        XCTAssertNotNil(StyleCast.fallbackFolder)
        let first = try carried("tooled").palette(of: "tooled")
        for (role, hex) in first { XCTAssertEqual(Style.underlay[role], hex, "`\(role)` is Tooled's") }
    }
}
