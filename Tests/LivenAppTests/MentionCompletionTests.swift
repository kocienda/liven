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

    /// The shots example's shots, `hello` among them, over a scene whose own cast has a member named `hello`.
    private func completion(script: Bool = true) throws -> MentionCompletion {
        let drawing = try loadDrawing(scene: examples.appendingPathComponent("shots.liven"))
        let cast = CastCompletion(scene: scene, library: nil)
        let shots = script ? ScriptCompletion(scene: nil, script: "one\ntwo", shots: drawing.shots) : nil
        return MentionCompletion(cast: cast, script: shots)
    }

    private func sections(_ items: [UnderlingCompletionItem]) -> [String] {
        var seen: [String] = []
        for item in items where seen.last != item.section { seen.append(item.section) }
        return seen
    }

    /// The names `knows` reads from the folders' listings are exactly the entries' names, This Scene's member, Built
    /// In's and a picture or font alike, so reading no member's file changes no answer.
    func testTheCastKnowsTheNamesItsEntriesHold() throws {
        let cast = CastCompletion(scene: scene, library: nil)
        XCTAssertEqual(cast.names(), Set(cast.entries().map(\.name)))
        XCTAssertTrue(cast.knows("hello"))
        XCTAssertFalse(cast.knows("no-such-member"))
    }

    /// The cast is read once and held: asking for its names, its list and its chips again and again reads no member's
    /// file; a completion made again as the scene reloads carries the reading over; a member added later is found by
    /// a read off the main thread, and the cast says it changed.
    func testTheCastIsReadOnceAndAMemberAddedLaterIsFound() throws {
        let cast = CastCompletion(scene: scene, library: nil)
        let mention = MentionCompletion(cast: cast, script: nil)
        for _ in 0..<20 {
            XCTAssertTrue(cast.knows("hello"))
            _ = mention.items()
            _ = mention.chipRanges(in: "fix #hello and #flamingo")
        }
        XCTAssertEqual(cast.reads, 1)

        let again = CastCompletion(scene: scene, library: nil, carrying: cast)
        XCTAssertTrue(again.knows("hello"))
        let settled = Date().addingTimeInterval(2)
        while Date() < settled, again.reads == 0, again.names().isEmpty { RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        XCTAssertEqual(again.reads, 0, "the folders did not change, so the carried reading stands")

        var changed = false
        mention.onChange = { changed = true }
        try "[[shape]]\nkind = \"rect\"\nat = [0, 0]\nsize = [10, 10]\n"
            .write(to: folder.appendingPathComponent("props/queenie.toml"), atomically: true, encoding: .utf8)
        let deadline = Date().addingTimeInterval(5)
        while Date() < deadline, !(changed && cast.knows("queenie")) {
            _ = cast.knows("queenie")
            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        }
        XCTAssertTrue(cast.knows("queenie"))
        XCTAssertTrue(changed)
        XCTAssertEqual(cast.reads, 2)
    }

    func testTheSectionsAreCastScriptScenesAndShots() throws {
        let completion = try completion()
        XCTAssertEqual(completion.trigger, "#")
        XCTAssertEqual(completion.sections, ["Cast", "Script", "Scenes", "Shots"])
        XCTAssertEqual(sections(completion.items()), ["Cast", "Script", "Scenes", "Shots"])
        let scene = try XCTUnwrap(completion.items().first { $0.name == "story" })
        XCTAssertEqual(scene.section, "Scenes")
        XCTAssertEqual(scene.detail, "scene · shots 3–4 · The numbers and a thought")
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

    /// A member that shares a scene's name is written `#cast:<name>`, as one that shares a shot's is, and the bare
    /// name is the scene.
    func testAMemberAndASceneOfOneNameAreToldApartWhenAccepted() throws {
        try "[[shape]]\nkind = \"rect\"\nat = [0, 0]\nsize = [10, 10]\n".write(to: folder.appendingPathComponent("props/story.toml"), atomically: true, encoding: .utf8)
        let completion = try completion()
        let both = completion.items().filter { $0.name == "story" }
        XCTAssertEqual(both.map(\.section), ["Cast", "Scenes"])
        let range = NSRange(location: 4, length: 3)
        XCTAssertEqual(try XCTUnwrap(completion.acceptance(of: both[0], replacing: range, in: "see #st", descending: false)).edit.replacement, "#cast:story ")
        XCTAssertNil(completion.acceptance(of: both[1], replacing: range, in: "see #st", descending: false))
        XCTAssertTrue(completion.knows("story"))
    }

    func testChipsForTheCastTheScriptAndTheShots() throws {
        let completion = try completion()
        let text = "put #cast:hello in #hello, then #flamingo. and #script:2"
        XCTAssertEqual(completion.chipRanges(in: text), [
            NSRange(location: 4, length: 11), NSRange(location: 19, length: 6), NSRange(location: 32, length: 9),
            NSRange(location: 47, length: 9),
        ])
    }

    /// The movie's shots over a script of the caller's.
    private func completion(over script: String) throws -> MentionCompletion {
        let drawing = try loadDrawing(scene: examples.appendingPathComponent("shots.liven"))
        return MentionCompletion(cast: CastCompletion(scene: scene, library: nil),
                                 script: ScriptCompletion(scene: nil, script: script, shots: drawing.shots))
    }

    /// Each section of the script is offered under Script, by its heading.
    func testSectionsAreListedUnderScript() throws {
        let completion = try completion(over: "# Lede\none\n## More\ntwo")
        let script = completion.items().filter { $0.section == "Script" }
        XCTAssertEqual(script.map(\.name), ["script", "script:lede", "script:more"])
        XCTAssertEqual(script.map(\.shown), ["script", "Lede", "More"])
        XCTAssertEqual(script[1].detail, "section · lines 1–4")
        XCTAssertTrue(completion.knows("script:lede"))
        XCTAssertFalse(completion.knows("script:nowhere"))
    }

    /// Lines typed by number are offered as one item, and accepting it writes the kept form.
    func testLinesTypedByNumberAreAcceptedAsKeptLines() throws {
        let completion = try completion(over: "a\nb is here\nc")
        let item = try XCTUnwrap(completion.ranked(for: "script:2-3")?.first)
        XCTAssertEqual(item.name, "script:2-3")
        XCTAssertEqual(item.shown, "lines 2–3")
        XCTAssertEqual(item.detail, "b is here")
        XCTAssertNil(completion.ranked(for: "script:3-9"), "lines the script does not have are not offered")
        let accepted = try XCTUnwrap(completion.acceptance(of: item, replacing: NSRange(location: 4, length: 11), in: "see #script:2-3", descending: false))
        XCTAssertEqual(accepted.edit.replacement, "#\u{27E8}script:2-3:b%20is%20here%0Ac\u{27E9} ")
    }

    /// After `<shot>..` the other shots, after `<shot>:` its three parts, and never after `cast:`.
    func testARunAndAShotsPartsAreOffered() throws {
        let completion = try completion()
        XCTAssertEqual(completion.ranked(for: "open..")?.map(\.name), ["open..hello", "open..numbers", "open..quiet", "open..back", "open..close"])
        XCTAssertEqual(completion.ranked(for: "open..nu")?.first?.name, "open..numbers")
        XCTAssertEqual(completion.ranked(for: "open:")?.map(\.name), ["open:words", "open:note", "open:markers"])
        XCTAssertEqual(completion.ranked(for: "open:m")?.map(\.name), ["open:markers"])
        XCTAssertNil(completion.ranked(for: "cast:"))
        XCTAssertNil(completion.ranked(for: "op"), "the usual ranking")
        XCTAssertTrue(completion.knows("open..numbers"))
        XCTAssertTrue(completion.knows("numbers:markers"))
        XCTAssertFalse(completion.knows("numbers:colors"))
        XCTAssertFalse(completion.knows("open..nowhere"))
    }

    /// A run is one chip through its second name, a trailing full stop left to the sentence.
    func testARunIsOneChipAndAFullStopIsTheSentences() throws {
        let completion = try completion()
        XCTAssertEqual(completion.chipRanges(in: "see #open..numbers."), [NSRange(location: 4, length: 14)])
        XCTAssertEqual(completion.chipRanges(in: "see #open."), [NSRange(location: 4, length: 5)])
        XCTAssertEqual(completion.chipRanges(in: "see #numbers:words, then"), [NSRange(location: 4, length: 14)])
    }

    /// Kept lines are one chip titled by the lines they name now, and in the caution tone once their words are gone.
    func testKeptLinesAreAChipTitledByTheirLinesNow() throws {
        let kept = try XCTUnwrap(ScriptMentions.KeptLines.make(lines: 2...3, in: "a\nb\nc"))
        let text = "see \(kept.written) now"
        let name = String(kept.written.dropFirst())
        let moved = try completion(over: "new\na\nb\nc")
        XCTAssertEqual(moved.chipRanges(in: text), [NSRange(location: 4, length: (kept.written as NSString).length)])
        XCTAssertEqual(moved.title(of: name), "script:3-4")
        XCTAssertFalse(moved.caution(of: name))
        XCTAssertEqual(moved.tip(of: name), "b\nc")
        let gone = try completion(over: "a\nx\nc")
        XCTAssertEqual(gone.title(of: name), "script:2-3")
        XCTAssertTrue(gone.caution(of: name))
        XCTAssertEqual(gone.tip(of: name), "These lines are no longer in the script.")
    }

    /// A sent prompt's chips, by the rule the entry draws them by: kept lines titled by their lines now, and a
    /// section, a run, a part and a member each one chip as written.
    func testASentPromptsChipsAreTheEntrysOwn() throws {
        let script = "# Lede\na\nb\nc"
        let kept = try XCTUnwrap(ScriptMentions.KeptLines.make(lines: 3...4, in: script))
        let current = try completion(over: script)
        let text = "see \(kept.written), #script:lede, #open..numbers, #numbers:words and #flamingo"
        let chips = UnderlingMentions.chips(in: text, providers: [current])
        let string = text as NSString
        XCTAssertEqual(chips.map { string.substring(with: $0.range) },
                       [kept.written, "#script:lede", "#open..numbers", "#numbers:words", "#flamingo"])
        XCTAssertEqual(chips.map(\.title), ["#script:3-4", "#script:lede", "#open..numbers", "#numbers:words", "#flamingo"])
        XCTAssertEqual(chips.map(\.titled), [true, false, false, false, false], "only kept lines show other than they are written")
        XCTAssertEqual(chips.map(\.gone), [false, false, false, false, false])
        let gone = UnderlingMentions.chips(in: text, providers: [try completion(over: "nothing like it")])
        XCTAssertEqual(gone.first?.title, "#script:3-4")
        XCTAssertEqual(gone.first?.gone, true)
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
