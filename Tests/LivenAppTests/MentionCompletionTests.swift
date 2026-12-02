import Foundation
@testable import LivenAppCore
import LivenKit
import Underling
import XCTest

/// `#` in the prompt: the cast, the script and the shots in one list, and a member and a shot of one name told apart.
final class MentionCompletionTests: XCTestCase {
    let examples = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Examples")
    private var folder: URL!
    private var scene: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("liven-mentions-\(UUID().uuidString)")
        scene = folder.appendingPathComponent("card.liven")
        let member = folder.appendingPathComponent("props/hello.toml")
        try FileManager.default.createDirectory(at: member.deletingLastPathComponent(), withIntermediateDirectories: true)
        try "size = [100, 100]\n".write(to: scene, atomically: true, encoding: .utf8)
        try "[[shape]]\nkind = \"rect\"\nat = [0, 0]\nsize = [10, 10]\n".write(to: member, atomically: true, encoding: .utf8)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    /// The breakdown example's shots, `hello` among them, over a scene whose own cast has a member named `hello`.
    private func completion(script: Bool = true) throws -> MentionCompletion {
        let drawing = try loadDrawing(scene: examples.appendingPathComponent("breakdown.liven"))
        let cast = CastCompletion(scene: scene, library: nil)
        let shots = script ? ScriptCompletion(scene: nil, script: "one\ntwo", breakdown: drawing.breakdown) : nil
        return MentionCompletion(cast: cast, script: shots)
    }

    private func sections(_ items: [UnderlingCompletionItem]) -> [String] {
        var seen: [String] = []
        for item in items where seen.last != item.section { seen.append(item.section) }
        return seen
    }

    func testTheSectionsAreCastScriptAndShots() throws {
        let completion = try completion()
        XCTAssertEqual(completion.trigger, "#")
        XCTAssertEqual(completion.sections, ["Cast", "Script", "Shots"])
        XCTAssertEqual(sections(completion.items()), ["Cast", "Script", "Shots"])
        let member = try XCTUnwrap(completion.items().first { $0.name == "hello" && $0.section == "Cast" })
        XCTAssertEqual(member.detail, "cast member · Internal Cast")
    }

    func testAMemberAndAShotOfOneNameAreTwoItemsToldApartWhenAccepted() throws {
        let completion = try completion()
        let both = completion.items().filter { $0.name == "hello" }
        XCTAssertEqual(both.map(\.section), ["Cast", "Shots"])
        let range = NSRange(location: 4, length: 3)
        let member = try XCTUnwrap(completion.acceptance(of: both[0], replacing: range, in: "see #he", descending: false))
        XCTAssertEqual(member.edit.replacement, "#cast:hello ")
        XCTAssertEqual(completion.title(of: "cast:hello"), "hello")
        XCTAssertTrue(completion.knows("cast:hello"))
        // The shot is accepted as usual.
        XCTAssertNil(completion.acceptance(of: both[1], replacing: range, in: "see #he", descending: false))
        XCTAssertEqual(UnderlingCompletion.accept(both[1], replacing: range, in: "see #he", trigger: completion.trigger).replacement, "#hello ")
        // A member no shot shares a name with is written bare.
        let flamingo = try XCTUnwrap(completion.items().first { $0.name == "flamingo" })
        XCTAssertNil(completion.acceptance(of: flamingo, replacing: range, in: "see #fl", descending: false))
    }

    func testChipsForTheCastTheScriptAndTheShots() throws {
        let completion = try completion()
        let text = "put #cast:hello in #hello, then #flamingo. and #script:2"
        XCTAssertEqual(completion.chipRanges(in: text), [
            NSRange(location: 4, length: 11), NSRange(location: 19, length: 6), NSRange(location: 32, length: 9),
            NSRange(location: 47, length: 9),
        ])
    }

    func testACastMembersWindowListsTheCastAlone() throws {
        let completion = try completion(script: false)
        XCTAssertEqual(completion.sections, ["Cast"])
        XCTAssertEqual(sections(completion.items()), ["Cast"])
        let range = NSRange(location: 0, length: 3)
        let hello = try XCTUnwrap(completion.items().first { $0.name == "hello" })
        XCTAssertNil(completion.acceptance(of: hello, replacing: range, in: "#he", descending: false), "no shot shares its name")
    }
}
