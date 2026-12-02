import CoreGraphics
import Foundation
import ImageIO
import LivenAppCore
import LivenKit
import UniformTypeIdentifiers
import XCTest

/// The Cast's files: which cast members and pictures are members of a scene and of Shared, a member's note kept and
/// written, a picture's copy with its note, and a picture's rename, carried through the scene's paths and undone,
/// and its removal.
final class CastTests: XCTestCase {
    var scratch: URL!
    var scene: URL { scratch.appendingPathComponent("project/card.liven") }
    var project: URL { scratch.appendingPathComponent("project", isDirectory: true) }
    var library: Library { Library(scratch.appendingPathComponent("library", isDirectory: true)) }

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-cast-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func write(_ text: String, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
    }

    func read(_ url: URL) throws -> String { try String(contentsOf: url, encoding: .utf8) }

    func exists(_ url: URL) -> Bool { FileManager.default.fileExists(atPath: url.path) }

    /// A small image of one color, in the format its extension names.
    @discardableResult
    func image(_ url: URL, gray: CGFloat = 0.5) throws -> URL {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let context = try XCTUnwrap(CGContext(data: nil, width: 4, height: 3, bitsPerComponent: 8, bytesPerRow: 0,
                                              space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(gray: gray, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 4, height: 3))
        let type = try XCTUnwrap(UTType(filenameExtension: url.pathExtension))
        let out = try XCTUnwrap(CGImageDestinationCreateWithURL(url as CFURL, type.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(out, try XCTUnwrap(context.makeImage()), nil)
        XCTAssertTrue(CGImageDestinationFinalize(out))
        return url
    }

    let castMember = "[params]\ncolor = \"blue\"\n\n[[shape]]\nkind = \"rect\"\nat = [0, 0]\nsize = [10, 10]\ncolor = \"$color\"\n"

    // MARK: Who is in it

    func testASceneHasItsCastMembersAndItsPicturesAndThoseItsShapesNameElsewhereInItsFolder() throws {
        try write(castMember, to: project.appendingPathComponent("props/my-lamp.toml"))
        try image(project.appendingPathComponent("pictures/logo.png"))
        try image(project.appendingPathComponent("pictures/photo.jpg"))
        try image(project.appendingPathComponent("pictures/logo.heic"))          // a second `logo`: the first by name is the member
        try write("about = \"a note\"\n", to: project.appendingPathComponent("pictures/logo.toml"))
        try write("notes", to: project.appendingPathComponent("pictures/readme.txt"))
        try image(project.appendingPathComponent("art/my-badge.png"))
        try image(scratch.appendingPathComponent("elsewhere/far.png"))
        try write("""
        size = [100, 100]

        [template.art]
        kind = "picture"
        path = "art/my-badge.png"

        [[shape]]
        kind = "picture"
        path = "pictures/logo.png"
        at = [10, 10]
        size = [20, 20]

        [[shape]]
        like = "art"
        at = [40, 40]
        size = [20, 20]

        [[shape]]
        kind = "picture"
        path = "../elsewhere/far.png"
        at = [60, 60]
        size = [20, 20]

        [[shape]]
        kind = "picture"
        path = "art/gone.png"
        at = [80, 80]
        size = [20, 20]
        """, to: scene)

        let members = Cast.members(of: scene)
        XCTAssertEqual(members.map(\.name), ["my-lamp", "logo", "photo", "my-badge"])
        XCTAssertEqual(members.map(\.kind), [.castMember, .picture, .picture, .picture])
        XCTAssertEqual(members[1].file.lastPathComponent, "logo.heic")
        XCTAssertEqual(members[3].file.standardizedFileURL, project.appendingPathComponent("art/my-badge.png").standardizedFileURL)
        XCTAssertEqual(Cast.uses(in: scene).map(\.address.description), ["template.art.path", "shape[0].path", "shape[2].path", "shape[3].path"])
        XCTAssertEqual(Cast.uses(of: project.appendingPathComponent("art/my-badge.png"), in: scene).map(\.address.description), ["template.art.path"])
    }

    func testANewSceneAndAnEmptyLibraryHaveNoMembers() {
        XCTAssertEqual(Cast.members(of: scene), [])
        XCTAssertEqual(library.members, [])
        XCTAssertEqual(library.pictures, [])
    }

    func testSharedIsTheLibrarysCastMembersAndPictures() throws {
        try write(castMember, to: library.folder(.props).appendingPathComponent("my-lamp.toml"))
        try image(library.folder(.pictures).appendingPathComponent("sky.png"))
        XCTAssertEqual(library.members.map(\.name), ["my-lamp", "sky"])
        XCTAssertEqual(library.members.map(\.kind), [.castMember, .picture])
        XCTAssertEqual(library.picture(named: "sky"), library.folder(.pictures).appendingPathComponent("sky.png"))
        XCTAssertNil(library.picture(named: "my-lamp"))
    }

    func testImagesAreWhatImageIOReads() {
        for name in ["a.png", "a.PNG", "a.jpg", "a.jpeg", "a.heic", "a.gif", "a.tiff"] { XCTAssertTrue(Cast.isImage(URL(fileURLWithPath: name)), name) }
        for name in ["a.toml", "a.txt", "a", "a.liven"] { XCTAssertFalse(Cast.isImage(URL(fileURLWithPath: name)), name) }
    }

    // MARK: Notes

    func testACastMembersNoteIsItsAboutWrittenAndClearedAsOneChange() throws {
        let file = project.appendingPathComponent("props/my-lamp.toml")
        try write("# a lantern\n" + castMember, to: file)
        let member = try XCTUnwrap(Cast.castMembers(of: scene).first)
        XCTAssertNil(member.note)

        let set = try Cast.noteChange("  A desk lantern\nwith a shade ", of: member)
        try set.apply()
        XCTAssertEqual(member.note, "A desk lantern with a shade")
        // A root key goes above the first table and the note over it, as every key SceneFile adds there does.
        XCTAssertEqual(try read(file), "about = \"A desk lantern with a shade\"\n\n# a lantern\n" + castMember)
        XCTAssertEqual(try CastMemberFile(contentsOf: file).params, ["color"])
        // The cast member still draws as before with its note in it.
        let use = "size = [100, 100]\n[[shape]]\nprop = \"my-lamp\"\nat = [50, 50]\n"
        try write(use, to: scene)
        XCTAssertNoThrow(try loadDrawing(scene: scene, lenient: false))

        try set.reversed.apply()
        XCTAssertEqual(try read(file), "# a lantern\n" + castMember)

        try set.apply()
        try Cast.noteChange("", of: member).apply()
        XCTAssertNil(member.note)
        XCTAssertNil(try SceneFile(contentsOf: file).value(at: "about"))
    }

    func testAPicturesNoteIsAFileBesideItThereOnlyWhileItHasOne() throws {
        let photo = try image(project.appendingPathComponent("pictures/photo.png"))
        let member = CastMember(name: "photo", kind: .picture, file: photo)
        let noteFile = project.appendingPathComponent("pictures/photo.toml")
        XCTAssertEqual(member.noteFile, noteFile)
        XCTAssertNil(member.note)

        let set = try Cast.noteChange("The team at the lake, \"2024\"", of: member)
        XCTAssertNil(set.before)
        try set.apply()
        XCTAssertEqual(member.note, "The team at the lake, \"2024\"")
        XCTAssertEqual(Array(try SceneFile(contentsOf: noteFile).values.keys), ["about"])
        // A note file is no picture, and the picture is still the one member of its name.
        XCTAssertEqual(Cast.pictures(of: scene).map(\.name), ["photo"])

        let clear = try Cast.noteChange(nil, of: member)
        try clear.apply()
        XCTAssertFalse(exists(noteFile))
        try clear.reversed.apply()
        XCTAssertEqual(member.note, "The team at the lake, \"2024\"")

        // A change made over a file that moved since is refused, and writes nothing.
        try write("about = \"by hand\"\n", to: noteFile)
        XCTAssertThrowsError(try clear.apply())
        XCTAssertEqual(member.note, "by hand")
    }

    // MARK: Copies

    func testAPicturesCopyCarriesItsNoteAndSaysWhatDiffers() throws {
        let photo = try image(project.appendingPathComponent("pictures/photo.png"))
        try write("about = \"the lake\"\n", to: Cast.noteFile(of: photo))

        let add = try library.add(picture: photo)
        XCTAssertEqual(add.name, "photo")
        XCTAssertEqual(add.files.map(\.to.lastPathComponent), ["photo.png", "photo.toml"])
        XCTAssertEqual(add.differing, [])
        try add.perform()
        XCTAssertEqual(library.pictures.map(\.name), ["photo"])
        XCTAssertEqual(library.pictures.first?.note, "the lake")
        XCTAssertTrue(add.isCurrent)
        XCTAssertNil(try library.update(picture: photo))

        // The library's copy changes; Update from Shared says which of the scene's files it would replace.
        let shared = library.folder(.pictures).appendingPathComponent("photo.png")
        try image(shared, gray: 0.9)
        try write("about = \"the lake at dusk\"\n", to: Cast.noteFile(of: shared))
        let update = try XCTUnwrap(try library.update(picture: photo))
        XCTAssertEqual(update.differing, [photo, Cast.noteFile(of: photo)])
        try update.perform()
        XCTAssertEqual(CastMember(name: "photo", kind: .picture, file: photo).note, "the lake at dusk")
        XCTAssertTrue(FileManager.default.contentsEqual(atPath: shared.path, andPath: photo.path))

        // A picture with no note copies alone, and a file that is no image is refused.
        let plain = try image(project.appendingPathComponent("pictures/plain.jpg"))
        XCTAssertEqual(try PictureCopy(of: plain, into: library.folder(.pictures)).files.count, 1)
        XCTAssertThrowsError(try PictureCopy(of: project.appendingPathComponent("pictures/photo.toml"), into: library.folder(.pictures)))
        XCTAssertThrowsError(try PictureCopy(of: project.appendingPathComponent("pictures/none.png"), into: library.folder(.pictures)))
    }

    // MARK: Rename and removal

    func testARenameCarriesEveryPathThatNamesItAndItsNoteAndIsUndoneAsOne() throws {
        let photo = try image(project.appendingPathComponent("pictures/photo.png"))
        try write("about = \"the lake\"\n", to: Cast.noteFile(of: photo))
        try image(project.appendingPathComponent("pictures/other.png"))
        let text = """
        size = [100, 100]

        # the lake, twice
        [[shape]]
        kind = "picture"
        path = "pictures/photo.png"
        at = [10, 10]
        size = [20, 20]

        [[shape]]
        kind = "picture"
        path = "./pictures/photo.png"
        at = [40, 40]
        size = [20, 20]

        [[shape]]
        kind = "picture"
        path = "pictures/other.png"
        at = [70, 70]
        size = [20, 20]

        """
        try write(text, to: scene)
        let member = try XCTUnwrap(Cast.pictures(of: scene).first { $0.name == "photo" })

        let rename = try PictureRename(member, to: " lake ", in: scene)
        XCTAssertEqual(rename.new, "lake")
        XCTAssertEqual(rename.uses, 2)
        XCTAssertEqual(rename.moves.map(\.to.lastPathComponent), ["lake.png", "lake.toml"])
        try rename.perform()
        XCTAssertEqual(Cast.pictures(of: scene).map(\.name), ["lake", "other"])
        XCTAssertEqual(rename.renamed.note, "the lake")
        let after = try read(scene)
        XCTAssertEqual(after, text.replacingOccurrences(of: "\"pictures/photo.png\"", with: "\"pictures/lake.png\"")
            .replacingOccurrences(of: "\"./pictures/photo.png\"", with: "\"./pictures/lake.png\""))
        XCTAssertNoThrow(try loadDrawing(scene: scene, lenient: false))

        try rename.undo()
        XCTAssertEqual(try read(scene), text)
        XCTAssertTrue(exists(photo))
        XCTAssertTrue(exists(Cast.noteFile(of: photo)))
        XCTAssertFalse(exists(project.appendingPathComponent("pictures/lake.png")))
    }

    func testARenameIsRefusedForANameThatIsTakenOrCannotBeOne() throws {
        let photo = try image(project.appendingPathComponent("pictures/photo.png"))
        try image(project.appendingPathComponent("pictures/other.jpg"))
        try write("about = \"x\"\n", to: project.appendingPathComponent("pictures/noted.toml"))
        try write("size = [100, 100]\n", to: scene)
        let member = CastMember(name: "photo", kind: .picture, file: photo)
        for typed in ["other", "noted", "photo", "", "  ", ".hidden", "a/b", "a:b"] {
            XCTAssertThrowsError(try PictureRename(member, to: typed, in: scene), typed)
        }
        // A picture no path names is renamed with no change to the scene.
        let rename = try PictureRename(member, to: "fresh", in: scene)
        XCTAssertNil(rename.scene)
        try rename.perform()
        XCTAssertTrue(exists(project.appendingPathComponent("pictures/fresh.png")))
        XCTAssertEqual(try read(scene), "size = [100, 100]\n")
    }

    func testASharedPictureIsRenamedWithNoSceneAndItsFilesMoveBackAlone() throws {
        let logo = try image(library.folder(.pictures).appendingPathComponent("logo.png"))
        try write("about = \"the mark\"\n", to: Cast.noteFile(of: logo))
        let rename = try PictureRename(CastMember(name: "logo", kind: .picture, file: logo), to: "mark", in: nil)
        XCTAssertNil(rename.scene)
        XCTAssertEqual(rename.uses, 0)
        try rename.moveFiles()
        XCTAssertEqual(library.members.map(\.name), ["mark"])
        XCTAssertEqual(library.members.first?.note, "the mark")
        try rename.moveBack()
        XCTAssertEqual(library.members.map(\.name), ["logo"])
        XCTAssertEqual(library.members.first?.note, "the mark")
    }

    func testARemovalTakesItsNoteAndCountsItsUses() throws {
        let photo = try image(project.appendingPathComponent("pictures/photo.png"))
        try write("about = \"the lake\"\n", to: Cast.noteFile(of: photo))
        try write("size = [100, 100]\n[[shape]]\nkind = \"picture\"\npath = \"pictures/photo.png\"\nat = [10, 10]\nsize = [20, 20]\n", to: scene)
        let removal = PictureRemoval(CastMember(name: "photo", kind: .picture, file: photo), in: scene)
        XCTAssertEqual(removal.files.map(\.lastPathComponent), ["photo.png", "photo.toml"])
        XCTAssertEqual(removal.uses, 1)
        try removal.perform()
        XCTAssertFalse(exists(photo))
        XCTAssertFalse(exists(Cast.noteFile(of: photo)))
        XCTAssertEqual(Cast.pictures(of: scene), [])
    }

    // MARK: Taking a member of Shared

    /// A cast member of the library's that draws `art/my-lamp.png` beside it.
    let lampCastMember = "[[shape]]\nkind = \"picture\"\npath = \"art/my-lamp.png\"\nat = [0, 0]\nsize = [10, 10]\n"

    func testTakingASharedCastMemberCopiesItWithThePictureItDraws() throws {
        try write(lampCastMember, to: library.folder(.props).appendingPathComponent("my-lamp.toml"))
        try image(library.folder(.props).appendingPathComponent("art/my-lamp.png"))
        let answer = try Cast.take("my-lamp", into: scene, library: library)
        XCTAssertEqual(answer, "Took the cast member `my-lamp` from the External Cast: `props/my-lamp.toml`, `props/art/my-lamp.png` beside the movie. Use it with a `[[shape]]` entry whose `cast-member` is `my-lamp`.")
        XCTAssertEqual(try read(project.appendingPathComponent("props/my-lamp.toml")), lampCastMember)
        XCTAssertTrue(exists(project.appendingPathComponent("props/art/my-lamp.png")))
        XCTAssertEqual(Cast.castMembers(of: scene).map(\.name), ["my-lamp"])
    }

    func testTakingASharedPictureCopiesItWithItsNoteAndGivesThePathToWrite() throws {
        try image(library.folder(.pictures).appendingPathComponent("logo.png"))
        try write("about = \"the round logo\"\n", to: library.folder(.pictures).appendingPathComponent("logo.toml"))
        let answer = try Cast.take(" logo ", into: scene, library: library)
        XCTAssertEqual(answer, "Took the picture `logo` from the External Cast: `pictures/logo.png`, `pictures/logo.toml` beside the movie. Use it with a `picture` shape whose `path` is `pictures/logo.png`.")
        XCTAssertEqual(Cast.pictures(of: scene).first?.note, "the round logo")
    }

    func testANameTheSceneAlreadyHasIsTheOneUsedAndNothingIsCopied() throws {
        let shared = try image(library.folder(.pictures).appendingPathComponent("logo.png"), gray: 0.2)
        let own = try image(project.appendingPathComponent("pictures/logo.png"), gray: 0.8)
        let before = try Data(contentsOf: own)
        let answer = try Cast.take("logo", into: scene, library: library)
        XCTAssertEqual(answer, "The Internal Cast already has `logo`, a picture at `pictures/logo.png`, which is the one used; nothing was copied. The External Cast's `logo` differs from it and was left in the library. Use it with a `picture` shape whose `path` is `pictures/logo.png`.")
        XCTAssertEqual(try Data(contentsOf: own), before)
        // The same bytes say nothing about Shared's; a cast member of the scene's under the name is used without a library.
        try FileManager.default.removeItem(at: own)
        try FileManager.default.copyItem(at: shared, to: own)
        XCTAssertFalse(try Cast.take("logo", into: scene, library: library).contains("Shared's"))
        try write(castMember, to: project.appendingPathComponent("props/my-lamp.toml"))
        XCTAssertEqual(try Cast.take("my-lamp", into: scene, library: nil), "The Internal Cast already has `my-lamp`, a cast member at `props/my-lamp.toml`, which is the one used; nothing was copied. Use it with a `[[shape]]` entry whose `cast-member` is `my-lamp`.")
    }

    func testANameNotInSharedIsRefused() throws {
        try write(castMember, to: library.folder(.props).appendingPathComponent("my-lamp.toml"))
        XCTAssertThrowsError(try Cast.take("ghost", into: scene, library: library)) { error in
            XCTAssertEqual("\(error)", "The External Cast has no member named `ghost`")
        }
        XCTAssertThrowsError(try Cast.take("my-lamp", into: scene, library: nil)) { error in
            XCTAssertEqual("\(error)", "there is no library, so the External Cast has no `my-lamp`")
        }
        XCTAssertThrowsError(try Cast.take("../my-lamp", into: scene, library: library))
        XCTAssertFalse(exists(project.appendingPathComponent("props")))
    }

    func testATakeThatWouldReplaceADifferentFileBesideTheSceneWritesNothing() throws {
        try write(lampCastMember, to: library.folder(.props).appendingPathComponent("my-lamp.toml"))
        try image(library.folder(.props).appendingPathComponent("art/my-lamp.png"), gray: 0.2)
        try image(project.appendingPathComponent("props/art/my-lamp.png"), gray: 0.9)
        XCTAssertThrowsError(try Cast.take("my-lamp", into: scene, library: library)) { error in
            XCTAssertEqual("\(error)", "`my-lamp` was not taken: it would replace `props/art/my-lamp.png` beside the movie, which differs from the External Cast's; nothing was written")
        }
        XCTAssertFalse(exists(project.appendingPathComponent("props/my-lamp.toml")))
    }
}
