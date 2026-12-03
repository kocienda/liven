import XCTest
@testable import LivenAppCore

/// What a prompt sent while the Audition is up tells the model: the members on audition with their files and parts,
/// the Audition's picture in the Stage frame's place, and past six members the rest by name.
final class AuditionContextTests: XCTestCase {
    private let folder = URL(fileURLWithPath: "/tmp/movie", isDirectory: true)

    private func member(_ name: String, _ part: CastList.Entry.Part = .scene) -> Auditioned {
        Auditioned(name: name, file: folder.appendingPathComponent("props/\(name).toml"), part: part)
    }

    func testTheRosterStandsInForTheStage() {
        var context = PromptContext(time: 2.5, selection: ["shapes[0]"])
        context.auditioned = [member("lamp"), member("dog", .shared)]
        let lines = context.lines(picture: .attached)
        XCTAssertFalse(lines.contains { $0.contains("playhead") })
        XCTAssertFalse(lines.contains { $0.contains("Selected on the Stage") || $0.contains("Nothing is selected") })
        let roster = lines.first { $0.hasPrefix("The Audition is up") }
        XCTAssertNotNil(roster)
        XCTAssertTrue(roster!.contains("`lamp`, in the \(CastList.Entry.Part.scene.title), its file `/tmp/movie/props/lamp.toml`"))
        XCTAssertTrue(roster!.contains("a change to it changes every movie that uses it"))
        let picture = lines.first { $0.hasPrefix("The image is the Audition") }
        XCTAssertNotNil(picture)
        XCTAssertTrue(picture!.contains("`lamp`, `dog`"))
        XCTAssertTrue(picture!.contains("Before at the left"))
        XCTAssertFalse(picture!.contains("not in it"))
        XCTAssertFalse(lines.contains { $0.contains("The image is the Stage") })
    }

    func testThePictureAsAFileIsReadByPath() {
        var context = PromptContext()
        context.auditioned = [member("lamp")]
        let file = URL(fileURLWithPath: "/tmp/pictures/audition.png")
        let lines = context.lines(picture: .file(file))
        XCTAssertTrue(lines.contains { $0.hasPrefix("A picture of the Audition is `/tmp/pictures/audition.png`") })
        XCTAssertTrue(lines.contains { $0.contains("means that member") })
    }

    func testPastSixTheRestGoByName() {
        var context = PromptContext()
        context.auditioned = (1...8).map { member("m\($0)") }
        let picture = context.lines(picture: .attached).first { $0.hasPrefix("The image is the Audition") }!
        XCTAssertTrue(picture.contains("`m1`, `m2`, `m3`, `m4`, `m5`, `m6`, Before"))
        XCTAssertTrue(picture.contains("The picture holds the first 6; `m7`, `m8` are not in it, and go by name."))
        let roster = context.lines(picture: .attached).first { $0.hasPrefix("The Audition is up") }!
        XCTAssertTrue(roster.contains("`m8`"))
    }

    func testSevenLeavesOneByName() {
        var context = PromptContext()
        context.auditioned = (1...7).map { member("m\($0)") }
        let picture = context.lines(picture: .attached).first { $0.hasPrefix("The image is the Audition") }!
        XCTAssertTrue(picture.contains("`m7` is not in it, and goes by name."))
    }

    func testWithNoRosterThePromptIsTheMovies() {
        let context = PromptContext(time: 1, selection: [])
        let lines = context.lines(picture: .attached)
        XCTAssertTrue(lines.contains("The playhead is at 1 s."))
        XCTAssertTrue(lines.contains("Nothing is selected on the Stage."))
        XCTAssertTrue(lines.contains("The image is the Stage at the playhead, drawn as the movie stands now."))
        XCTAssertFalse(lines.contains { $0.contains("Audition") })
    }
}
