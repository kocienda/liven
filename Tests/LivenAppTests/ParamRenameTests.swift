import LivenKit
import XCTest
@testable import LivenAppCore

/// Rename… on a cast member's param: the files it reaches, what it writes in each, a refusal that leaves every file alone,
/// and the undo that puts every file back.
final class ParamRenameTests: XCTestCase {
    var scratch: URL!
    var project: URL { scratch.appendingPathComponent("project") }
    var castMember: URL { project.appendingPathComponent("props/card.toml") }
    var library: Library { Library(scratch.appendingPathComponent("library", isDirectory: true)) }

    /// A cast member whose `color` is a whole value and part of a word, beside `colorful`, which starts with its name.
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
        try write(card, to: castMember)
    }

    override func tearDown() { try? FileManager.default.removeItem(at: scratch) }

    func write(_ text: String, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
    }

    func read(_ url: URL) throws -> String { try String(contentsOf: url, encoding: .utf8) }

    /// A scene with one use of `card` written with `with` as given, and a shape of its own.
    func scene(_ with: String?, castMember: String = "card") -> String {
        "size = [400, 300]\nend = 1\n\n[[shape]]\nkind = \"disc\"\ncolor = \"red\"\nat = [40, 40]\nsize = 20\n\n# The card.\n[[shape]]\nprop = \"\(castMember)\"\nat = [200, 150]\n" + (with.map { "with = \($0)   # set here\n" } ?? "")
    }

    func testARenameRewritesTheCastMemberAndEveryUseThatSetsIt() throws {
        let a = project.appendingPathComponent("a.toml"), b = project.appendingPathComponent("b.toml")
        let plain = project.appendingPathComponent("plain.toml"), other = project.appendingPathComponent("other.toml")
        try write(scene(#"{ color = "amber", word = "yo" }"#), to: a)
        try write(scene(#"{ color = "teal" }"#), to: b)
        try write(scene(nil), to: plain)
        try write(scene(#"{ color = "teal" }"#, castMember: "chip"), to: other)
        let untouched = [plain: try read(plain), other: try read(other)]

        let rename = try CastMemberDocument.rename("color", to: " tint ", in: castMember)
        XCTAssertEqual(rename.new, "tint")
        XCTAssertEqual(rename.changes.map(\.file.lastPathComponent), ["card.toml", "a.toml", "b.toml"])
        XCTAssertEqual(rename.scenes, 2)
        XCTAssertEqual(rename.question.message, "Rename `color` to `tint` in card.toml and 2 movies that set it?")
        XCTAssertTrue(rename.question.detail.contains("Movies in other folders hold their own copy of the cast member and are not changed."))
        XCTAssertEqual(try read(castMember), card, "making the rename wrote something")

        try FileChange.apply(rename.changes)
        // `$color` renamed as a whole value and in text, `$colorful` and `$word` left, every other byte kept.
        XCTAssertEqual(try read(castMember), card
            .replacingOccurrences(of: "color = \"blue\"", with: "tint = \"blue\"")
            .replacingOccurrences(of: "\"$color\"", with: "\"$tint\"")
            .replacingOccurrences(of: "in $color,", with: "in $tint,"))
        XCTAssertEqual(try read(a), scene(#"{ tint = "amber", word = "yo" }"#))
        XCTAssertEqual(try read(b), scene(#"{ tint = "teal" }"#))
        for (url, text) in untouched { XCTAssertEqual(try read(url), text, url.lastPathComponent) }
        // Every scene draws strictly with the renamed cast member, the use's value handed in under its new name.
        for url in [a, b, plain] { XCTAssertNoThrow(try loadDrawing(scene: url, lenient: false), url.lastPathComponent) }
    }

    func testARenameReachesTheCastMembersBingoBlock() throws {
        let dial = "bingo = \"\"\"\n# twice $reach\nlet out = $reach * 2\n\"\"\"\n\n[params]\nreach = 10\nreaches = 1\n\n[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nsize = \"$reaches\"\nat = \"= [out, 0]\"\n"
        try write(dial, to: castMember)
        let host = project.appendingPathComponent("a.toml")
        try write(scene(#"{ reach = 30 }"#), to: host)
        try FileChange.apply(try CastMemberDocument.rename("reach", to: "far", in: castMember).changes)
        XCTAssertEqual(try read(castMember), dial
            .replacingOccurrences(of: "$reach\n", with: "$far\n")
            .replacingOccurrences(of: "$reach *", with: "$far *")
            .replacingOccurrences(of: "reach = 10", with: "far = 10"))
        XCTAssertNoThrow(try loadDrawing(scene: host, lenient: false))
    }

    func testARenameReachesGosAndPoses() throws {
        let hand = "[params]\ncurl = 0\nspread = 0\n\n[group.finger]\njoint = [0, 0]\n\n[[shape]]\nkind = \"line\"\nin = \"finger\"\nfrom = [0, 0]\nto = [0, -20]\nframe = { to = \"= [$curl * 60 + $spread, -20]\" }\n\n[pose.fist]\nfinger = { tilt = 10 }\nparams = { curl = 1 }\n\n[pose.open]\nparams = { spread = 5 }\n"
        try write(hand, to: castMember)
        let host = project.appendingPathComponent("a.toml")
        let movie = "size = [400, 300]\nend = 3\n\n[[shape]]\ncast-member = \"card\"\nat = [100, 150]\n\n[[shape]]\ncast-member = \"card\"\nid = \"b\"\nat = [300, 150]\n\n[[go]]\nuse = \"card#1\"\nto = \"fist\"\nat = 0.5\ndur = 0.5\n\n[[go]]\nuse = \"b\"\nparams = { curl = 0.5, spread = 2 }\nat = 1\ndur = 0.5\n"
        try write(movie, to: host)
        try FileChange.apply(try CastMemberDocument.rename("curl", to: "bend", in: castMember).changes)
        XCTAssertEqual(try read(castMember), hand
            .replacingOccurrences(of: "curl = 0\n", with: "bend = 0\n")
            .replacingOccurrences(of: "$curl", with: "$bend")
            .replacingOccurrences(of: "params = { curl = 1 }", with: "params = { bend = 1 }"))
        XCTAssertEqual(try read(host), movie.replacingOccurrences(of: "params = { curl = 0.5", with: "params = { bend = 0.5"))
        XCTAssertNoThrow(try loadDrawing(scene: host, lenient: false))
    }

    func testARefusedRenameLeavesEveryFilesBytesAlone() throws {
        let a = project.appendingPathComponent("a.toml")
        try write(scene(#"{ color = "amber" }"#), to: a)
        let before = try read(castMember)
        func refused(_ old: String, _ typed: String, _ says: String, file: StaticString = #filePath, line: UInt = #line) {
            XCTAssertThrowsError(try CastMemberDocument.rename(old, to: typed, in: castMember), file: file, line: line) {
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
        XCTAssertThrowsError(try CastMemberDocument.rename("a", to: "x", in: tiny)) {
            XCTAssertTrue("\($0)".contains("would read `$x` as another param"), "\($0)")
        }
        try FileManager.default.removeItem(at: tiny)

        // A use written as a dotted key cannot be renamed in place: the whole rename stops before anything is written.
        let dotted = project.appendingPathComponent("dotted.toml")
        try write("size = [400, 300]\nend = 1\n\n[[shape]]\nprop = \"card\"\nat = [0, 0]\nwith.color = \"amber\"\n", to: dotted)
        refused("color", "tint", "dotted.toml")
        // And a `.json` scene that sets it, which cannot be edited here.
        try FileManager.default.removeItem(at: dotted)
        try write(#"{"size": [400, 300], "end": 1, "shape": [{"cast-member": "card", "at": [0, 0], "with": {"color": "amber"}}]}"#, to: project.appendingPathComponent("j.json"))
        refused("color", "tint", "j.json")
        XCTAssertEqual(try read(castMember), before)
        XCTAssertEqual(try read(a), scene(#"{ color = "amber" }"#))
    }

    func testUndoPutsEveryFileBackAndIsVoidWhereOneChangedSince() throws {
        let a = project.appendingPathComponent("a.toml"), b = project.appendingPathComponent("b.toml")
        try write(scene(#"{ color = "amber" }"#), to: a)
        try write(scene(#"{ color = "teal" }"#), to: b)
        let texts = try [castMember, a, b].map(read)
        let rename = try CastMemberDocument.rename("color", to: "tint", in: castMember)
        try FileChange.apply(rename.changes)
        let renamed = try [castMember, a, b].map(read)

        // Undone: every file holds what it held before.
        try FileChange.apply(rename.changes.map(\.reversed))
        XCTAssertEqual(try [castMember, a, b].map(read), texts)
        // Redone: the rename again.
        try FileChange.apply(rename.changes)
        XCTAssertEqual(try [castMember, a, b].map(read), renamed)

        // A file changed since: the undo is refused and no file is written, the ones checked before it included.
        try write(scene(#"{ tint = "plum" }"#), to: b)
        XCTAssertThrowsError(try FileChange.apply(rename.changes.map(\.reversed))) {
            XCTAssertTrue("\($0)".contains("b.toml changed since it was read"), "\($0)")
        }
        XCTAssertEqual(try read(castMember), renamed[0])
        XCTAssertEqual(try read(a), renamed[1])
    }

    func testAStringIsRenamedWhereTheEngineReadsTheParam() {
        let declared = ["color", "colorful", "word"]
        XCTAssertEqual(CastMemberDocument.renamed("$color", "color", "tint", declared: declared), "$tint")
        XCTAssertEqual(CastMemberDocument.renamed("$colorful and $colors and $color2", "color", "tint", declared: declared), "$colorful and $tints and $tint2")
        XCTAssertEqual(CastMemberDocument.renamed("$ ls, $$color, $nothing", "color", "tint", declared: declared), "$ ls, $$tint, $nothing")
    }
}
