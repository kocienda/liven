import Foundation
import LivenAppCore
import LivenKit
import XCTest

/// The cast members Liven carries as the Cast's third part, Built In: listed after This Scene and Shared wherever the cast
/// is, less any the scene has its own cast member of by name; used by name with nothing copied; and named to the assistant.
final class BuiltInCastTests: XCTestCase {
    var scratch: URL!
    var scene: URL { scratch.appendingPathComponent("project/card.liven") }
    var project: URL { scratch.appendingPathComponent("project", isDirectory: true) }
    var library: Library { Library(scratch.appendingPathComponent("library", isDirectory: true)) }

    let castMember = "about = \"a lantern\"\n[params]\n\n[[shape]]\nkind = \"rect\"\nat = [0, 0]\nsize = [10, 10]\ncolor = \"blue\"\n"

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-builtin-cast-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        try "size = [960, 540]\n".write(to: scene, atomically: true, encoding: .utf8)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func write(_ text: String, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
    }

    func testTheBuiltInsAreMembersWithTheirNotesAndTheirStylesFiles() throws {
        let members = Cast.builtIns(besides: scene)
        XCTAssertEqual(members.map(\.name), BuiltInCastMembers.names)
        let flamingo = try XCTUnwrap(members.first { $0.name == "flamingo" })
        XCTAssertEqual(flamingo.kind, .castMember)
        XCTAssertTrue(flamingo.builtIn)
        // A carried member is a real file, in its style's cast in the engine's bundle.
        XCTAssertTrue(FileManager.default.fileExists(atPath: flamingo.file.path))
        XCTAssertEqual(StyleFolder.holding(member: flamingo.file)?.name, "neomod", "the fallback's flamingo is Neomod's, the first of the chain")
        XCTAssertEqual(Cast.builtInName(of: flamingo.file), "flamingo")
        XCTAssertEqual(Cast.builtInText(of: flamingo.file), BuiltInCastMembers.text("flamingo"))
        XCTAssertTrue(try XCTUnwrap(flamingo.note).hasPrefix("a flamingo in the Neomod manner"))
        // A file of the name anywhere else is not the built-in.
        XCTAssertNil(Cast.builtInName(of: project.appendingPathComponent("props/flamingo.toml")))
        XCTAssertFalse(CastMember(name: "flamingo", kind: .castMember, file: project.appendingPathComponent("props/flamingo.toml")).builtIn)
    }

    /// In a scene drawn in `neomod`, Built In lists Neomod's own members as its files, which now cover every built-in
    /// name, less a cast member the scene has its own of; a scene in another look lists the fallback's alone.
    func testANeomodSceneListsNeomodsMembers() throws {
        try write("size = [960, 540]\n[style]\nname = \"neomod\"\n", to: scene)
        try write(castMember, to: project.appendingPathComponent("props/gear.toml"))
        let members = Cast.builtIns(besides: scene)
        let ours = ["adult", "arrow", "boy", "butterfly", "cat", "chat", "check", "chip", "clock", "clownfish", "code", "cross", "crow", "document", "dog", "duck", "dude", "elder", "face", "flamingo", "folder", "frog", "gal", "gent", "girl", "grandma", "grandpa", "heart", "horse", "hummingbird", "kid", "lady", "laptop", "lock", "neighbor", "neighbor-man", "neighbor-woman", "owl", "rabbit", "relative", "robot", "rocket", "rooster", "snake", "turtle", "wallaby"]
        for name in ours {
            let member = try XCTUnwrap(members.first { $0.name == name }, name)
            XCTAssertEqual(StyleFolder.holding(member: member.file)?.name, "neomod", name)
            XCTAssertTrue(member.builtIn, name)
            XCTAssertEqual(Cast.builtInName(of: member.file), name)
            XCTAssertEqual(Cast.builtInFile(named: name, scene: scene), member.file)
            XCTAssertTrue(try XCTUnwrap(member.note, name).contains("in the Neomod manner"), name)
        }
        XCTAssertFalse(members.contains { $0.name == "gear" }, "the movie's own gear is the one it draws")
        XCTAssertFalse(members.contains { StyleFolder.holding(member: $0.file)?.name != "neomod" }, "neomod holds every built-in name, so none is the fallback chain's")
        // The gear is a built-in name too, so the scene's own gear keeps it out of the listing in every look.
        let theirs = BuiltInCastMembers.names.filter { $0 != "gear" }
        XCTAssertEqual(Set(members.map(\.name)), Set(theirs + ours))

        try write("size = [960, 540]\n[style]\nname = \"tug\"\n", to: scene)
        XCTAssertEqual(Cast.builtIns(besides: scene).map(\.name), theirs)
        XCTAssertEqual(StyleFolder.holding(member: Cast.builtInFile(named: "clock", scene: scene))?.name, "neomod", "a look with no cast draws the fallback chain's")
    }

    /// The three parts in order, and a scene's own cast member of a built-in's name listed under This Scene alone.
    func testTheCastListsThreePartsInOrderAndTheScenesOwnOnce() throws {
        try write(castMember, to: project.appendingPathComponent("props/my-lamp.toml"))
        try write(castMember, to: library.folder(.props).appendingPathComponent("my-badge.toml"))
        let cast = CastList.read(scene: scene, library: library)
        XCTAssertEqual(cast.entries.map(\.part), [.scene, .shared] + BuiltInCastMembers.names.map { _ in .builtIn })
        XCTAssertEqual(cast.names, ["my-lamp", "my-badge"] + BuiltInCastMembers.names)

        try write(castMember, to: project.appendingPathComponent("props/flamingo.toml"))
        let shadowed = CastList.read(scene: scene, library: library)
        XCTAssertEqual(shadowed.entries.filter { $0.name == "flamingo" }.map(\.part), [.scene])
        XCTAssertTrue(Cast.builtIns(besides: scene).allSatisfy { $0.name != "flamingo" })
        // With no scene, Built In is every built-in.
        XCTAssertEqual(CastList.read(scene: nil, library: nil).entries.map(\.name), BuiltInCastMembers.names)
    }

    func testTheCastListsLinesNameBuiltInAndItsNote() throws {
        let text = try XCTUnwrap(CastList.read(scene: scene, library: nil).text)
        XCTAssertTrue(text.contains("the Built-In Cast's are the cast members Liven carries, which a movie uses by name with nothing to take"), text)
        XCTAssertTrue(text.contains("\n- `flamingo`: cast member, Built-In Cast; a flamingo in the Neomod manner"), text)
        // `#flamingo` names it, as a built-in with no path.
        let named = CastList.read(scene: scene, library: nil).named(inHash: "put #flamingo on the left")
        XCTAssertEqual(named.map(\.entry.part), [.builtIn])
        XCTAssertNil(named.first?.entry.path)
    }

    func testTheCompletionOffersBuiltInAsItsThirdSectionWithAPicture() throws {
        try write(castMember, to: project.appendingPathComponent("props/my-lamp.toml"))
        let completion = CastCompletion(scene: scene, library: nil)
        XCTAssertEqual(completion.sections, ["Internal Cast", "External Cast", "Built-In Cast"])
        let items = completion.items()
        XCTAssertEqual(items.map(\.section), ["Internal Cast"] + BuiltInCastMembers.names.map { _ in "Built-In Cast" })
        let flamingo = try XCTUnwrap(items.first { $0.name == "flamingo" })
        XCTAssertTrue(flamingo.detail.hasPrefix("cast member · a flamingo"), flamingo.detail)
        XCTAssertTrue(completion.knows("flamingo"))
        XCTAssertEqual(completion.previewFrames(for: flamingo, side: 32, scale: 2).count, 1, "the built-in is drawn from its text")
    }

    func testInsertCastMemberListsThreeRunsAndABuiltInIsUsedByNameWithNothingCopied() throws {
        XCTAssertEqual(Inserting.castMembers(scene: scene, library: nil).map { $0.map(\.name) }, [BuiltInCastMembers.names])
        try write(castMember, to: project.appendingPathComponent("props/my-lamp.toml"))
        try write(castMember, to: library.folder(.props).appendingPathComponent("my-badge.toml"))
        let runs = Inserting.castMembers(scene: scene, library: library)
        XCTAssertEqual(runs.map { $0.map(\.name) }, [["my-lamp"], ["my-badge"], BuiltInCastMembers.names])

        let flamingo = try XCTUnwrap(runs[2].first { $0.name == "flamingo" })
        XCTAssertEqual(try Library.take(flamingo.file, into: scene), .builtIn("flamingo"))
        XCTAssertEqual(try Library.take(flamingo.file, into: scene).name, "flamingo")
        XCTAssertFalse(FileManager.default.fileExists(atPath: project.appendingPathComponent("props/flamingo.toml").path))
        // Insert writes a use by name, and the scene draws it.
        XCTAssertNil(try Dropping.motion(of: flamingo.file, in: scene, styles: nil), "the flamingo stands still")
        var file = try SceneFile(contentsOf: scene)
        let (edit, address) = Dropping.use(of: "flamingo", at: (x: 480, y: 270), in: file, until: 0, frames: 1, still: true, motion: nil)
        try edit.make(&file)
        XCTAssertTrue(file.text.contains("[[shape]]\ncast-member = \"flamingo\"\nat = [480, 270]\n"), file.text)
        XCTAssertEqual(address, SceneFile.Address([.key("shape"), .index(0)]))
        try file.text.write(to: scene, atomically: true, encoding: .utf8)
        XCTAssertNoThrow(try loadDrawing(scene: scene))

        // The scene's own cast member of the name is the one used, and the built-in is no longer offered.
        try write(castMember, to: project.appendingPathComponent("props/flamingo.toml"))
        guard case .own = try Library.take(flamingo.file, into: scene) else { return XCTFail("not the movie's own") }
        XCTAssertFalse(Inserting.castMembers(scene: scene, library: library).joined().contains { $0.file == flamingo.file })
    }

    func testTakingABuiltInsNameSaysItIsUsedByNameAndCopiesNothing() throws {
        let answer = try Cast.take("flamingo", into: scene, library: library)
        XCTAssertTrue(answer.hasPrefix("`flamingo` is a built-in cast member, which Liven carries"), answer)
        XCTAssertTrue(answer.contains("whose `cast-member` is `flamingo`"), answer)
        XCTAssertFalse(FileManager.default.fileExists(atPath: project.appendingPathComponent("props").path))
    }

    /// A built-in dragged from the Cast onto the canvas is its file in its style's cast, a cast member.
    func testABuiltInsStandInFileDroppedOnASceneIsACastMember() {
        let cat = Cast.builtInFile(named: "cat")
        XCTAssertEqual(Dropping.read(cat, library: nil), .castMember(cat))
        // A name Liven carries nothing of is no built-in, and is refused as a file that does not read.
        let none = BuiltInCastMembers.folder.appendingPathComponent("my-unicorn.toml")
        guard case .refused = Dropping.read(none, library: nil) else { return XCTFail("a file that is not there was taken") }
    }

    /// A use of a built-in is read from the built-in's text, so its params show; the scene's own of the name is read
    /// from its file.
    func testAUseOfABuiltInReadsItsParamsFromItsText() throws {
        let source = Params.source(of: "face", sceneAt: scene)
        XCTAssertEqual(source, Cast.builtInFile(named: "face"))
        XCTAssertEqual(Params.declared(in: try Params.read(source)).map(\.name), ["paint"])
        // A name that is no built-in is its file beside the scene, there or not.
        XCTAssertEqual(Params.source(of: "my-lamp", sceneAt: scene), project.appendingPathComponent("props/my-lamp.toml"))

        try write(castMember, to: project.appendingPathComponent("props/face.toml"))
        let own = Params.source(of: "face", sceneAt: scene)
        XCTAssertEqual(own, project.appendingPathComponent("props/face.toml"))
        XCTAssertEqual(Params.declared(in: try Params.read(own)).map(\.name), [])
    }

    /// Save As… carries nothing for a built-in and leaves nothing behind for it: the copy uses it by name too.
    func testACopyOfASceneLeavesNothingBehindForABuiltIn() throws {
        try "size = [960, 540]\n\n[[shape]]\ncast-member = \"cat\"\nat = [480, 270]\n\n[[shape]]\ncast-member = \"gone\"\nat = [100, 100]\n".write(to: scene, atomically: true, encoding: .utf8)
        let to = scratch.appendingPathComponent("elsewhere/card.liven")
        let copy = try SaveAsCopy.saveAs(scene, to: to, styles: nil)
        XCTAssertTrue(copy.files.isEmpty)
        XCTAssertEqual(copy.left.count, 1, "\(copy.left)")
        XCTAssertTrue(copy.left[0].hasPrefix("the cast member `gone` is not there"), copy.left[0])
    }

    /// A use copied by `each` names its cast member from the list's items: Save As… reads each name the copies fill in,
    /// carries the scene's own, uses a built-in by name, and never looks for a cast member called `$item`.
    func testACopyOfASceneFillsAUsesCastMemberNameFromItsEach() throws {
        try write(castMember, to: project.appendingPathComponent("props/my-lamp.toml"))
        let text = """
        size = [960, 540]

        [data]
        things = ["cat", "my-lamp"]

        [[data.heroes]]
        name = "dog"
        gesture = "wave"

        [[data.heroes]]
        name = "gone"
        gesture = "wave"

        [group.belt]
        at = [0, 0]
        each = "things"

        [[shape]]
        cast-member = "$item"
        in = "belt"
        at = [0, 0]

        [[shape]]
        cast-member = "$name"
        each = "heroes"
        at = [480, 270]

        """
        try text.write(to: scene, atomically: true, encoding: .utf8)
        let to = scratch.appendingPathComponent("elsewhere/card.liven")
        let copy = try SaveAsCopy.saveAs(scene, to: to, styles: nil)
        XCTAssertEqual(copy.files.map(\.to.lastPathComponent), ["my-lamp.toml"])
        XCTAssertEqual(copy.left.count, 1, "\(copy.left)")
        XCTAssertTrue(copy.left[0].hasPrefix("the cast member `gone` is not there"), copy.left[0])
    }

    func testBothConnectionsAreToldABuiltInIsUsedByName() {
        XCTAssertTrue(ClaudeCode.casting(Manner.fallback).contains("A member of the Built-In Cast is a cast member Liven carries"))
        XCTAssertTrue(ClaudeCode.casting(Manner.fallback).contains("`label = true`"))
    }
}
