import Foundation
import LivenAppCore
import LivenKit
import XCTest

/// An audition's request: the movie's, naming member files, run under the cast member branch's words widened to these
/// members, with the member tools reaching each file on the roster wherever it is and the movie file left alone.
final class AuditionRequestTests: XCTestCase {
    private var folder: URL!
    private var scene: URL!
    private var library: URL!
    private let sceneText = "size = [400, 300]\n"

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("audition-request-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("movie/props"), withIntermediateDirectories: true)
        library = folder.appendingPathComponent("library", isDirectory: true)
        try FileManager.default.createDirectory(at: library.appendingPathComponent("props"), withIntermediateDirectories: true)
        scene = folder.appendingPathComponent("movie/card.liven")
        try sceneText.write(to: scene, atomically: true, encoding: .utf8)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: folder)
    }

    private var member: String {
        get throws { try String(contentsOf: try XCTUnwrap(StyleFolder.carried.first { $0.name == "tooled" }?.member("folder")), encoding: .utf8) }
    }

    /// One of each part: the movie's own `crate`, the library's `lamp` and the built-in `cat`.
    private func roster() throws -> [Auditioned] {
        let own = folder.appendingPathComponent("movie/props/crate.toml")
        let shared = library.appendingPathComponent("props/lamp.toml")
        try member.write(to: own, atomically: true, encoding: .utf8)
        try member.write(to: shared, atomically: true, encoding: .utf8)
        var audition = Audition(scene: scene)
        audition.pin(CastMember(name: "crate", kind: .castMember, file: own), part: .scene)
        audition.pin(CastMember(name: "lamp", kind: .castMember, file: shared), part: .shared)
        audition.pin(CastMember(name: "cat", kind: .castMember, file: Cast.builtInFile(named: "cat")), part: .builtIn)
        return audition.auditioned
    }

    func testTheRequestIsTheMoviesWithTheRosterAndTheCastMemberDocumentsIsUntouched() throws {
        let roster = try roster()
        XCTAssertTrue(PromptRequest(prompt: "p", scene: scene, roster: roster).auditioning)
        XCTAssertFalse(PromptRequest(prompt: "p", scene: scene).auditioning)
        XCTAssertFalse(PromptRequest(prompt: "p", scene: scene, castMember: true, roster: roster).auditioning, "a cast member's request keeps its branch")
        XCTAssertEqual(roster.map(\.part), [.scene, .shared, .builtIn])
        XCTAssertEqual(roster[2].file, folder.appendingPathComponent("movie/props/cat.toml"), "a built-in is edited as its copy beside the movie")
        XCTAssertTrue(roster[1].line.contains("changes every movie that uses it"))
    }

    func testTheInstructionsAreTheCastMemberWordsWidenedTheSameThroughBoth() throws {
        let roster = try roster()
        let manner = Manner.fallback
        let code = ClaudeCode.auditionPrompt(scene: scene, roster: roster, reference: nil, checker: URL(fileURLWithPath: "/R/liven"),
                                             pictures: URL(fileURLWithPath: "/P"), manner: manner)
        let api = (AnthropicAPI.auditionSystem(reference: nil, roster: roster, manner: manner).compactMap { $0["text"] as? String }).joined(separator: "\n")
        for part in [ClaudeCode.auditionStillness, ClaudeCode.castMemberNaming, ClaudeCode.castMemberDrawing(manner, members: true),
                     ClaudeCode.stillLettering, ClaudeCode.stillScripting] + roster.map(\.line) {
            XCTAssertTrue(code.contains(part), part)
            XCTAssertTrue(api.contains(part), part)
        }
        XCTAssertTrue(ClaudeCode.auditionStillness.contains("Draw these members and nothing else, and leave the movie file alone"))
        XCTAssertTrue(ClaudeCode.castMemberDrawing(manner, members: true).hasPrefix("Draw these members in"))
        XCTAssertEqual(ClaudeCode.castMemberDrawing(manner), ClaudeCode.castMemberDrawing(manner, members: false), "the cast member branch's words stand")
        XCTAssertFalse(code.contains(ClaudeCode.stillness))
        XCTAssertTrue(code.contains("check <member's file>"))
    }

    func testClaudeCodeMayEditTheRostersFilesAndIsRefusedTheMovie() throws {
        let roster = try roster()
        let request = PromptRequest(prompt: "p", scene: scene, roster: roster)
        XCTAssertEqual(ClaudeCode.editable(request), roster.map(\.file))
        XCTAssertEqual(ClaudeCode.refused(request), [scene])
        XCTAssertEqual(ClaudeCode.editable(PromptRequest(prompt: "p", scene: scene)), [])
        XCTAssertEqual(ClaudeCode.refused(PromptRequest(prompt: "p", scene: scene)), [])

        let run = ClaudeCode.arguments(session: UUID(), resuming: true, systemPrompt: "S", checker: nil,
                                       referred: ClaudeCode.refused(request), editable: ClaudeCode.editable(request))
        let allowed = run[try XCTUnwrap(run.firstIndex(of: "--allowedTools")) + 1].components(separatedBy: ",")
        for file in roster.map(\.file) { XCTAssertTrue(allowed.contains("Edit(/\(file.standardizedFileURL.path))"), file.path) }
        XCTAssertFalse(allowed.contains { $0.hasPrefix("Edit(/\(library.path)") && !$0.hasSuffix("lamp.toml)") }, "the rest of the library is not allowed")
        let denied = run[try XCTUnwrap(run.firstIndex(of: "--disallowedTools")) + 1].components(separatedBy: ",")
        XCTAssertTrue(denied.contains("Edit(/\(scene.standardizedFileURL.path))"))
    }

    func testTheAPIToolsResolveEachPartsMemberAndAnswerWhereItWasSaved() throws {
        let roster = try roster()
        var tools = SceneTools(file: try SceneFile(contentsOf: scene), options: OpenOptions())
        tools.roster = roster
        XCTAssertEqual(tools.offered.map { $0["name"] as? String }, ["list_fonts", "write_member", "draw_cast_member"])
        XCTAssertTrue(tools.run("write_scene", ["text": "size = [1, 1]\n"]).isError, "the movie file is not changed")
        let text = try member + "\n# changed\n"

        let own = tools.run("write_member", ["name": "crate", "text": text])
        XCTAssertFalse(own.isError, own.answer)
        XCTAssertTrue(own.answer.hasPrefix("Saved `props/crate.toml` beside the movie."), own.answer)

        let shared = tools.run("write_member", ["name": "lamp", "text": text])
        XCTAssertFalse(shared.isError, shared.answer)
        XCTAssertTrue(shared.answer.hasPrefix("Saved `\(roster[1].file.path)`"), shared.answer)
        XCTAssertTrue(shared.answer.contains("every movie that uses it"))
        XCTAssertEqual(try String(contentsOf: roster[1].file, encoding: .utf8), text, "written in the library, in place")

        // A built-in draws from its carried text until its copy is written.
        let drawn = tools.run("draw_cast_member", ["name": "cat"])
        XCTAssertFalse(drawn.isError, drawn.answer)
        XCTAssertNotNil(drawn.picture)
        let copy = tools.run("write_member", ["name": "cat", "text": text])
        XCTAssertFalse(copy.isError, copy.answer)
        XCTAssertTrue(copy.answer.contains("the copy that stands in for the built-in `cat`"), copy.answer)
        XCTAssertEqual(try String(contentsOf: roster[2].file, encoding: .utf8), text)

        // A name not on the roster resolves beside the movie, as it does today.
        let other = tools.run("write_member", ["name": "kite", "text": try member])
        XCTAssertTrue(other.answer.hasPrefix("Saved `props/kite.toml` beside the movie."), other.answer)
        XCTAssertFalse(FileManager.default.fileExists(atPath: library.appendingPathComponent("props/kite.toml").path))
        XCTAssertEqual(try String(contentsOf: scene, encoding: .utf8), sceneText)
    }
}
