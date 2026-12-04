import Foundation
import LivenAppCore
import LivenKit
import XCTest

final class AuditionTests: XCTestCase {
    private var folder: URL!
    private var scene: URL!
    private var library: URL!
    private var store: AuditionStore!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("audition-\(UUID().uuidString)", isDirectory: true)
        let movie = folder.appendingPathComponent("movie", isDirectory: true)
        library = folder.appendingPathComponent("library", isDirectory: true)
        try FileManager.default.createDirectory(at: movie.appendingPathComponent("props"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: library.appendingPathComponent("props"), withIntermediateDirectories: true)
        scene = movie.appendingPathComponent("movie.liven")
        try "size = [400, 400]\n".write(to: scene, atomically: true, encoding: .utf8)
        store = AuditionStore(root: folder.appendingPathComponent("Auditions", isDirectory: true))
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: folder)
    }

    private func write(_ text: String, _ file: URL) throws {
        try text.write(to: file, atomically: true, encoding: .utf8)
    }

    private func read(_ file: URL) -> String? { try? String(contentsOf: file, encoding: .utf8) }

    private func own(_ name: String, _ text: String) throws -> CastMember {
        let file = Library.propsFolder(of: scene).appendingPathComponent("\(name).toml")
        try write(text, file)
        return CastMember(name: name, kind: .castMember, file: file)
    }

    func testAPinnedMemberIsChangedByAWriteAndKeepMakesNowItsBefore() throws {
        let cup = try own("cup", "label = \"Cup\"\n")
        var audition = Audition(scene: scene)
        XCTAssertTrue(audition.pin(cup, part: .scene))
        XCTAssertFalse(audition.pin(cup, part: .scene), "a member already on keeps its Before")
        XCTAssertEqual(audition.changed, [])

        try write("label = \"Mug\"\n", cup.file)
        XCTAssertEqual(audition.changed.map(\.name), ["cup"])
        XCTAssertEqual(audition.member(at: cup.file)?.before, "label = \"Cup\"\n")
        XCTAssertEqual(audition.member(at: cup.file)?.now, "label = \"Mug\"\n")

        audition.keep(cup.file)
        XCTAssertEqual(audition.changed, [])
        XCTAssertEqual(audition.member(at: cup.file)?.before, "label = \"Mug\"\n")
        // Discard after Keep puts back what was kept, not what came on.
        try write("label = \"Jug\"\n", cup.file)
        try audition.discard(cup.file)
        XCTAssertEqual(read(cup.file), "label = \"Mug\"\n")
    }

    func testDiscardWritesBeforeBackAsOneWriteAndIsRefusedOverAChangeSinceRead() throws {
        let cup = try own("cup", "a\n")
        var audition = Audition(scene: scene)
        audition.pin(cup, part: .scene)
        try write("b\n", cup.file)
        let write = try XCTUnwrap(audition.member(at: cup.file)?.discarding)
        XCTAssertEqual(write, FileWrite(file: cup.file, before: "b\n", after: "a\n"))
        try self.write("c\n", cup.file)
        XCTAssertThrowsError(try write.apply(), "the file changed between reading and writing")
        XCTAssertEqual(read(cup.file), "c\n")
        try audition.discard(cup.file)
        XCTAssertEqual(read(cup.file), "a\n")
        XCTAssertEqual(audition.changed, [])
    }

    func testAMemberMadeNewOnAuditionDrawsNothingBeforeAndDiscardRemovesIt() throws {
        let file = Library.propsFolder(of: scene).appendingPathComponent("kite.toml")
        var audition = Audition(scene: scene)
        XCTAssertTrue(audition.pinNew(name: "kite", file: file))
        XCTAssertEqual(audition.changed, [], "nothing written yet is nothing changed")
        try write("label = \"Kite\"\n", file)
        let member = try XCTUnwrap(audition.member(at: file))
        XCTAssertNil(member.before)
        XCTAssertTrue(member.changed)
        try audition.discard(file)
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
    }

    func testAnExternalMemberIsEditedInTheLibraryInPlaceAndSaysItReachesEveryMovie() throws {
        let file = library.appendingPathComponent("props/lamp.toml")
        try write("a\n", file)
        var audition = Audition(scene: scene)
        audition.pin(CastMember(name: "lamp", kind: .castMember, file: file), part: .shared)
        let member = try XCTUnwrap(audition.member(at: file))
        XCTAssertEqual(member.file, file)
        XCTAssertNotNil(member.reach)
        try write("b\n", file)
        try audition.discard(file)
        XCTAssertEqual(read(file), "a\n")
        var ownOnly = Audition(scene: scene)
        ownOnly.pin(try own("cup", "x"), part: .scene)
        XCTAssertNil(ownOnly.members.first?.reach)
    }

    func testABuiltInIsCopiedBesideTheMovieAtItsFirstChangeAndDiscardRemovesTheCopy() throws {
        let name = try XCTUnwrap(StyleCast.fallback.names.first)
        let carried = Cast.builtInFile(named: name)
        let text = try XCTUnwrap(Cast.builtInText(of: carried))
        var audition = Audition(scene: scene)
        audition.pin(CastMember(name: name, kind: .castMember, file: carried), part: .builtIn)
        let copy = Library.propsFolder(of: scene).appendingPathComponent("\(name).toml")
        let member = try XCTUnwrap(audition.member(at: copy))
        XCTAssertEqual(member.builtIn, carried)
        XCTAssertEqual(member.before, text)
        XCTAssertEqual(member.now, text, "with no copy yet, Now is the built-in's own")
        XCTAssertFalse(FileManager.default.fileExists(atPath: copy.path))

        let writes = try audition.copyBuiltIns()
        XCTAssertEqual(writes, [FileWrite(file: copy, before: nil, after: text)])
        XCTAssertEqual(read(copy), text)
        XCTAssertEqual(audition.changed, [], "a copy of the same bytes is no change")
        XCTAssertEqual(try audition.copyBuiltIns(), [], "a copy already made is not made again")

        try write(text + "\n# changed\n", copy)
        XCTAssertEqual(audition.changed.map(\.name), [name])
        try audition.discard(copy)
        XCTAssertFalse(FileManager.default.fileExists(atPath: copy.path))
        XCTAssertEqual(Cast.builtInText(of: carried), text, "the carried file is never written")
        XCTAssertEqual(audition.changed, [])
    }

    func testABuiltInTakenOffUnchangedLeavesNoCopyBesideTheMovie() throws {
        let name = try XCTUnwrap(StyleCast.fallback.names.first)
        let carried = Cast.builtInFile(named: name)
        var audition = Audition(scene: scene)
        audition.pin(CastMember(name: name, kind: .castMember, file: carried), part: .builtIn)
        let copy = Library.propsFolder(of: scene).appendingPathComponent("\(name).toml")
        try audition.copyBuiltIns()
        XCTAssertTrue(FileManager.default.fileExists(atPath: copy.path))
        try audition.takeOff(copy)
        XCTAssertFalse(FileManager.default.fileExists(atPath: copy.path), "a copy a turn made and nothing changed is not left to stand in for the built-in")
        XCTAssertEqual(audition.members, [])

        let cup = try own("cup", "a\n")
        audition.pin(cup, part: .scene)
        try audition.takeOff(cup.file)
        XCTAssertEqual(read(cup.file), "a\n", "an unchanged member of the movie's own is left as it is")
    }

    func testADropSortsMembersOfTheCastFromStraysAndOtherFiles() throws {
        let cup = try own("cup", "label = \"Cup\"\n")
        let shared = library.appendingPathComponent("props/lamp.toml")
        try write("label = \"Lamp\"\n", shared)
        let lamp = CastMember(name: "lamp", kind: .castMember, file: shared)
        let name = try XCTUnwrap(StyleCast.fallback.names.first)
        let carried = Cast.builtInFile(named: name)
        let builtIn = CastMember(name: name, kind: .castMember, file: carried)
        let stray = folder.appendingPathComponent("elsewhere/props/kite.toml")
        let script = folder.appendingPathComponent("script.md")
        let dropped = [script, cup.file, stray, shared, carried, cup.file]
        let sorted = Audition.arrivals(dropped, scene: [cup], shared: [lamp], builtIn: [builtIn]) { $0 == stray }
        XCTAssertEqual(sorted.members, [Audition.Arrival(member: cup, part: .scene), Audition.Arrival(member: lamp, part: .shared),
                                        Audition.Arrival(member: builtIn, part: .builtIn)], "in drop order, each once")
        XCTAssertEqual(sorted.strays, [stray], "a member's file in no part of the cast is not put on")
        XCTAssertEqual(sorted.others, [script], "any other file goes where the window sends it")

        let audition = Audition(scene: scene)
        XCTAssertEqual(audition.editedFile(of: builtIn, part: .builtIn), Library.propsFolder(of: scene).appendingPathComponent("\(name).toml"))
        XCTAssertEqual(audition.editedFile(of: lamp, part: .shared), shared, "the library's member is edited in place")
    }

    func testTheRosterIsReadBackFromItsKeptBytesAlone() throws {
        let cup = try own("cup", "a\n")
        let file = Library.propsFolder(of: scene).appendingPathComponent("kite.toml")
        var audition = Audition(scene: scene)
        audition.pin(cup, part: .scene)
        audition.pinNew(name: "kite", file: file)
        try store.save(audition)
        try write("b\n", cup.file)

        var back = store.load(scene)
        XCTAssertEqual(back, audition)
        XCTAssertEqual(back.member(at: cup.file)?.before, "a\n", "Before survives from the kept bytes alone")
        XCTAssertEqual(back.changed.map(\.name), ["cup"])
        try back.discard(cup.file)
        XCTAssertEqual(read(cup.file), "a\n")

        XCTAssertEqual(store.load(folder.appendingPathComponent("other.liven")).members, [])
        back.remove(cup.file)
        back.remove(file)
        try store.save(back)
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.folder(for: scene).path), "an empty roster keeps nothing")
    }
}
