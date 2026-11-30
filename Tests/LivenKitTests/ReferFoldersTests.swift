import XCTest
import ImageIO
import UniformTypeIdentifiers
@testable import LivenKit

/// The files a scene names, looked for beside each scene file it refers to, after its own folder and before the
/// library: cast members, pictures, fonts, moves, behaviors and shared Bingo.
final class ReferFoldersTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-refer-folders-\(UUID().uuidString)").standardizedFileURL
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    @discardableResult
    func write(_ text: String, _ path: String) throws -> URL {
        let url = scratch.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    /// A series: the shared file one folder up, the scene in `shots/`.
    func shot(_ body: String, bingo: URL? = nil, moves: URL? = nil) throws -> Scene {
        try write("size = [400, 400]\nfps = 30\n", "show.liven")
        try write("refer = \"../show.liven\"\nend = 2\n" + body, "shots/a.liven")
        guard let s = try loadDrawing(scene: scratch.appendingPathComponent("shots/a.liven"), moves: moves, bingo: bingo) as? Scene else { throw LivenError("not a scene") }
        return s
    }

    func badge(_ color: String) -> String {
        "[params]\ncolor = \"\(color)\"\n[[shape]]\nkind = \"disc\"\ncolor = \"$color\"\nsize = 40\nat = [0, 0]\n"
    }

    let use = "\n[[shape]]\ncast-member = \"badge\"\nat = [100, 100]\n"

    func testACastMemberBesideTheReferredFileIsFound() throws {
        let file = try write(badge("red"), "props/badge.toml")
        let s = try shot(use)
        XCTAssertEqual(s.actors.count, 1)
        XCTAssertTrue(s.env.sources.contains(file.standardizedFileURL), "\(s.env.sources)")
    }

    func testTheCastMemberBesideTheSceneWinsOverTheReferredOne() throws {
        try write(badge("red"), "props/badge.toml")
        let own = try write(badge("green"), "shots/props/badge.toml")
        let s = try shot(use)
        XCTAssertTrue(s.env.sources.contains(own))
        XCTAssertFalse(s.env.sources.contains(scratch.appendingPathComponent("props/badge.toml")))
    }

    func testAMissingCastMemberNamesTheReferredFolder() throws {
        do {
            _ = try shot(use)
            XCTFail("expected a refusal")
        } catch {
            XCTAssertTrue("\(error)".contains(scratch.appendingPathComponent("props/badge.toml").path), "\(error)")
        }
    }

    func testAPictureBesideTheReferredFileIsFound() throws {
        let png = scratch.appendingPathComponent("pictures/dot.png")
        try FileManager.default.createDirectory(at: png.deletingLastPathComponent(), withIntermediateDirectories: true)
        let context = try XCTUnwrap(CGContext(data: nil, width: 4, height: 4, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(red: 1, green: 0, blue: 0, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 4, height: 4))
        let destination = try XCTUnwrap(CGImageDestinationCreateWithURL(png as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, try XCTUnwrap(context.makeImage()), nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        let s = try shot("\n[[shape]]\nkind = \"picture\"\npath = \"pictures/dot.png\"\nat = [100, 100]\nsize = [40, 40]\n")
        XCTAssertTrue(s.env.sources.contains(png), "\(s.env.sources)")
    }

    func testAMoveBesideTheReferredFileIsFound() throws {
        let move = try write(BuiltInMoves.pop.replacingOccurrences(of: "dur = 0.45", with: "dur = 1"), "moves/pop.toml")
        let s = try shot("\n[[shape]]\nkind = \"rect\"\ncolor = \"blue\"\nat = [200, 200]\nsize = [100, 60]\nenter = \"pop\"\n")
        XCTAssertEqual(s.env.catalog.moves.first { $0.name == "pop" }?.source, move)
        XCTAssertTrue(s.env.sources.contains(move))
    }

    func testABehaviorBesideTheReferredFileIsFound() throws {
        let file = try write("summary = \"Nudges.\"\n[frame]\nat = \"= pose + [5, 0]\"\n", "behaviors/nudge.toml")
        let s = try shot("\n[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nat = [100, 100]\nsize = 40\nbehave = \"nudge\"\n")
        XCTAssertTrue(s.env.sources.contains(file), "\(s.env.sources)")
    }

    func testAFontBesideTheReferredFileIsFound() throws {
        let plex = try XCTUnwrap(FontCatalog.builtInFolder).appendingPathComponent("IBMPlexMono-Bold.otf")
        let fonts = scratch.appendingPathComponent("fonts")
        try FileManager.default.createDirectory(at: fonts, withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: plex, to: fonts.appendingPathComponent("Shared-Mono.otf"))
        let s = try shot("\n[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nat = [100, 100]\nsize = 40\n")
        XCTAssertTrue(s.env.fontCatalog.carried.contains { $0.file == fonts.appendingPathComponent("Shared-Mono.otf").standardizedFileURL && $0.place == .scene })
    }

    func testABingoFileBesideTheReferredFileIsFound() throws {
        try write("let gap = 30\n", "bingo/shared.bingo")
        let s = try shot("\n[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nsize = 10\nat = \"= [gap, gap]\"\n")
        XCTAssertEqual(s.restFrame(s.actors[0]).x, 30, accuracy: 1e-9)
        // A folder's listing may spell the temporary folder through `/private`, so the file is matched by its place.
        XCTAssertTrue(s.env.sources.contains { $0.path.hasSuffix("/bingo/shared.bingo") && !$0.path.contains("/shots/") }, "\(s.env.sources)")
    }

    func testTheLibraryIsReadAfterTheReferredFolders() throws {
        try write("let gap = 30\n", "bingo/shared.bingo")
        try write("let gap = 99\nlet far = 500\n", "library/bingo/library.bingo")
        let s = try shot("\n[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nsize = 10\nat = \"= [gap, far]\"\n", bingo: scratch.appendingPathComponent("library/bingo"))
        XCTAssertEqual(s.restFrame(s.actors[0]).x, 30, accuracy: 1e-9, "the referred folder is above the library")
        XCTAssertEqual(s.restFrame(s.actors[0]).y, 500, accuracy: 1e-9, "the library still gives what the others lack")

        try write("let gap = 7\n", "shots/bingo/own.bingo")
        let own = try shot("\n[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nsize = 10\nat = \"= [gap, 0]\"\n")
        XCTAssertEqual(own.restFrame(own.actors[0]).x, 7, accuracy: 1e-9, "the scene's own folder is above the referred one")
    }

    /// A cast member drawn alone beside a scene whose use of it is copied by `each` works the use's `with` out in the
    /// scene's names, those of `bingo/` beside the referred file among them.
    func testACastMemberDrawnAloneReadsBingoBesideTheReferredFile() throws {
        try write("let wide = 64\n", "bingo/shared.bingo")
        let castMember = try write("[params]\nw = 10\n[[shape]]\nkind = \"disc\"\ncolor = \"red\"\nsize = \"$w\"\nat = [0, 0]\n", "shots/props/dot.toml")
        _ = try shot("\n[[shape]]\ncast-member = \"dot\"\neach = 2\nat = \"= [100 + i * 50, 100]\"\nwith = { w = \"= wide\" }\n")
        let alone = try XCTUnwrap(loadDrawing(castMember: castMember, scene: scratch.appendingPathComponent("shots/a.liven")) as? Scene)
        XCTAssertEqual(alone.actors.first { $0.kind == "disc" }?.w ?? 0, 64, accuracy: 1e-9)
    }

    /// A scene that takes its look from the file it refers to draws from that look's cast and is told its manner.
    func testTheCastAndTheMannerAreThoseOfTheLookTheReferredFileGives() throws {
        try write("size = [400, 400]\n[style]\nname = \"neomod\"\n", "show.liven")
        let scene = try write("refer = \"../show.liven\"\n", "shots/a.liven")
        XCTAssertEqual(Refer.styleName(ofScene: scene), "neomod")
        XCTAssertEqual(Manner.resolve(scene: scene, styles: nil)?.manner.name, Manner.of(style: "neomod", styles: nil)?.name)
        XCTAssertEqual(Manner.resolve(scene: scene, styles: nil)?.own, true)
        XCTAssertEqual(StyleCast.of(scene: scene, styles: nil).names, StyleCast.of(look: "neomod", styles: nil).names)

        let own = try write("refer = \"../show.liven\"\n[style]\nname = \"tooled\"\n", "shots/b.liven")
        XCTAssertEqual(Refer.styleName(ofScene: own), "tooled", "the scene's own name wins")
        let lost = try write("refer = \"../gone.liven\"\n[style]\nname = \"tooled\"\n", "shots/c.liven")
        XCTAssertEqual(Refer.styleName(ofScene: lost), "tooled", "a `refer` that does not resolve leaves the scene's own")
    }
}
