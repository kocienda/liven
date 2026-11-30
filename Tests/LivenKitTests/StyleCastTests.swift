import XCTest
@testable import LivenKit

/// The cast a use draws from belongs to the scene's style: a member of the style's own `props/` wins over the
/// fallback's, a member the style lacks is the fallback's, a cast member beside the scene still wins over both, and
/// switching the style switches the cast.
final class StyleCastTests: XCTestCase {
    var scratch: URL!
    var styles: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-style-cast-\(UUID().uuidString)", isDirectory: true).resolvingSymlinksInPath()
        styles = scratch.appendingPathComponent("styles", isDirectory: true)
        let ink = styles.appendingPathComponent("ink/props", isDirectory: true)
        try FileManager.default.createDirectory(at: ink, withIntermediateDirectories: true)
        try "[ground]\ncolor = \"#f0f0f0\"\n".write(to: styles.appendingPathComponent("ink/style.toml"), atomically: true, encoding: .utf8)
        // `ink`'s document: one disc, where `tooled`'s is a page of many shapes.
        try "label = \"document\"\n[params]\n[[shape]]\nkind = \"disc\"\ncolor = \"#00ff00\"\nat = [0, 0]\nsize = 40\n"
            .write(to: ink.appendingPathComponent("document.toml"), atomically: true, encoding: .utf8)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    /// The scene in `style` using `castMember`, beside `scratch`, with the scratch styles folder.
    private func scene(_ style: String, _ castMember: String = "document") throws -> Scene {
        let text = "size = [400, 400]\nend = 1\n[style]\nname = \"\(style)\"\n[[shape]]\ncast-member = \"\(castMember)\"\nat = [200, 200]\n"
        return try XCTUnwrap(try loadDrawing(text: text, at: scratch.appendingPathComponent("scene.liven"), styles: styles) as? Scene)
    }

    private func drawn(_ s: Scene) -> Int { s.actors.filter { $0.shape != nil }.count }

    /// How many shapes `tooled`'s own member of the name draws, alone in a scene in `tooled`.
    private func tooleds(_ name: String) throws -> Int { drawn(try scene("tooled", name)) }

    /// The shapes the member `name` draws in the look of the fallback chain's first folder that holds it: what a style
    /// lacking the member draws.
    private func fallbacks(_ name: String) throws -> Int {
        let holder = try XCTUnwrap(StyleCast.fallback.folders.first { $0.member(name) != nil }, "the chain holds `\(name)`")
        return drawn(try scene(holder.name, name))
    }

    func testAStylesOwnMemberWins() throws {
        XCTAssertEqual(drawn(try scene("ink")), 1, "ink's document, one disc")
        XCTAssertGreaterThan(try tooleds("document"), 1, "tooled's document, a page of shapes")
        XCTAssertEqual(StyleCast.of(look: "ink", styles: styles).file(named: "document")?.path, styles.appendingPathComponent("ink/props/document.toml").path)
        XCTAssertEqual(StyleCast.of(look: "ink", styles: styles).folders.map(\.name), ["ink", "default", "tooled"])
    }

    func testAMissingMemberFallsBack() throws {
        XCTAssertEqual(drawn(try scene("ink", "cat")), try fallbacks("cat"))
        XCTAssertEqual(StyleCast.of(look: "ink", styles: styles).file(named: "cat"), BuiltInCastMembers.file(named: "cat"))
        XCTAssertTrue(StyleCast.of(look: "ink", styles: styles).names.contains("cat"))
    }

    func testBesideTheSceneStillWins() throws {
        let props = scratch.appendingPathComponent("props", isDirectory: true)
        try FileManager.default.createDirectory(at: props, withIntermediateDirectories: true)
        try "[params]\n[[shape]]\nkind = \"rect\"\nat = [0, 0]\nsize = [10, 10]\n[[shape]]\nkind = \"rect\"\nat = [20, 0]\nsize = [10, 10]\n"
            .write(to: props.appendingPathComponent("document.toml"), atomically: true, encoding: .utf8)
        XCTAssertEqual(drawn(try scene("ink")), 2, "the scene's own document, two rects")
    }

    /// One scene file, its `style.name` switched, draws the two styles' documents: a member's name is one member.
    func testSwitchingStyleSwitchesTheCast() throws {
        let url = scratch.appendingPathComponent("scene.liven")
        for (style, ink) in [("ink", true), ("tooled", false), ("ink", true)] {
            try "size = [400, 400]\nend = 1\n[style]\nname = \"\(style)\"\n[[shape]]\ncast-member = \"document\"\nat = [200, 200]\n"
                .write(to: url, atomically: true, encoding: .utf8)
            let s = try XCTUnwrap(try loadDrawing(scene: url, styles: styles) as? Scene)
            XCTAssertEqual(drawn(s) == 1, ink, style)
            XCTAssertEqual(StyleCast.of(scene: url, styles: styles).folders.first?.name, style)
        }
    }

    /// A member of a library's style is a file the scene was drawn from, which the app watches; a carried member
    /// is not, as a carried look has no file.
    func testALibraryMemberIsASource() throws {
        let ink = try scene("ink")
        XCTAssertTrue(ink.sources.map(\.standardizedFileURL.path).contains(styles.appendingPathComponent("ink/props/document.toml").standardizedFileURL.path))
        let tooled = try scene("tooled")
        XCTAssertFalse(tooled.sources.contains { StyleFolder.isCarried($0) })
    }

    /// A scene folder that happens to hold a `style.toml` does not make its own `props/` a style's cast.
    func testAScenesFolderIsNoStyle() throws {
        try "[ground]\ncolor = \"#000000\"\n".write(to: scratch.appendingPathComponent("style.toml"), atomically: true, encoding: .utf8)
        let props = scratch.appendingPathComponent("props", isDirectory: true)
        try FileManager.default.createDirectory(at: props, withIntermediateDirectories: true)
        try "[params]\n".write(to: props.appendingPathComponent("lamp.toml"), atomically: true, encoding: .utf8)
        XCTAssertNil(StyleFolder.holding(member: props.appendingPathComponent("lamp.toml")))
        XCTAssertEqual(StyleFolder.holding(member: styles.appendingPathComponent("ink/props/document.toml"))?.name, "ink")
        XCTAssertEqual(StyleFolder.holding(member: BuiltInCastMembers.file(named: "cat"))?.name, "default", "the fallback's cat is Default's, the first of the chain")
    }
}
