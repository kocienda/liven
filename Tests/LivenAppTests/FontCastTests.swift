import CoreGraphics
import Foundation
import LivenAppCore
import LivenKit
import XCTest

/// Fonts in the app: a text shape's Font, Tracking and Align fields, a font file as a member of the Cast under This
/// Scene and Shared, its copy in each direction, what a drop of one does, and the library's `fonts/` reaching a
/// scene the app opens.
final class FontCastTests: XCTestCase {
    /// Font files the Mac carries inside Terminal and does not install.
    static let terminal = URL(fileURLWithPath: "/System/Applications/Utilities/Terminal.app/Contents/Resources/Fonts")

    var scratch: URL!
    var scene: URL { scratch.appendingPathComponent("project/card.liven") }
    var library: Library { Library(scratch.appendingPathComponent("library", isDirectory: true)) }

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-fontcast-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: scene.deletingLastPathComponent(), withIntermediateDirectories: true)
        try "size = [600, 200]\n".write(to: scene, atomically: true, encoding: .utf8)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    /// One of Terminal's font files copied into a folder, under its own name or another.
    @discardableResult
    func font(_ file: String, into folder: URL, as name: String? = nil) throws -> URL {
        let from = FontCastTests.terminal.appendingPathComponent(file)
        guard FileManager.default.fileExists(atPath: from.path) else { throw XCTSkip("this Mac has no \(from.path)") }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let to = folder.appendingPathComponent(name ?? file)
        try FileManager.default.copyItem(at: from, to: to)
        return to
    }

    func exists(_ url: URL) -> Bool { FileManager.default.fileExists(atPath: url.path) }

    func testATextShapeHasFontCaseTrackingAndAlignFields() throws {
        let fields = ShapeFields.of("text")
        XCTAssertEqual(fields.map(\.label), ["Text", "Color", "Font", "Case", "Tracking", "Align", "Wrap", "Leading", "Bullet", "Hang", "Below", "Gap", "Fill", "Stroke", "Stroke Width", "Cap", "Join", "Dash", "Edge", "Core", "Core Width"])
        XCTAssertEqual(fields[2].control, .font)
        XCTAssertNil(fields[2].fallback)
        XCTAssertEqual(fields[3].control, .choice(["upper", "lower", "title"], none: true))
        XCTAssertNil(fields[3].fallback)
        XCTAssertEqual(fields[4].fallback, "0")
        XCTAssertEqual(fields[5].control, .choice(["center", "left", "right"], none: false))
        XCTAssertEqual(fields[5].fallback, "center")

        // The Font section offers the scene's families, then the library's, then the built-in ones, then the Mac's, a
        // face carried nearer not listed again further off.
        try font("SF-Mono-Bold.otf", into: Cast.fontsFolder(of: scene))
        try font("SF-Mono-Regular.otf", into: library.folder(.fonts))
        try font("SF-Mono-Bold.otf", into: library.folder(.fonts))
        let sections = FontFields.sections(FontCatalog(beside: Cast.fontsFolder(of: scene), library: library.folder(.fonts)))
        XCTAssertEqual(sections.map(\.heading), ["Internal Cast", "External Cast", "Built-In Cast", "On This Mac"])
        XCTAssertEqual(sections[2].families.map(\.name), ["IBM Plex Mono", "IBM Plex Sans", "IBM Plex Sans Condensed", "IBM Plex Serif"])
        XCTAssertEqual(sections[0].families.map(\.name), ["SF Mono"])
        XCTAssertEqual(sections[0].families[0].faces.map(\.name), ["SFMono-Bold"])
        XCTAssertEqual(sections[1].families[0].faces.map(\.name), ["SFMono-Regular"])
        let names = sections.flatMap(\.families).flatMap(\.faces).map(\.name)
        XCTAssertTrue(names.contains("Helvetica-Bold"))
        XCTAssertEqual(names.count, Set(names.map { $0.lowercased() }).count)
        XCTAssertEqual(FontFields.sections(nil).map(\.heading), ["Built-In Cast", "On This Mac"])

        // The field writes the face's name on the shape, and Insert can start a line of text in a face.
        var file = try SceneFile(text: "size = [600, 200]\n\n[[shape]]\nkind = \"text\"\ntext = \"Hi\"\nat = [300, 100]\nsize = [200, 60]\n")
        try FieldValue.set("font", named: "Font", to: "SFMono-Bold", of: SceneFile.Address([.key("shape"), .index(0)])).make(&file)
        XCTAssertTrue(file.text.contains("font = \"SFMono-Bold\""))
        let keys = try XCTUnwrap(Inserting.keys(of: "text", width: 1080, height: 1080, given: Inserting.Given(font: "SFMono-Bold")))
        XCTAssertEqual(keys.first { $0.0 == "font" }?.1 as? String, "SFMono-Bold")
        XCTAssertNil(Inserting.keys(of: "text", width: 1080, height: 1080)?.first { $0.0 == "font" })
    }

    func testFontFilesAreMembersOfThisSceneAndOfShared() throws {
        let own = try font("SF-Mono-Bold.otf", into: Cast.fontsFolder(of: scene))
        try "about = \"not a font\"\n".write(to: Cast.fontsFolder(of: scene).appendingPathComponent("readme.txt"), atomically: true, encoding: .utf8)
        let shared = try font("SF-Mono-Regular.otf", into: library.folder(.fonts))

        XCTAssertEqual(Cast.members(of: scene), [CastMember(name: "SF-Mono-Bold", kind: .font, file: own)])
        XCTAssertEqual(library.members, [CastMember(name: "SF-Mono-Regular", kind: .font, file: shared)])
        XCTAssertEqual(library.font(named: "SF-Mono-Regular"), shared)
        XCTAssertEqual(Cast.faces(of: own).map(\.name), ["SFMono-Bold"])
        XCTAssertTrue(Cast.isFont(URL(fileURLWithPath: "/x/Some.TTF")))
        XCTAssertFalse(Cast.isFont(URL(fileURLWithPath: "/x/some.png")))

        // A font keeps its note beside it, as a picture does, and the note is no font.
        let member = Cast.members(of: scene)[0]
        XCTAssertNil(member.note)
        try Cast.noteChange("The headline face", of: member).apply()
        XCTAssertEqual(member.noteFile.lastPathComponent, "SF-Mono-Bold.toml")
        XCTAssertEqual(Cast.members(of: scene)[0].note, "The headline face")
        XCTAssertEqual(Cast.members(of: scene).count, 1)

        // The cast list the assistant reads says the names its faces go by.
        let list = CastList.read(scene: scene, library: library)
        XCTAssertEqual(list.entries.filter { $0.part != .builtIn }.map(\.kind), [.font, .font])
        XCTAssertEqual(list.entries[0].faces, ["SFMono-Bold"])
        XCTAssertEqual(list.entries[0].note, "The headline face")

        // Each is drawn as its name in its own face.
        let picture = try XCTUnwrap(LibraryPictures.font(own))
        XCTAssertEqual([picture.width, picture.height], [LibraryPictures.width, LibraryPictures.height])
        let large = try XCTUnwrap(LibraryPictures.font(own, size: LibraryPictures.Size(width: 384)))
        XCTAssertEqual([large.width, large.height], [384, 240])
        XCTAssertNotEqual(picture.dataProvider?.data as Data?, LibraryPictures.font(shared)?.dataProvider?.data as Data?)
        XCTAssertNil(LibraryPictures.font(scene))
    }

    func testAFontIsCopiedToSharedAndBackWithItsNote() throws {
        let own = try font("SF-Mono-Bold.otf", into: Cast.fontsFolder(of: scene))
        try Cast.noteChange("The headline face", of: CastMember(name: "SF-Mono-Bold", kind: .font, file: own)).apply()

        // Add to Shared carries the file and its note; then there is nothing to update.
        let add = try library.add(font: own)
        XCTAssertEqual(add.files.map(\.to.lastPathComponent), ["SF-Mono-Bold.otf", "SF-Mono-Bold.toml"])
        XCTAssertTrue(add.differing.isEmpty)
        try add.perform()
        XCTAssertEqual(library.members.map(\.note), ["The headline face"])
        XCTAssertNil(try library.update(font: own))
        XCTAssertTrue(try library.add(font: own).isCurrent)

        // Shared's file of the name differs: Update from Shared offers it, and says which file it replaces.
        let other = FontCastTests.terminal.appendingPathComponent("SF-Mono-Regular.otf")
        try Data(contentsOf: other).write(to: library.folder(.fonts).appendingPathComponent("SF-Mono-Bold.otf"))
        let update = try XCTUnwrap(try library.update(font: own))
        XCTAssertEqual(update.differing, [own])
        try update.perform()
        XCTAssertEqual(Cast.faces(of: own).map(\.name), ["SFMono-Regular"])
        XCTAssertNil(try library.update(font: own))

        // What is no font is refused, with nothing written.
        XCTAssertThrowsError(try library.add(font: scene))
        let broken = Cast.fontsFolder(of: scene).appendingPathComponent("broken.ttf")
        try "nothing".write(to: broken, atomically: true, encoding: .utf8)
        XCTAssertThrowsError(try library.add(font: broken)) { XCTAssertEqual("\($0)", "broken.ttf is not a font: a font is a font file that is there and reads") }

        // Removing one takes its note with it.
        let removal = PictureRemoval(try XCTUnwrap(Cast.members(of: scene).first { $0.name == "SF-Mono-Bold" }), in: scene)
        XCTAssertEqual(removal.files.map(\.lastPathComponent), ["SF-Mono-Bold.otf", "SF-Mono-Bold.toml"])
        XCTAssertEqual(removal.uses, 0)
    }

    func testTheAssistantTakesAFontFromShared() throws {
        try font("SF-Mono-Bold.otf", into: library.folder(.fonts))
        let answer = try Cast.take("SF-Mono-Bold", into: scene, library: library)
        XCTAssertEqual(answer, "Took the font `SF-Mono-Bold` from the External Cast: `fonts/SF-Mono-Bold.otf` beside the movie. Use it with a `text` shape whose `font` is `SFMono-Bold`.")
        XCTAssertTrue(exists(Cast.fontsFolder(of: scene).appendingPathComponent("SF-Mono-Bold.otf")))
        // The scene's own is the one used the second time.
        let again = try Cast.take("SF-Mono-Bold", into: scene, library: library)
        XCTAssertTrue(again.hasPrefix("The Internal Cast already has `SF-Mono-Bold`, a font at `fonts/SF-Mono-Bold.otf`, which is the one used; nothing was copied."))
        XCTAssertTrue(again.hasSuffix("whose `font` is `SFMono-Bold`."))
    }

    func testABuiltInPlexFileCarriesIBMsLicenseWhereverItIsCopied() throws {
        let plex = try XCTUnwrap(FontCatalog.builtInFolder).appendingPathComponent("IBMPlexSerif-Bold.otf")
        try FileManager.default.createDirectory(at: Cast.fontsFolder(of: scene), withIntermediateDirectories: true)
        let own = Cast.fontsFolder(of: scene).appendingPathComponent("IBMPlexSerif-Bold.otf")
        try FileManager.default.copyItem(at: plex, to: own)

        // Add to Shared carries the license beside it, under a name of its own.
        let add = try library.add(font: own)
        XCTAssertEqual(add.files.map(\.to.lastPathComponent), ["IBMPlexSerif-Bold.otf", "IBM-Plex-LICENSE.txt"])
        try add.perform()
        let shared = library.folder(.fonts).appendingPathComponent("IBM-Plex-LICENSE.txt")
        XCTAssertTrue(FileManager.default.contentsEqual(atPath: shared.path, andPath: try XCTUnwrap(FontCatalog.builtInLicense).path))
        XCTAssertEqual(library.members.map(\.name), ["IBMPlexSerif-Bold"], "the license is no member")

        // Taking it beside another scene carries it again.
        let other = scratch.appendingPathComponent("other/card.liven")
        try FileManager.default.createDirectory(at: other.deletingLastPathComponent(), withIntermediateDirectories: true)
        try "size = [600, 200]\n".write(to: other, atomically: true, encoding: .utf8)
        let answer = try Cast.take("IBMPlexSerif-Bold", into: other, library: library)
        XCTAssertTrue(answer.hasPrefix("Took the font `IBMPlexSerif-Bold` from the External Cast: `fonts/IBMPlexSerif-Bold.otf`, `fonts/IBM-Plex-LICENSE.txt` beside the movie."), answer)

        // A font file that is not Liven's own Plex carries nothing more.
        let mono = try font("SF-Mono-Bold.otf", into: Cast.fontsFolder(of: scene))
        XCTAssertEqual(try library.add(font: mono).files.map(\.to.lastPathComponent), ["SF-Mono-Bold.otf"])
    }

    func testTheAboutPanelCreditsPlexAndItsLicense() throws {
        XCTAssertEqual(AboutCredits.all, [AboutCredits.plex, AboutCredits.motion])
        XCTAssertEqual(AboutCredits.plex.line, "IBM Plex, © IBM Corp., licensed under the SIL Open Font License 1.1.")
        XCTAssertTrue(AboutCredits.plex.line.contains(try XCTUnwrap(AboutCredits.plex.link)))
        let license = try XCTUnwrap(AboutCredits.plex.license)
        XCTAssertTrue(FileManager.default.fileExists(atPath: license.path))
    }

    func testTheAboutPanelCreditsTheBookTheLawsOfMotionApply() throws {
        let credit = AboutCredits.motion
        XCTAssertEqual(credit.line, "Laws of motion after the principles of animation named by Frank Thomas and Ollie Johnston in Disney Animation: The Illusion of Life (1981).")
        XCTAssertNil(credit.link)
        XCTAssertNil(credit.license)
        let title = try XCTUnwrap(credit.italic)
        XCTAssertTrue(credit.line.contains(title))
        // The studio's name is written inside the book's title and nowhere else in the line.
        XCTAssertEqual(credit.line.components(separatedBy: "Disney").count - 1, 1)
        XCTAssertTrue(title.contains("Disney"))
    }

    func testADroppedFontFileJoinsAPartsFonts() throws {
        let outside = try font("SF-Mono-Bold.otf", into: scratch.appendingPathComponent("downloads"))
        XCTAssertEqual(Dropping.read(outside, library: library), .font(outside))

        let folder = library.folder(.fonts)
        guard case .copy(let copy) = Dropping.onPanel(font: outside, into: folder, part: Cast.externalPart) else { return XCTFail("a font file is copied") }
        XCTAssertEqual(copy.destination, folder.appendingPathComponent("SF-Mono-Bold.otf"))
        XCTAssertFalse(exists(copy.destination))
        try copy.perform()
        XCTAssertEqual(Dropping.added(font: copy, to: Cast.externalPart), "Added the font `SF-Mono-Bold` to the External Cast. Use it with a `text` shape whose `font` is `SFMono-Bold`.")
        XCTAssertEqual(library.fonts.map(\.name), ["SF-Mono-Bold"])

        // Dropped again it is there already; a file that is no font is refused.
        XCTAssertEqual(Dropping.onPanel(font: outside, into: folder, part: Cast.externalPart),
                       .nothing("`SF-Mono-Bold` is in the External Cast already. Use it with a `text` shape whose `font` is `SFMono-Bold`."))
        XCTAssertEqual(Dropping.onPanel(font: scene, into: folder, part: Cast.externalPart),
                       .nothing("card.liven is not a font: a font is a font file that is there and reads"))

        // Insert in Scene writes a line of text set in the face.
        let file = try SceneFile(contentsOf: scene)
        let (edit, address) = try XCTUnwrap(Dropping.use(ofFont: "SFMono-Bold", at: nil, in: file, width: 600, height: 200, until: 0, frames: 1, still: true))
        var edited = file
        try edit.make(&edited)
        XCTAssertEqual(edit.name, "Insert Text")
        XCTAssertEqual(address, SceneFile.Address([.key("shape"), .index(0)]))
        XCTAssertEqual(edited.value(at: "shape[0].font") as? String, "SFMono-Bold")
        XCTAssertNil(edited.value(at: "end"))
    }

    /// The library's `fonts/` is where a scene the app opens finds a face it does not carry.
    func testASceneTheAppOpensFindsTheLibrarysFonts() throws {
        try font("SF-Mono-Bold.otf", into: library.folder(.fonts), as: "Renamed.otf")
        try "size = [600, 200]\n\n[[shape]]\nkind = \"text\"\ntext = \"Hi\"\nfont = \"SFMono-Bold\"\nat = [300, 100]\nsize = [200, 60]\n"
            .write(to: scene, atomically: true, encoding: .utf8)
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "liven-fontcast-\(UUID().uuidString)"))
        let settings = Settings(defaults)
        settings.libraryFolder = library.folder
        XCTAssertEqual(settings.options(for: scene).fonts, library.folder(.fonts))
        let opened = try SceneLoad.open(scene, with: settings.options(for: scene)).get()
        XCTAssertEqual(opened.drawing.env.fontCatalog.face(named: "SFMono-Bold")?.place, .library)
        XCTAssertNoThrow(try opened.drawing.image(at: 0, panels: []))
        // With no library the face is not found, and the scene is refused by name.
        XCTAssertThrowsError(try SceneLoad.open(scene, with: OpenOptions()).get()) { XCTAssertTrue("\($0)".contains("no font `SFMono-Bold`")) }
        XCTAssertTrue(Library.Section.allCases.contains(.fonts))
    }
}
