import Foundation
@testable import LivenAppCore
import LivenKit
import XCTest

/// What a dragged file does, by where it lands and whether the movie is blank: the strip attaches, the prompt's text
/// links, and every other place in the window imports, but that a movie under way places a cast file and the Cast takes
/// a picture, a font or a drawing into its part.
final class DropRoutingTests: XCTestCase {
    private var folder: URL!
    private var scene: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("drop-routing-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        scene = folder.appendingPathComponent("s.liven")
        try "size = [200, 100]\nend = 2\n".write(to: scene, atomically: true, encoding: .utf8)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private func fate(_ surface: DropRouting.Surface, blank: Bool, placement: Bool = false, liven: Bool = false,
                      joinsPart: Bool = false) -> DropRouting.Fate {
        DropRouting.fate(on: surface, blank: blank, placement: placement, liven: liven, joinsPart: joinsPart)
    }

    func testTheTable() {
        for blank in [true, false] {
            XCTAssertEqual(fate(.strip, blank: blank, placement: true), .attached)
            XCTAssertEqual(fate(.promptText, blank: blank, placement: true), .linked)
            for surface in [DropRouting.Surface.transcript, .breakdown, .script] {
                XCTAssertEqual(fate(surface, blank: blank, placement: true, liven: true, joinsPart: true), .imported, "\(surface)")
            }
        }
        // A movie under way: a cast file is placed, anything else imported.
        for surface in [DropRouting.Surface.window, .cast] {
            XCTAssertEqual(fate(surface, blank: false, placement: true), .placed)
            XCTAssertEqual(fate(surface, blank: false), .imported)
            // A blank movie imports all but a file Liven writes, which importing could only refuse.
            XCTAssertEqual(fate(surface, blank: true, placement: true), .imported)
            XCTAssertEqual(fate(surface, blank: true, placement: true, liven: true), .placed)
        }
        // On a part, a picture, a font or a drawing joins it while the movie is under way, and is imported while blank.
        XCTAssertEqual(fate(.castPart, blank: false, joinsPart: true), .joinsPart)
        XCTAssertEqual(fate(.castPart, blank: true, joinsPart: true), .imported)
        XCTAssertEqual(fate(.castPart, blank: false, placement: true), .placed)
        XCTAssertEqual(fate(.castPart, blank: false), .imported)
    }

    func testFilesOnDiskAreSortedByWhatTheyAre() throws {
        let script = URL(fileURLWithPath: "/elsewhere/talk.md"), take = URL(fileURLWithPath: "/elsewhere/talk.m4a")
        let member = folder.appendingPathComponent("props/lamp.toml"), picture = URL(fileURLWithPath: "/elsewhere/sky.png")
        for blank in [true, false] {
            XCTAssertEqual(DropRouting.fate(of: script, on: .window, blank: blank, scene: scene, library: nil), .imported)
            XCTAssertEqual(DropRouting.fate(of: take, on: .script, blank: blank, scene: scene, library: nil), .imported)
            XCTAssertEqual(DropRouting.fate(of: member, on: .window, blank: blank, scene: scene, library: nil), .placed)
        }
        XCTAssertEqual(DropRouting.fate(of: picture, on: .castPart, blank: false, scene: scene, library: nil), .joinsPart)
        XCTAssertEqual(DropRouting.fate(of: picture, on: .castPart, blank: true, scene: scene, library: nil), .imported)
        XCTAssertEqual(DropRouting.fate(of: picture, on: .window, blank: false, scene: scene, library: nil), .imported)
    }

    func testOnlyAnExportRefusesADrop() {
        XCTAssertTrue(DropRouting.takes(exporting: false))
        XCTAssertFalse(DropRouting.takes(exporting: true))
        XCTAssertEqual(DropRouting.dropToImport, "Drop to import")
    }

    /// A movie as New writes it is blank, saved or not; a sprite or a narration makes it a movie under way.
    func testABlankMovieIsOneWithNothingInIt() throws {
        XCTAssertTrue(Development.isBlank(scene: scene, file: try SceneFile(contentsOf: scene), breakdown: nil))
        let sprite = "size = [200, 100]\nend = 2\n\n[[shape]]\nkind = \"rect\"\nat = [100, 50]\nsize = [40, 20]\n"
        XCTAssertFalse(Development.isBlank(scene: scene, file: try SceneFile(text: sprite), breakdown: nil))
        let narrated = "size = [200, 100]\nend = 2\nnarration = { audio = \"audio/take.wav\" }\n"
        try narrated.write(to: scene, atomically: true, encoding: .utf8)
        XCTAssertFalse(Development.isBlank(scene: scene, file: try SceneFile(contentsOf: scene), breakdown: nil))
    }
}
