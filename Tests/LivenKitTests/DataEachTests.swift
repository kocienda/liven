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
        let url = scratch.appendingPathComponent("c.liven")
        // A CSV column is one kind, so rows written in place carry the two.
        try Data("size = [64, 48]\n\n[data]\nboard = [{ name = \"Ann\", score = 40 }, { name = \"Raj\", score = \"\" }]\n".utf8).write(to: url)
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

    /// A scene of `body` over `cells.csv`, its text `csv`, read as the list `cells`, in a folder of its own.
    func overCSV(_ csv: String, _ body: String) throws -> Scene {
        let folder = scratch.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data(csv.utf8).write(to: folder.appendingPathComponent("cells.csv"))
        let url = folder.appendingPathComponent("c.liven")
        try Data(("size = [64, 48]\n\n[data]\ncells = { file = \"cells.csv\" }\n" + body).utf8).write(to: url)
        let drawing = try loadDrawing(scene: url)
        return try XCTUnwrap(drawing as? Scene)
    }

    let word = "[[shape]]\neach = \"cells\"\nkind = \"text\"\ncolor = \"ink\"\nat = [1, 1]\nsize = [4, 4]\n"

    /// A word from data filled into a text is that text, whatever it starts with: never read again as a formula,
    /// alone or with other text, and a `==` it starts with keeps both signs.
    func testAWordFromDataIsDrawnAsWritten() throws {
        let s = try overCSV("name\n=1/0\n=1+1\n==x\n", word + "text = \"$name\"\n")
        XCTAssertEqual(texts(s), ["=1/0", "=1+1", "==x"])
        let mixed = try overCSV("name\n=1+1\n", word + "text = \"$name, then more\"\n")
        XCTAssertEqual(texts(mixed), ["=1+1, then more"])
    }

    /// A word filled bare into a formula is refused, naming the list, its source, the row and the field; inside a
    /// quoted name it is part of the name, and a number is written as a formula reads it.
    func testAWordInAFormulaIsRefused() throws {
        let why = refusal { try self.overCSV("name,score\nAnn,s\nRaj,t\n", self.word + "text = \"$name\"\nopacity = \"= $score / 10\"\n") }
        XCTAssertTrue(why.contains("`$score` is the word `s`, the field `score` of row 1 of `cells` (from cells.csv),"), why)
        XCTAssertTrue(why.contains("a formula reads a word in quotes: write it `'$score'`"), why)
        let fine = try overCSV("name,score\nAnn,4\nRaj,6\n", word + "text = \"$name\"\nopacity = \"= $score / 10\"\n")
        XCTAssertEqual(texts(fine), ["Ann", "Raj"])
    }

    /// A CSV number keeps the text its cell wrote: a text draws `007` and `1.50` as written, alone and among other
    /// words, and a formula reads their values.
    func testACSVNumberIsDrawnAsWrittenAndReadAsItsValue() throws {
        let csv = "name,score\nAnn,007\nRaj,1.50\nLee,12\n"
        let list = try CSVData.parse(csv, file: "cells.csv")
        XCTAssertEqual(list.rows[0]["score"], .number(7))
        XCTAssertEqual(list.rows[1]["score"], .number(1.5))
        XCTAssertEqual(list.text(at: 0, "score"), "007")
        XCTAssertNil(list.text(at: 2, "score"), "a number written as it reads keeps no text")
        XCTAssertEqual(texts(try overCSV(csv, word + "text = \"$score\"\n")), ["007", "1.50", "12"])
        XCTAssertEqual(texts(try overCSV(csv, word + "text = \"$name: $score\"\n")), ["Ann: 007", "Raj: 1.50", "Lee: 12"])
        XCTAssertEqual(texts(try overCSV(csv, word + "text = \"= $score * 2\"\n")), ["14", "3", "24"])
        XCTAssertEqual(try overCSV("id,name\n007,Ann\n", word + "text = \"$name\"\n").layout(at: 0).items.compactMap(\.copy?.label), ["007"])
    }

    /// An unquoted cell is trimmed of its spaces and a quoted one keeps them, so ` 4 ` is a number.
    func testAnUntrimmedCSVCellIsTrimmed() throws {
        let list = try CSVData.parse("name, score\n Ann , 4 \n\" Raj \" ,\t6\n", file: "cells.csv")
        XCTAssertEqual(list.fields, ["name", "score"])
        XCTAssertEqual(list.rows[0], ["name": .word("Ann"), "score": .number(4)])
        XCTAssertEqual(list.rows[1], ["name": .word(" Raj "), "score": .number(6)])
        XCTAssertTrue(list.texts.isEmpty)
    }

    /// An empty cell in a column of numbers is refused with the file, its line and the field; in a column of words
    /// it is an empty word.
    func testAnEmptyCellInAColumnOfNumbersIsRefused() throws {
        let why = refusal { try CSVData.parse("name,score\nAnn,4\nRaj,\nLee,7\n", file: "cells.csv") }
        XCTAssertTrue(why.contains("cells.csv, line 3: the field `score` is empty, in a column of numbers"), why)
        let words = try CSVData.parse("name,score\n,4\nRaj,5\n", file: "cells.csv")
        XCTAssertEqual(words.rows[0]["name"], .word(""))
    }

    /// A column whose cells are not all numbers is a column of words, its number-like cells among them: drawn as
    /// written, and refused bare in a formula.
    func testAColumnOfMixedCellsIsReadAsWords() throws {
        let csv = "name,score\nAnn,4\nRaj,t\n"
        let list = try CSVData.parse(csv, file: "cells.csv")
        XCTAssertEqual(list.rows.map { $0["score"] }, [.word("4"), .word("t")])
        XCTAssertEqual(texts(try overCSV(csv, word + "text = \"$score\"\n")), ["4", "t"])
        let why = refusal { try self.overCSV(csv, self.word + "text = \"$name\"\nopacity = \"= $score / 10\"\n") }
        XCTAssertTrue(why.contains("`$score` is the word `4`, the field `score` of row 1 of `cells`"), why)
    }

    /// `$$` writes a `$` under an `each` over data, in a text with a field beside it and alone.
    func testALiteralDollarUnderAnEachOverData() throws {
        let s = try drawn("[[shape]]\neach = \"team\"\nkind = \"text\"\ncolor = \"ink\"\nat = [1, 1]\nsize = [4, 4]\ntext = \"$name: $$$score, in $$USD\"\n")
        XCTAssertEqual(texts(s), ["Ann: $40, in $USD", "Raj: $12, in $USD", "Lee: $27, in $USD"])
    }

    /// A use's `with` reaches its cast member as written: a text it escapes with `==` stays escaped through the param.
    func testAWordACastMemberIsGivenIsDrawnAsWritten() throws {
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
        try Data("[params]\nlabel = \"x\"\n\n[[shape]]\nkind = \"text\"\ncolor = \"ink\"\nat = [1, 1]\nsize = [4, 4]\ntext = \"$label\"\n".utf8)
            .write(to: scratch.appendingPathComponent("props/tag.toml"))
        let s = try drawn("[[shape]]\ncast-member = \"tag\"\nat = [10, 10]\nwith = { label = \"==1+1\" }\n")
        XCTAssertEqual(texts(s), ["=1+1"])
    }

    // MARK: - Words a formula gives

    /// A word a formula gives lands on the keys that take one, and differs per copy: a kind, a color, a text, a
    /// font, a case, a draw's pen and an act's ease.
    func testAWordAFormulaGivesLandsOnTheKeysThatTakeOne() throws {
        let s = try scene("""
        [[shape]]
        each = 2
        kind = "= if mod(i, 2) == 0 then 'rect' else 'disc'"
        color = "= if mod(i, 2) == 0 then 'blue' else 'ink'"
        at = [1, 1]
        size = [4, 4]

        [[shape]]
        each = 2
        kind = "text"
        color = "ink"
        text = "= join('n', i + 1, ' of ', n)"
        font = "= if i == 0 then 'IBM Plex Mono' else 'IBM Plex Serif'"
        case = "= if i == 0 then 'upper' else 'lower'"
        at = [1, 1]
        size = [4, 4]
        draw = { at = 0, dur = 1, pen = "= 'hand'" }
        fly = { land = 0.5, from = [0, 0], ease = "= if i == 0 then 'linear' else 'out-cubic'" }

        """, top: "end = 2")
        XCTAssertEqual(s.actors.map(\.kind), ["rect", "disc", "text", "text"])
        let style = s.env.style
        func fill(_ k: Int) -> CGColor? {
            guard let paint = (s.actors[k].shape as? Outlined)?.paint, case .color(let c)? = paint.fill else { return nil }
            return c
        }
        XCTAssertEqual(fill(0), try style.color("blue"))
        XCTAssertEqual(fill(1), try style.color("ink"))
        XCTAssertEqual(texts(s), ["N1 OF 2", "n2 of 2"])
        XCTAssertEqual((s.actors[2].shape as? Word)?.face?.family, "IBM Plex Mono")
        XCTAssertEqual((s.actors[3].shape as? Word)?.face?.family, "IBM Plex Serif")
        XCTAssertEqual(s.actors[2].draws.map(\.hand), [true])
        guard case .fly(let first) = s.actors[2].enter, case .fly(let second) = s.actors[3].enter else { return XCTFail("not flights") }
        XCTAssertEqual(first.ease, .linear)
        XCTAssertEqual(second.ease, Curve.named("out-cubic"))
    }

    /// A word a formula gives is never read again as a formula, whatever it starts with: on a text, and handed to a
    /// cast member through `with`, where the cast member works out formulas of its own; a param's word colors the copy.
    func testAWordAFormulaGivesIsNeverReadAgain() throws {
        let alone = try drawn("[[shape]]\nkind = \"text\"\ncolor = \"ink\"\nat = [1, 1]\nsize = [4, 4]\ntext = \"= '=1+1'\"\n")
        XCTAssertEqual(texts(alone), ["=1+1"])
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
        try Data("[params]\nlabel = \"x\"\ncolor = \"ink\"\n\n[[shape]]\nkind = \"text\"\ncolor = \"$color\"\nat = [1, 1]\nsize = [\"= 2 * 2\", 4]\ntext = \"$label\"\n".utf8)
            .write(to: scratch.appendingPathComponent("props/tag.toml"))
        let s = try drawn("""
        [[shape]]
        cast-member = "tag"
        each = 2
        at = [10, 10]
        with = { label = "= if i == 0 then '=1+1' else join('n', i)", color = "= if i == 0 then 'blue' else 'ink'" }

        """)
        XCTAssertEqual(texts(s), ["=1+1", "n1"])
        let words = s.actors.compactMap { $0.shape as? Word }
        guard case .color(let blue)? = words.first?.paint.fill, case .color(let ink)? = words.last?.paint.fill else { return XCTFail("not colors") }
        XCTAssertEqual(blue, try s.env.style.color("blue"))
        XCTAssertEqual(ink, try s.env.style.color("ink"))
    }

    /// A key that takes text refuses a number or a point from a formula, and one that takes a number or a point
    /// refuses a word, each naming the key, what it takes and what the formula gave; `text` takes a number.
    func testAKeyRefusesAKindItDoesNotTake() throws {
        let shape = "[[shape]]\nkind = \"text\"\ncolor = \"ink\"\nat = [1, 1]\nsize = [4, 4]\ntext = \"x\"\n"
        XCTAssertEqual(refusal { try self.drawn(shape + "font = \"= 3\"\n") }, "`shape[0].font` must be a word: it is written `= 3`, which gives a number (3)")
        XCTAssertEqual(refusal { try self.drawn(shape + "case = \"= [1, 2]\"\n") }, "`shape[0].case` must be a word: it is written `= [1, 2]`, which gives a point ([1, 2])")
        XCTAssertEqual(refusal { try self.drawn(shape + "tilt = \"= 'x'\"\n") }, "`shape[0].tilt` must be a number: it is written `= 'x'`, which gives a word ('x')")
        XCTAssertEqual(refusal { try self.drawn(shape + "draw = { at = 0, dur = 1, pen = \"= 3\" }\n") }, "`shape[0].draw.pen` must be a word: it is written `= 3`, which gives a number (3)")
        XCTAssertTrue(refusal { try self.drawn(shape + "fly = { land = 1, from = [0, 0], ease = \"= 2\" }\n") }.hasSuffix(": it is written `= 2`, which gives a number (2)"))
        XCTAssertTrue(refusal { try self.drawn(shape + "enter = { move = \"fade-in\", ease = \"= 2\" }\n") }.hasSuffix(": it is written `= 2`, which gives a number (2)"), "a named move's use says what its formula gave")
        let block = "[[shape]]\nkind = \"rect\"\nat = [1, 1]\n"
        XCTAssertEqual(refusal { try self.drawn(block + "size = \"= 'big'\"\n") }, "`shape[0].size` must be a list of numbers: it is written `= 'big'`, which gives a word ('big')")
        XCTAssertEqual(refusal { try self.drawn(block + "size = [4, 4]\ncolor = \"= 3\"\n") }, "`shape[0].color` is a color, a gradient's name, or a gradient table: it is written `= 3`, which gives a number (3)")
        XCTAssertEqual(refusal { try self.drawn("[[shape]]\nkind = \"= 3\"\nat = [1, 1]\nsize = [4, 4]\n") }, "`shape[0].kind` must be a word: it is written `= 3`, which gives a number (3)")
        XCTAssertEqual(refusal { try self.drawn(shape.replacingOccurrences(of: "text = \"x\"", with: "text = \"= [1, 2]\"")) }, "`shape[0].text` must be a word or a number: it is written `= [1, 2]`, which gives a point ([1, 2])")
        XCTAssertEqual(texts(try drawn(shape.replacingOccurrences(of: "text = \"x\"", with: "text = \"= 3 + 1\""))), ["4"], "a text takes a number")
    }

    /// `'$name'` reads a row's word as a word; a bare `$name` that holds one is refused, saying to quote it; a word
    /// with a `'` in it is refused where it is filled into quotes, naming the field and the row.
    func testARowsWordInQuotesIsAWord() throws {
        let s = try drawn("[[shape]]\neach = \"team\"\nkind = \"text\"\nat = [1, 1]\nsize = [4, 4]\ncolor = \"= if '$name' == 'Raj' then 'blue' else 'ink'\"\ntext = \"= join('$name', ': ', $score)\"\n")
        XCTAssertEqual(texts(s), ["Ann: 40", "Raj: 12", "Lee: 27"])
        let words = s.actors.compactMap { $0.shape as? Word }
        guard case .color(let raj)? = words[1].paint.fill, case .color(let ann)? = words[0].paint.fill else { return XCTFail("not colors") }
        XCTAssertEqual(raj, try s.env.style.color("blue"))
        XCTAssertEqual(ann, try s.env.style.color("ink"))
        let bare = refusal { try self.drawn("[[shape]]\neach = \"team\"\nkind = \"text\"\ncolor = \"ink\"\nat = [1, 1]\nsize = [4, 4]\ntext = \"= if $name == 'Ann' then 'a' else 'b'\"\n") }
        XCTAssertTrue(bare.contains("`$name` is the word `Ann`, the field `name` of row 1 of `team` (in the scene), and a formula reads a word in quotes: write it `'$name'`"), bare)
        let quote = refusal { try self.overCSV("name\nAnn\nO'Neil\n", self.word + "text = \"= join('$name', '!')\"\n") }
        XCTAssertTrue(quote.contains("`$name` is `O'Neil`, the field `name` of row 2 of `cells` (from cells.csv), which holds a `'`"), quote)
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
        XCTAssertTrue(unknown.contains("asks for `$nmae`, which is no field of `team` (in the scene): it has name, score, and `$$` writes a `$`"), unknown)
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

    // MARK: A cast member's list params

    /// The cast member `board` beside the scene: a list param `rows` whose sample is one row, a param `tag`, and a text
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

    func castMember(_ name: String, _ text: String) throws {
        let folder = scratch.appendingPathComponent("props", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data(text.utf8).write(to: folder.appendingPathComponent("\(name).toml"))
    }

    func use(_ with: String) -> String {
        "[[shape]]\ncast-member = \"board\"\nat = [32, 24]\n" + (with.isEmpty ? "" : "with = { \(with) }\n")
    }

    func testACastMemberTakesTheScenesDataThroughAListParam() throws {
        try castMember("board", board)
        let s = try drawn(use("rows = \"team\""))
        XCTAssertEqual(texts(s), ["No. Ann", "No. Raj", "No. Lee"])
        // A formula of the cast member reads the list by the param's name.
        XCTAssertTrue(sizes(s).contains([30, 4]), "\(sizes(s))")
        XCTAssertEqual(s.actors.prefix(3).map { $0.copy?.label }, ["Ann", "Raj", "Lee"])
        // With no `with`, the cast member draws its sample.
        let alone = try drawn(use(""))
        XCTAssertEqual(texts(alone), ["No. Sample"])
        XCTAssertTrue(sizes(alone).contains([10, 4]), "\(sizes(alone))")
        // A list written in place is handed as it is.
        let inPlace = try drawn(use("rows = [{ name = \"Kim\", score = 3 }, { name = \"Bo\", score = 9 }]"))
        XCTAssertEqual(texts(inPlace), ["No. Kim", "No. Bo"])
    }

    func testACastMembersCopiesOverAListParamKeepItsFieldsWrittenOrder() throws {
        try castMember("board", board)
        try Data("score,name\n7,Kim\n3,Bo\n".utf8).write(to: scratch.appendingPathComponent("ranks.csv"))
        let url = scratch.appendingPathComponent("ranked.liven")
        try Data(("size = [64, 48]\n\n[data]\nranks = { file = \"ranks.csv\" }\n\n" + use("rows = \"ranks\"")).utf8).write(to: url)
        let s = try XCTUnwrap(try loadDrawing(scene: url) as? Scene)
        XCTAssertEqual(texts(s), ["No. Kim", "No. Bo"])
        // Each copy goes by its row's first field as the file writes it, `score`, not the first in sorted order.
        XCTAssertEqual(s.actors.prefix(2).map { $0.copy?.label }, ["7", "3"])
    }

    func testWhatACastMembersListParamRefuses() throws {
        try castMember("board", board)
        XCTAssertEqual(refusal { try self.drawn(self.use("rows = \"teams\"")) },
                       "`shape[0].with.rows` is `teams`, which is no data of the scene (it has: names, none, scores, spots, team)")
        XCTAssertEqual(refusal { try self.drawn(self.use("rows = \"scores\"")) },
                       "`shape[0].with.rows` names `scores`, a list of numbers: the cast member's `rows` takes rows")
        XCTAssertEqual(refusal { try self.drawn(self.use("rows = [\"Kim\"]")) },
                       "`shape[0].with.rows` is a list of words: the cast member's `rows` takes rows")
        // A list param is read by its name, so the cast member's own names may not take it.
        try castMember("board", "bingo = \"let rows = 2\"\n" + board)
        XCTAssertTrue(refusal { try self.drawn(self.use("")) }.contains("its param `rows` is a list, read by its name, and `rows` is a `let` the cast member reads"))
    }

    func testARowsFieldWinsOverAParamOfTheSameName() throws {
        try castMember("board", board.replacingOccurrences(of: "tag = \"No.\"", with: "tag = \"No.\"\nname = \"Param\""))
        XCTAssertEqual(texts(try drawn(use("rows = \"team\""))), ["No. Ann", "No. Raj", "No. Lee"])
        // Outside a copy the param holds.
        try castMember("board", """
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
        try castMember("box", """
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
        let s = try drawn("[[shape]]\ncast-member = \"box\"\nat = [32, 24]\nwith = { box = [10, 20] }\n")
        XCTAssertEqual(sizes(s), [[10, 20], [6, 4]])
    }

    // MARK: The examples

    var examples: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Examples")
    }

    /// `Examples/words.liven`: each tile's label is joined and formatted, its color mixed from teal to violet, and the
    /// last tile's word chosen by an `if`; it needs nothing beside it.
    func testTheWordsExampleWorksItsWordsOut() throws {
        let s = try XCTUnwrap(try loadDrawing(scene: examples.appendingPathComponent("words.liven")) as? Scene)
        XCTAssertEqual(texts(s), ["1,250", "2,500", "5,000", "10,000", "20,000",
                                  "20% of 5", "40% of 5", "60% of 5", "80% of 5", "100% of 5",
                                  "STEP 1", "STEP 2", "STEP 3", "STEP 4", "BEST"])
        let style = s.env.style
        let fills = s.actors.compactMap { a -> CGColor? in
            guard a.kind == "rect", let paint = (a.shape as? Outlined)?.paint, case .color(let c)? = paint.fill else { return nil }
            return c
        }
        XCTAssertEqual(fills.count, 5)
        XCTAssertEqual(fills.first, try style.color("teal"))
        XCTAssertEqual(fills.last, try style.color("violet"))
        XCTAssertEqual(fills[2], rgb(Bingo.hexWord(Ink.mix(try style.color("teal"), try style.color("violet"), 0.5))))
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
