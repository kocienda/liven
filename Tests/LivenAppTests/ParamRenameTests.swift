import LivenKit
import XCTest
@testable import LivenAppCore

/// Rename… on a prop's param: the files it reaches, what it writes in each, a refusal that leaves every file alone,
/// and the undo that puts every file back.
final class ParamRenameTests: XCTestCase {
    var scratch: URL!
    var project: URL { scratch.appendingPathComponent("project") }
    var prop: URL { project.appendingPathComponent("props/card.toml") }
    var library: Library { Library(scratch.appendingPathComponent("library", isDirectory: true)) }

    /// A prop whose `color` is a whole value and part of a word, beside `colorful`, which starts with its name.
    let card = """
    # A card.
    [params]
    color = "blue"   # its fill
    colorful = 1
    word = "hi"

    [template.face]
    kind = "rect"
    color = "$color"

    [[shape]]
    like = "face"
    at = [0, 0]
    size = [100, 60]

    [[shape]]
    kind = "pill"
    color = "green"
    word = "$word in $color, $colorful$"
    at = [0, 80]
    size = [120, 40]
    """

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-rename-\(UUID().uuidString)")
        try write(card, to: prop)
    }

    override func tearDown() { try? FileManager.default.removeItem(at: scratch) }

    func write(_ text: String, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
    }

    func read(_ url: URL) throws -> String { try String(contentsOf: url, encoding: .utf8) }

    /// A scene with one use of `card` written with `with` as given, and a shape of its own.
    func scene(_ with: String?, prop: String = "card") -> String {
        "size = [400, 300]\nend = 1\n\n[[shape]]\nkind = \"disc\"\ncolor = \"red\"\nat = [40, 40]\nsize = 20\n\n# The card.\n[[shape]]\nprop = \"\(prop)\"\nat = [200, 150]\n" + (with.map { "with = \($0)   # set here\n" } ?? "")
    }

    func testARenameRewritesThePropAndEveryUseThatSetsIt() throws {
        let a = project.appendingPathComponent("a.toml"), b = project.appendingPathComponent("b.toml")
        let plain = project.appendingPathComponent("plain.toml"), other = project.appendingPathComponent("other.toml")
        try write(scene(#"{ color = "amber", word = "yo" }"#), to: a)
        try write(scene(#"{ color = "teal" }"#), to: b)
        try write(scene(nil), to: plain)
        try write(scene(#"{ color = "teal" }"#, prop: "chip"), to: other)
        let untouched = [plain: try read(plain), other: try read(other)]

        let rename = try PropDocument.rename("color", to: " tint ", in: prop)
        XCTAssertEqual(rename.new, "tint")
        XCTAssertEqual(rename.changes.map(\.file.lastPathComponent), ["card.toml", "a.toml", "b.toml"])
        XCTAssertEqual(rename.scenes, 2)
        XCTAssertEqual(rename.templates, 0)
        XCTAssertEqual(rename.question.message, "Rename `color` to `tint` in card.toml and 2 scenes that set it?")
        XCTAssertTrue(rename.question.detail.contains("Scenes in other folders hold their own copy of the cast member and are not changed."))
        XCTAssertEqual(try read(prop), card, "making the rename wrote something")

        try FileChange.apply(rename.changes)
        // `$color` renamed as a whole value and in text, `$colorful` and `$word` left, every other byte kept.
        XCTAssertEqual(try read(prop), card
            .replacingOccurrences(of: "color = \"blue\"", with: "tint = \"blue\"")
            .replacingOccurrences(of: "\"$color\"", with: "\"$tint\"")
            .replacingOccurrences(of: "in $color,", with: "in $tint,"))
        XCTAssertEqual(try read(a), scene(#"{ tint = "amber", word = "yo" }"#))
        XCTAssertEqual(try read(b), scene(#"{ tint = "teal" }"#))
        for (url, text) in untouched { XCTAssertEqual(try read(url), text, url.lastPathComponent) }
        // Every scene draws strictly with the renamed prop, the use's value handed in under its new name.
        for url in [a, b, plain] { XCTAssertNoThrow(try loadDrawing(scene: url, lenient: false), url.lastPathComponent) }
    }

    func testTheLibrarysPropReachesTheLibrarysTemplates() throws {
        let own = library.folder(.props).appendingPathComponent("card.toml")
        try write(card, to: own)
        let template = library.folder(.templates).appendingPathComponent("Card.toml")
        try write(scene(#"{ color = "amber" }"#), to: template)
        let rename = try PropDocument.rename("color", to: "tint", in: own, library: library)
        XCTAssertEqual(rename.changes.map(\.file), [own, template])
        XCTAssertEqual(rename.templates, 1)
        XCTAssertEqual(rename.question.message, "Rename `color` to `tint` in card.toml and 1 template that set it?")
        // A prop of a scene's own folder does not reach the library's templates.
        XCTAssertEqual(try PropDocument.rename("color", to: "tint", in: prop, library: library).changes.map(\.file), [prop])
    }

    func testARefusedRenameLeavesEveryFilesBytesAlone() throws {
        let a = project.appendingPathComponent("a.toml")
        try write(scene(#"{ color = "amber" }"#), to: a)
        let before = try read(prop)
        func refused(_ old: String, _ typed: String, _ says: String, file: StaticString = #filePath, line: UInt = #line) {
            XCTAssertThrowsError(try PropDocument.rename(old, to: typed, in: prop), file: file, line: line) {
                XCTAssertTrue("\($0)".contains(says), "\($0)", file: file, line: line)
            }
        }
        refused("color", "2tone", "A param's name is")
        refused("color", "word", "already has a param `word`")
        refused("shade", "tint", "no param `shade`")
        refused("color", "color", "called `color` already")
        // A new name that, with the text after it, spells a longer param would hand the value to that one instead.
        let tiny = project.appendingPathComponent("props/tiny.toml")
        try write("[params]\na = 1\nxy = 2\n\n[[shape]]\nkind = \"pill\"\nword = \"$ay\"\nat = [0, 0]\nsize = [80, 30]\n", to: tiny)
        XCTAssertThrowsError(try PropDocument.rename("a", to: "x", in: tiny)) {
            XCTAssertTrue("\($0)".contains("would read `$x` as another param"), "\($0)")
        }
        try FileManager.default.removeItem(at: tiny)

        // A use written as a dotted key cannot be renamed in place: the whole rename stops before anything is written.
        let dotted = project.appendingPathComponent("dotted.toml")
        try write("size = [400, 300]\nend = 1\n\n[[shape]]\nprop = \"card\"\nat = [0, 0]\nwith.color = \"amber\"\n", to: dotted)
        refused("color", "tint", "dotted.toml")
        // And a `.json` scene that sets it, which cannot be edited here.
        try FileManager.default.removeItem(at: dotted)
        try write(#"{"size": [400, 300], "end": 1, "shape": [{"prop": "card", "at": [0, 0], "with": {"color": "amber"}}]}"#, to: project.appendingPathComponent("j.json"))
        refused("color", "tint", "j.json")
        XCTAssertEqual(try read(prop), before)
        XCTAssertEqual(try read(a), scene(#"{ color = "amber" }"#))
    }

    func testUndoPutsEveryFileBackAndIsVoidWhereOneChangedSince() throws {
        let a = project.appendingPathComponent("a.toml"), b = project.appendingPathComponent("b.toml")
        try write(scene(#"{ color = "amber" }"#), to: a)
        try write(scene(#"{ color = "teal" }"#), to: b)
        let texts = try [prop, a, b].map(read)
        let rename = try PropDocument.rename("color", to: "tint", in: prop)
        try FileChange.apply(rename.changes)
        let renamed = try [prop, a, b].map(read)

        // Undone: every file holds what it held before.
        try FileChange.apply(rename.changes.map(\.reversed))
        XCTAssertEqual(try [prop, a, b].map(read), texts)
        // Redone: the rename again.
        try FileChange.apply(rename.changes)
        XCTAssertEqual(try [prop, a, b].map(read), renamed)

        // A file changed since: the undo is refused and no file is written, the ones checked before it included.
        try write(scene(#"{ tint = "plum" }"#), to: b)
        XCTAssertThrowsError(try FileChange.apply(rename.changes.map(\.reversed))) {
            XCTAssertTrue("\($0)".contains("b.toml changed since it was read"), "\($0)")
        }
        XCTAssertEqual(try read(prop), renamed[0])
        XCTAssertEqual(try read(a), renamed[1])
    }

    func testAStringIsRenamedWhereTheEngineReadsTheParam() {
        let declared = ["color", "colorful", "word"]
        XCTAssertEqual(PropDocument.renamed("$color", "color", "tint", declared: declared), "$tint")
        XCTAssertEqual(PropDocument.renamed("$colorful and $colors and $color2", "color", "tint", declared: declared), "$colorful and $tints and $tint2")
        XCTAssertEqual(PropDocument.renamed("$ ls, $$color, $nothing", "color", "tint", declared: declared), "$ ls, $$tint, $nothing")
    }
}
