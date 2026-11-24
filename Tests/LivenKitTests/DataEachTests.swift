import XCTest
@testable import LivenKit

/// A scene's lists read in formulas: `count`, `item`, `total`, `most`, `least` and `column`, a list's name refused
/// as a value, and a data name no other name may take.
final class DataEachTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-data-each-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    let data = """
    [data]
    scores = [12, 40, 33]
    spots = [[100, 200], [300, 250]]
    names = ["Ann", "Raj"]
    none = []

    [[data.team]]
    name = "Ann"
    score = 40

    [[data.team]]
    name = "Raj"
    score = 12

    [[data.team]]
    name = "Lee"
    score = 27

    """

    /// The scene of the data above: `top` its top-level keys, `beats` its `[beats]`, `body` its shapes.
    func scene(_ body: String = "", top: String = "", beats: String = "") throws -> Scene {
        let url = scratch.appendingPathComponent("s.liven")
        try Data(("size = [64, 48]\n" + top + "\n" + beats + "\n" + data + body).utf8).write(to: url)
        let drawing = try loadDrawing(scene: url)
        return try XCTUnwrap(drawing as? Scene)
    }

    /// `formula` worked out over the scene, as `liven bingo --eval` works it out.
    func eval(_ formula: String, bingo: String = "") throws -> String {
        let s = try scene(top: bingo.isEmpty ? "" : "bingo = \"\"\"\n\(bingo)\n\"\"\"\n")
        return try ValueText.eval(formula, scene: s)
    }

    func refusal(_ make: () throws -> Any, file: StaticString = #filePath, line: UInt = #line) -> String {
        do {
            _ = try make()
            XCTFail("not refused", file: file, line: line)
        } catch {
            return "\(error)"
        }
        return ""
    }

    func testEachFunctionOverEachKind() throws {
        XCTAssertEqual(try eval("= count(scores)"), "3")
        XCTAssertEqual(try eval("= count(team)"), "3")
        XCTAssertEqual(try eval("= count(names)"), "2")
        XCTAssertEqual(try eval("= count(none)"), "0")
        XCTAssertEqual(try eval("= item(scores, 1)"), "40")
        XCTAssertEqual(try eval("= item(spots, 1)"), "[300, 250]")
        XCTAssertEqual(try eval("= total(scores)"), "85")
        XCTAssertEqual(try eval("= total(none)"), "0")
        XCTAssertEqual(try eval("= most(scores)"), "40")
        XCTAssertEqual(try eval("= least(scores)"), "12")
        XCTAssertEqual(try eval("= total(column(team, 'score'))"), "79")
        XCTAssertEqual(try eval("= item(column(team, 'score'), 2)"), "27")
        XCTAssertEqual(try eval("= count(column(team, 'name'))"), "3")
    }

    func testWhatTheListFunctionsRefuse() {
        XCTAssertTrue(refusal { try self.eval("= most(none)") }.contains("`most(list)`: `none` is empty, so it has no greatest"))
        XCTAssertTrue(refusal { try self.eval("= item(scores, 3)") }.contains("`item(list, k)` takes a whole number from 0 to 2, not 3"))
        XCTAssertTrue(refusal { try self.eval("= item(scores, 0.5)") }.contains("not 0.5"))
        XCTAssertTrue(refusal { try self.eval("= item(names, 0)") }.contains("a word is not a value: it reaches a text as `$item` or `$field`"))
        XCTAssertTrue(refusal { try self.eval("= item(team, 0)") }.contains("a row is not a value: `column(team, 'name')` is a list of one field"))
        XCTAssertTrue(refusal { try self.eval("= total(names)") }.contains("`total(list)` takes a list of numbers: `names` is a list of words"))
        XCTAssertTrue(refusal { try self.eval("= most(column(team, 'name'))") }.contains("is a list of words"))
        XCTAssertTrue(refusal { try self.eval("= total(column(team, 'points'))") }.contains("`team` has no field `points` (it has: name, score)"))
        XCTAssertTrue(refusal { try self.eval("= total(column(scores, 'v'))") }.contains("takes rows: `scores` is a list of numbers"))
        XCTAssertTrue(refusal { try self.eval("= count(3)") }.contains("`count(list)` takes a list's name"))
        XCTAssertTrue(refusal { try self.eval("= column(team, 'score')") }.contains("`column(team, 'score')` is a list"))
    }

    func testAColumnOfTwoKindsIsRefusedWhenItIsRead() throws {
        try Data("name,score\nAnn,40\nRaj,\n".utf8).write(to: scratch.appendingPathComponent("t.csv"))
        let url = scratch.appendingPathComponent("c.liven")
        try Data("size = [64, 48]\n\n[data]\nboard = { file = \"t.csv\" }\n".utf8).write(to: url)
        let s = try loadDrawing(scene: url)
        XCTAssertEqual(try ValueText.eval("= count(board)", scene: s), "2")
        XCTAssertTrue(refusal { try ValueText.eval("= total(column(board, 'score'))", scene: s) }.contains("the field `score` of `board` is a number in row 0 and a word in row 1"))
    }

    func testAListIsNoValue() {
        XCTAssertTrue(refusal { try self.eval("= team") }.contains("`team` is a list: it is read by count, item, total, most, least or column, as `count(team)`"))
        XCTAssertTrue(refusal { try self.eval("= scores + 1") }.contains("`scores` is a list"))
        // A `let` of a list reads as that list in a list function, and is refused as a value.
        XCTAssertEqual(try eval("= most(points)", bingo: "let points = column(team, 'score')"), "40")
        XCTAssertTrue(refusal { try self.eval("= points", bingo: "let points = column(team, 'score')") }.contains("`column(team, 'score')` is a list"))
    }

    func testALetReadsAListInTheScenesBlock() throws {
        XCTAssertEqual(try eval("= tallest", bingo: "let tallest = most(column(team, 'score'))"), "40")
        let s = try scene("[[shape]]\nid = \"bar\"\nkind = \"rect\"\nat = [10, 10]\nsize = [\"= 2 * tallest / count(team)\", 4]\n", top: "bingo = \"let tallest = most(column(team, 'score'))\"\n")
        XCTAssertEqual(try ValueText.eval("= tallest + count(scores)", scene: s), "43")
    }

    func testAFilesOwnFunctionWins() throws {
        XCTAssertEqual(try eval("= count(4)", bingo: "fn count(k) = k * 2"), "8")
        XCTAssertEqual(try eval("= item(1, 2)", bingo: "fn item(a, b) = a + b"), "3")
    }

    func testADataNameNoOtherNameMayTake() {
        func taken(_ top: String, beats: String = "") -> String {
            refusal { try self.scene(top: top, beats: beats) }
        }
        XCTAssertEqual(taken("bingo = \"let team = 3\"\n"), "`data.team`: `team` is a `let` the scene reads")
        XCTAssertEqual(taken("bingo = \"fn scores(k) = k\"\n"), "`data.scores`: `scores` is a `fn` the scene reads")
        XCTAssertEqual(taken("", beats: "[beats]\nnames = 1\n"), "`data.names`: `names` is a beat")
        let url = scratch.appendingPathComponent("n.liven")
        try? Data("size = [64, 48]\n\n[data]\nn = [1, 2]\n".utf8).write(to: url)
        XCTAssertEqual(refusal { try loadDrawing(scene: url) }, "`data.n`: `n` is a name Bingo keeps")
    }

    /// A scene of `body` over the data above, with nothing else in it.
    func drawn(_ body: String) throws -> Scene {
        try scene(body)
    }

    func texts(_ s: Scene) -> [String] {
        s.actors.compactMap { ($0.shape as? Word)?.text }
    }

    func sizes(_ s: Scene) -> [[Double]] {
        s.layout(at: 0).items.compactMap { item in
            guard case .shape = item.kind, let o = item.outline else { return nil }
            return [o.w, o.h]
        }
    }

    func testEachOverRowsMakesACopyPerRowWithItsFields() throws {
        let s = try drawn("""
        [[shape]]
        id = "bar"
        each = "team"
        kind = "rect"
        color = "blue"
        at = "= [10 + i * 20, 24]"
        size = [10, "= $score"]

        [[shape]]
        id = "name"
        each = "team"
        kind = "text"
        color = "ink"
        at = [10, 10]
        size = [40, 10]
        text = "$name: $score pts"

        """)
        XCTAssertEqual(texts(s), ["Ann: 40 pts", "Raj: 12 pts", "Lee: 27 pts"])
        XCTAssertEqual(sizes(s).prefix(3).map { $0[1] }, [40, 12, 27])
        for id in ["bar-1", "bar-2", "bar-3", "name-3"] { XCTAssertNotNil(s.target(.named(id)), id) }
        XCTAssertNil(s.target(.named("bar-4")))
        XCTAssertEqual(s.actors.prefix(3).map { $0.copy }, [
            SceneLayout.Copy(index: 0, count: 3, label: "Ann"),
            SceneLayout.Copy(index: 1, count: 3, label: "Raj"),
            SceneLayout.Copy(index: 2, count: 3, label: "Lee"),
        ])
    }

    func testItemOverNumbersPointsAndWords() throws {
        let s = try drawn("""
        [[shape]]
        each = "scores"
        kind = "rect"
        color = "blue"
        at = [10, 10]
        size = [4, "$item"]

        [[shape]]
        each = "spots"
        kind = "disc"
        color = "blue"
        at = "$item"
        size = 2

        [[shape]]
        each = "names"
        kind = "text"
        color = "ink"
        at = [10, 10]
        size = [40, 10]
        text = "hello $item"

        """)
        XCTAssertEqual(sizes(s).prefix(3).map { $0[1] }, [12, 40, 33])
        let spots = s.layout(at: 0).items.compactMap { item -> [Double]? in
            guard case .shape(let kind) = item.kind, kind == "disc", let o = item.outline else { return nil }
            return [o.x, o.y]
        }
        XCTAssertEqual(spots, [[100, 200], [300, 250]])
        XCTAssertEqual(texts(s), ["hello Ann", "hello Raj"])
        XCTAssertEqual(s.actors.first { $0.shape is Word }?.copy?.label, "Ann")
        XCTAssertEqual(s.actors[3].copy?.label, "[100, 200]")
    }

    func testAGroupOverRowsCopiesItsChildrenEachWithItsRow() throws {
        let s = try drawn("""
        [group.row]
        each = "team"
        at = "= [32, 10 + i * 10]"

        [group.cell]
        in = "row"
        each = "names"
        at = [0, 0]

        [[shape]]
        in = "row"
        kind = "text"
        color = "ink"
        at = [0, 0]
        size = [40, 10]
        text = "$name"

        [[shape]]
        in = "cell"
        kind = "text"
        color = "ink"
        at = [0, 0]
        size = [40, 10]
        text = "$name/$item"

        """)
        XCTAssertEqual(Set(texts(s)), ["Ann", "Raj", "Lee", "Ann/Ann", "Ann/Raj", "Raj/Ann", "Raj/Raj", "Lee/Ann", "Lee/Raj"])
        XCTAssertEqual(texts(s).count, 9)
    }

    func testAnEachInsideAGroupOverRowsCountsByItsRow() throws {
        let s = try drawn("""
        [group.row]
        each = "team"
        at = [32, 10]

        [[shape]]
        in = "row"
        id = "dot"
        each = "= floor($score / 10)"
        kind = "disc"
        color = "blue"
        at = [0, 0]
        size = 2

        """)
        // 40, 12 and 27 make 4, 1 and 2 dots.
        XCTAssertEqual(s.actors.count, 7)
        for id in ["dot-1-1", "dot-1-2", "dot-1-3", "dot-1-4", "dot-2-1", "dot-3-1", "dot-3-2"] { XCTAssertNotNil(s.target(.named(id)), id) }
    }

    func testAnEmptyListMakesNothing() throws {
        let s = try drawn("[[shape]]\neach = \"none\"\nkind = \"disc\"\ncolor = \"blue\"\nat = [1, 1]\nsize = 2\n")
        XCTAssertTrue(s.actors.isEmpty)
    }

    func testWhatEachOverAListRefuses() throws {
        let unknown = refusal { try self.drawn("[[shape]]\neach = \"team\"\nkind = \"text\"\ncolor = \"ink\"\nat = [1, 1]\nsize = [4, 4]\ntext = \"$nmae\"\n") }
        XCTAssertTrue(unknown.contains("asks for `$nmae`, which is no field of `team` (it has: name, score)"), unknown)
        let missing = refusal { try self.drawn("[[shape]]\neach = \"teams\"\nkind = \"disc\"\ncolor = \"blue\"\nat = [1, 1]\nsize = 2\n") }
        XCTAssertEqual(missing, "`shape[0].each` is `teams`, which is no data of the scene (it has: names, none, scores, spots, team)")
        let url = scratch.appendingPathComponent("none.liven")
        try Data("size = [64, 48]\n\n[[shape]]\neach = \"teams\"\nkind = \"disc\"\ncolor = \"blue\"\nat = [1, 1]\nsize = 2\n".utf8).write(to: url)
        XCTAssertTrue(refusal { try loadDrawing(scene: url) }.contains("or the name of a list under `[data]`, and the scene has none"))
        let many = "[" + Array(repeating: "1", count: 1_204).joined(separator: ",") + "]"
        let big = scratch.appendingPathComponent("big.liven")
        try Data("size = [64, 48]\n\n[data]\nv = \(many)\n\n[[shape]]\neach = \"v\"\nkind = \"disc\"\ncolor = \"blue\"\nat = [1, 1]\nsize = 2\n".utf8).write(to: big)
        XCTAssertEqual(refusal { try loadDrawing(scene: big) }, "`shape[0].each` names `v`, which has 1,204 items: one `each` makes at most 1,000 copies")
    }

    /// A `frame` formula keeps the scene's lists, so a bar grows from one list's value to another's.
    func testItemInAFrameFormula() throws {
        let url = scratch.appendingPathComponent("f.liven")
        try Data("""
        size = [64, 48]
        end = 3

        [data]
        before = [10, 20]
        after = [50, 60]

        [[shape]]
        id = "bar"
        kind = "rect"
        at = [32, 24]
        size = [40, 10]
        frame = { size = "= [40, mix(item(before, 0), item(after, 0), clamp(t - 1, 0, 1))]" }

        """.utf8).write(to: url)
        let s = try loadDrawing(scene: url)
        let run = try XCTUnwrap(s.run(of: .named("bar"), key: "size"))
        XCTAssertEqual(run.value(at: 0.5)?.description, "[40, 10]")
        XCTAssertEqual(run.value(at: 2)?.description, "[40, 50]")
    }

    // MARK: A prop's list params

    /// The prop `board` beside the scene: a list param `rows` whose sample is one row, a param `tag`, and a text
    /// per row.
    let board = """
    [params]
    rows = [{ name = "Sample", score = 1 }]
    tag = "No."

    [[shape]]
    each = "$rows"
    kind = "text"
    color = "ink"
    at = [0, "= i * 10"]
    size = [40, 10]
    text = "$tag $name"

    [[shape]]
    kind = "rect"
    color = "blue"
    at = [0, 0]
    size = ["= count(rows) * 10", 4]

    """

    func prop(_ name: String, _ text: String) throws {
        let folder = scratch.appendingPathComponent("props", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data(text.utf8).write(to: folder.appendingPathComponent("\(name).toml"))
    }

    func use(_ with: String) -> String {
        "[[shape]]\nprop = \"board\"\nat = [32, 24]\n" + (with.isEmpty ? "" : "with = { \(with) }\n")
    }

    func testAPropTakesTheScenesDataThroughAListParam() throws {
        try prop("board", board)
        let s = try drawn(use("rows = \"team\""))
        XCTAssertEqual(texts(s), ["No. Ann", "No. Raj", "No. Lee"])
        // A formula of the prop reads the list by the param's name.
        XCTAssertTrue(sizes(s).contains([30, 4]), "\(sizes(s))")
        XCTAssertEqual(s.actors.prefix(3).map { $0.copy?.label }, ["Ann", "Raj", "Lee"])
        // With no `with`, the prop draws its sample.
        let alone = try drawn(use(""))
        XCTAssertEqual(texts(alone), ["No. Sample"])
        XCTAssertTrue(sizes(alone).contains([10, 4]), "\(sizes(alone))")
        // A list written in place is handed as it is.
        let inPlace = try drawn(use("rows = [{ name = \"Kim\", score = 3 }, { name = \"Bo\", score = 9 }]"))
        XCTAssertEqual(texts(inPlace), ["No. Kim", "No. Bo"])
    }

    func testAPropsCopiesOverAListParamKeepItsFieldsWrittenOrder() throws {
        try prop("board", board)
        try Data("score,name\n7,Kim\n3,Bo\n".utf8).write(to: scratch.appendingPathComponent("ranks.csv"))
        let url = scratch.appendingPathComponent("ranked.liven")
        try Data(("size = [64, 48]\n\n[data]\nranks = { file = \"ranks.csv\" }\n\n" + use("rows = \"ranks\"")).utf8).write(to: url)
        let s = try XCTUnwrap(try loadDrawing(scene: url) as? Scene)
        XCTAssertEqual(texts(s), ["No. Kim", "No. Bo"])
        // Each copy goes by its row's first field as the file writes it, `score`, not the first in sorted order.
        XCTAssertEqual(s.actors.prefix(2).map { $0.copy?.label }, ["7", "3"])
    }

    func testWhatAPropsListParamRefuses() throws {
        try prop("board", board)
        XCTAssertEqual(refusal { try self.drawn(self.use("rows = \"teams\"")) },
                       "`shape[0].with.rows` is `teams`, which is no data of the scene (it has: names, none, scores, spots, team)")
        XCTAssertEqual(refusal { try self.drawn(self.use("rows = \"scores\"")) },
                       "`shape[0].with.rows` names `scores`, a list of numbers: the prop's `rows` takes rows")
        XCTAssertEqual(refusal { try self.drawn(self.use("rows = [\"Kim\"]")) },
                       "`shape[0].with.rows` is a list of words: the prop's `rows` takes rows")
        // A list param is read by its name, so the prop's own names may not take it.
        try prop("board", "bingo = \"let rows = 2\"\n" + board)
        XCTAssertTrue(refusal { try self.drawn(self.use("")) }.contains("its param `rows` is a list, read by its name, and `rows` is a `let` the prop reads"))
    }

    func testARowsFieldWinsOverAParamOfTheSameName() throws {
        try prop("board", board.replacingOccurrences(of: "tag = \"No.\"", with: "tag = \"No.\"\nname = \"Param\""))
        XCTAssertEqual(texts(try drawn(use("rows = \"team\""))), ["No. Ann", "No. Raj", "No. Lee"])
        // Outside a copy the param holds.
        try prop("board", """
        [params]
        rows = [{ name = "Sample", score = 1 }]
        name = "Param"

        [[shape]]
        kind = "text"
        color = "ink"
        at = [0, 0]
        size = [40, 10]
        text = "$name"

        """)
        XCTAssertEqual(texts(try drawn(use("rows = \"team\""))), ["Param"])
    }

    func testAPointOrASizeParamIsNoListParam() throws {
        XCTAssertNil(DataList.sample([0, 0]))
        XCTAssertNil(DataList.sample([24, 48]))
        XCTAssertNil(DataList.sample([] as [Any]))
        XCTAssertEqual(DataList.sample([[1, 2], [3, 4]])?.kind, .points)
        XCTAssertEqual(DataList.sample(["a"])?.kind, .words)
        try prop("box", """
        [params]
        spot = [0, 0]
        box = [24, 48]

        [[shape]]
        kind = "rect"
        color = "blue"
        at = "$spot"
        size = "$box"

        [[shape]]
        kind = "rect"
        color = "blue"
        at = [0, 0]
        size = ["= 2 * 3", 4]

        """)
        let s = try drawn("[[shape]]\nprop = \"box\"\nat = [32, 24]\nwith = { box = [10, 20] }\n")
        XCTAssertEqual(sizes(s), [[10, 20], [6, 4]])
    }

    // MARK: The examples

    var examples: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Examples")
    }

    func testTheChartsBarsAreEachScoresShareOfTheTallest() throws {
        let s = try XCTUnwrap(try loadDrawing(scene: examples.appendingPathComponent("chart.liven")) as? Scene)
        let bars = s.layout(at: s.until).items.compactMap { item -> Double? in
            guard case .shape = item.kind, item.address?.description.hasPrefix("shape[0]") == true, let o = item.outline else { return nil }
            return o.h
        }
        let scores = [42.0, 28, 35, 19, 31]
        XCTAssertEqual(bars.count, 5)
        for (h, score) in zip(bars, scores) { XCTAssertEqual(h, score / 42 * 600, accuracy: 1e-9) }
        XCTAssertEqual(bars.max() ?? 0, 600, accuracy: 1e-9)
        // A score is set as text from its number, a whole one without `.0`.
        XCTAssertEqual(texts(s), ["Ann", "Raj", "Lee", "Kim", "Bo", "42", "28", "35", "19", "31"])
    }

    func testTheLeaderboardDrawsTheCSVsNamesInItsOrder() throws {
        let s = try XCTUnwrap(try loadDrawing(scene: examples.appendingPathComponent("leaderboard.liven")) as? Scene)
        XCTAssertEqual(Array(texts(s).prefix(6)), ["Ann", "Raj", "Lee", "Kim", "Bo", "Sam"])
        XCTAssertEqual(Array(texts(s).suffix(6)), ["9120", "8740", "8105", "7660", "7012", "6480"])
    }
}
