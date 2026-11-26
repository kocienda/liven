import CoreGraphics
import Foundation
import LivenAppCore
import LivenKit
import Underling
import XCTest

/// `&` in the prompt: the faces offered under where each was found, which names are chips, the characters a name
/// holds, a face's picture, and the line a sent prompt carries for each face it names.
final class FontCompletionTests: XCTestCase {
    /// Font files the Mac carries inside Terminal and does not install.
    static let terminal = URL(fileURLWithPath: "/System/Applications/Utilities/Terminal.app/Contents/Resources/Fonts")

    var scratch: URL!
    var scene: URL { scratch.appendingPathComponent("project/card.liven") }
    var library: Library { Library(scratch.appendingPathComponent("library", isDirectory: true)) }

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-fontcompletion-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: scene.deletingLastPathComponent(), withIntermediateDirectories: true)
        try "size = [600, 200]\n".write(to: scene, atomically: true, encoding: .utf8)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func font(_ file: String, into folder: URL) throws {
        let from = FontCompletionTests.terminal.appendingPathComponent(file)
        guard FileManager.default.fileExists(atPath: from.path) else { throw XCTSkip("this Mac has no \(from.path)") }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: from, to: folder.appendingPathComponent(file))
    }

    func testTheSectionsAreThisSceneSharedBuiltInAndOnThisMac() {
        XCTAssertEqual(FontCompletion(scene: nil, library: nil).trigger, "&")
        XCTAssertEqual(FontCompletion(scene: nil, library: nil).sections, ["Internal Cast", "External Cast", "Built-In Cast", "On This Mac"])
    }

    func testAFaceIsOfferedByItsPostScriptNameUnderWhereItWasFound() throws {
        try font("SF-Mono-Bold.otf", into: Cast.fontsFolder(of: scene))
        try font("SF-Mono-Regular.otf", into: library.folder(.fonts))
        let fonts = FontCompletion(scene: scene, library: library)
        let items = fonts.items()
        let bold = try XCTUnwrap(items.first { $0.name == "SFMono-Bold" })
        XCTAssertEqual(bold.section, "Internal Cast")
        XCTAssertEqual(bold.title, "SF Mono Bold")
        XCTAssertEqual(bold.detail, "SF Mono")
        XCTAssertEqual(items.first { $0.name == "SFMono-Regular" }?.section, "External Cast")
        let helvetica = try XCTUnwrap(items.first { $0.name == "Helvetica-Bold" })
        XCTAssertEqual(helvetica.section, "On This Mac")
        XCTAssertEqual(helvetica.title, "Helvetica Bold")
        // Plex is built in, and offered there rather than under the Mac that may also have it.
        XCTAssertEqual(items.first { $0.name == "IBMPlexSans-Bold" }?.section, "Built-In Cast")
        XCTAssertEqual(items.first { $0.name == "IBMPlexMono" }?.section, "Built-In Cast")
        // Sections in order, each name once, and none that could not be typed after `&`.
        let order = items.map { fonts.sections.firstIndex(of: $0.section)! }
        XCTAssertEqual(order, order.sorted())
        XCTAssertEqual(Set(items.map { $0.name.lowercased() }).count, items.count)
        XCTAssertTrue(items.allSatisfy { $0.name.utf16.allSatisfy(fonts.isNameCharacter) })
        XCTAssertEqual(UnderlingCompletion.rank(items, query: "sfmonob").first?.name, "SFMono-Bold")
    }

    func testAFontFileAddedMeanwhileIsOffered() throws {
        let fonts = FontCompletion(scene: scene, library: library)
        XCTAssertNil(fonts.items().first { $0.section == "Internal Cast" })
        try font("SF-Mono-Bold.otf", into: Cast.fontsFolder(of: scene))
        XCTAssertEqual(fonts.items().first { $0.section == "Internal Cast" }?.name, "SFMono-Bold")
    }

    func testOnlyAKnownNameIsAChipAndItsTitleIsTheNameAPersonReads() throws {
        try font("SF-Mono-Bold.otf", into: Cast.fontsFolder(of: scene))
        let fonts = FontCompletion(scene: scene, library: library)
        XCTAssertTrue(fonts.knows("SFMono-Bold"))
        XCTAssertTrue(fonts.knows("Helvetica-Bold"))
        XCTAssertFalse(fonts.knows("sfmono-bold"), "a chip is the name as `font` is offered it")
        XCTAssertFalse(fonts.knows("Sons"))
        XCTAssertEqual(fonts.title(of: "SFMono-Bold"), "SF Mono Bold")
        XCTAssertNil(fonts.title(of: "Sons"))
        let prompt = "Simon & Sons in &SFMono-Bold, then &Helvetica-Bold. R&D stays"
        let chips = UnderlingCompletion.chips(in: prompt, trigger: fonts.trigger, knows: fonts.knows, names: fonts.isNameCharacter)
        XCTAssertEqual(chips.map { (prompt as NSString).substring(with: $0) }, ["&SFMono-Bold", "&Helvetica-Bold"])
    }

    func testANameHoldsLettersOfEitherCaseDigitsHyphenAndUnderscore() {
        let fonts = FontCompletion(scene: nil, library: nil)
        for c in "aZ09-_" { XCTAssertTrue(fonts.isNameCharacter(c.utf16.first!), "\(c)") }
        for c in " ,.&()/" { XCTAssertFalse(fonts.isNameCharacter(c.utf16.first!), "\(c)") }
    }

    func testAFacesPictureIsOneFrameWithInkInIt() throws {
        try font("SF-Mono-Bold.otf", into: Cast.fontsFolder(of: scene))
        let fonts = FontCompletion(scene: scene, library: library)
        let item = try XCTUnwrap(fonts.items().first { $0.name == "SFMono-Bold" })
        let frames = fonts.previewFrames(for: item, side: 40, scale: 2)
        XCTAssertEqual(frames.count, 1)
        let image = try XCTUnwrap(frames.first)
        XCTAssertEqual(image.width, 80)
        XCTAssertEqual(image.height, 80)
        let bytes = try XCTUnwrap(image.dataProvider?.data as Data?)
        XCTAssertTrue(stride(from: 3, to: bytes.count, by: 4).contains { bytes[$0] > 0 }, "the name is drawn")
        XCTAssertEqual(fonts.previewFrames(for: UnderlingCompletionItem(name: "Sons", detail: "", section: "External Cast"), side: 40, scale: 2).count, 0)
    }

    func testASentPromptCarriesALineForEachFaceItNames() throws {
        try font("SF-Mono-Bold.otf", into: Cast.fontsFolder(of: scene))
        try font("SF-Mono-Regular.otf", into: library.folder(.fonts))
        let fonts = FontCompletion(scene: scene, library: library)
        let lines = FontMentions.definitions(in: "the title in &SFMono-Bold & the rest in &SFMono-Regular, never &Nope; again &SFMono-Bold and &Helvetica-Bold", fonts: fonts)
        XCTAssertEqual(lines, [
            "`&SFMono-Bold` is the face SF Mono Bold, of the family SF Mono, found beside the scene, in `fonts/SF-Mono-Bold.otf`. Write it on a text shape as `font = \"SFMono-Bold\"`.",
            "`&SFMono-Regular` is the face SF Mono Regular, of the family SF Mono, found in Shared, in the library's `fonts/SF-Mono-Regular.otf`, where the scene finds it too; take the font beside the scene for the scene to carry it. Write it on a text shape as `font = \"SFMono-Regular\"`.",
            "`&Helvetica-Bold` is the face Helvetica Bold, of the family Helvetica, found on this Mac, so the scene draws in it only on a Mac that has it. Write it on a text shape as `font = \"Helvetica-Bold\"`.",
        ])
        XCTAssertEqual(FontMentions.definitions(in: "Simon & Sons", fonts: fonts), [])

        let plain = PromptContext(time: 1)
        let named = PromptContext(time: 1, motions: ["a move"], fonts: lines)
        XCTAssertTrue(named.text(before: "the title in &SFMono-Bold").hasSuffix("Motion named in this prompt:\n\na move\n\nFonts named in this prompt:\n\n" + lines.joined(separator: "\n\n")))
        XCTAssertEqual(plain.text(before: "x"), plain.lines().joined(separator: "\n\n") + "\n\nx")
        XCTAssertNotEqual(plain, PromptContext(time: 1, fonts: lines))
    }
}
