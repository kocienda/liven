import XCTest
@testable import LivenKit

/// A scene's data: `[data]` written inline or naming a CSV or JSON file, the `<scene>.data.json` beside it, data
/// handed in, which stands in for which, the order a row's fields keep, and what is refused.
final class DataTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-data-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    @discardableResult
    func write(_ text: String, _ name: String) throws -> URL {
        let url = scratch.appendingPathComponent(name)
        try Data(text.utf8).write(to: url)
        return url
    }

    /// The scene written as `name` with `body` after a size, read.
    func load(_ body: String, _ name: String = "s.liven", given: GivenData = GivenData()) throws -> Drawing {
        let url = try write("size = [64, 48]\n\n" + body, name)
        return try loadDrawing(scene: url, data: given)
    }

    func data(_ body: String, _ name: String = "s.liven", given: GivenData = GivenData()) throws -> SceneData {
        try (load(body, name, given: given) as! Scene).env.data
    }

    func refusal(_ body: String, _ name: String = "s.liven", given: GivenData = GivenData(), file: StaticString = #filePath, line: UInt = #line) -> String {
        do {
            _ = try load(body, name, given: given)
            XCTFail("read without a refusal", file: file, line: line)
            return ""
        } catch {
            return "\(error)"
        }
    }

    func testInlineListsOfEachKind() throws {
        let d = try data("""
        [data]
        scores = [12, 40, 33.5]
        spots = [[100, 200], [300, 200]]
        names = ["Ann", "Raj"]
        none = []
        """)
        XCTAssertEqual(d.entries.map(\.name), ["names", "none", "scores", "spots"])
        let lists = d.lists
        XCTAssertEqual(lists["scores"]?.kind, .numbers)
        XCTAssertEqual(lists["scores"]?.items, [.number(12), .number(40), .number(33.5)])
        XCTAssertEqual(lists["spots"]?.items, [.point(100, 200), .point(300, 200)])
        XCTAssertEqual(lists["names"]?.items, [.word("Ann"), .word("Raj")])
        XCTAssertEqual(lists["none"]?.kind, nil)
        XCTAssertEqual(lists["none"]?.count, 0)
        XCTAssertEqual(lists["scores"]?.tomlValue as? [Double], [12, 40, 33.5])
        XCTAssertEqual(lists["spots"]?.tomlValue as? [[Double]], [[100, 200], [300, 200]])
        XCTAssertEqual(lists["names"]?.label(at: 1), "Raj")
        XCTAssertEqual(lists["spots"]?.label(at: 0), "[100, 200]")
        XCTAssertEqual(lists["scores"]?.fields(at: 2)["item"] as? Double, 33.5)
        XCTAssertTrue(d.entries.allSatisfy { $0.source == .scene })
    }

    func testRowsKeepTheirFieldsInTheOrderWritten() throws {
        let d = try data("""
        [[data.team]]
        score = 40
        name = "Ann"
        spot = [1, 2]

        [[data.team]]
        score = 12
        name = "Raj"
        spot = [3, 4]

        [data]
        inline = [{ zeta = 1, alpha = "a" }, { zeta = 2, alpha = "b" }]
        """)
        let team = try XCTUnwrap(d.lists["team"])
        XCTAssertEqual(team.kind, .rows)
        XCTAssertEqual(team.fields, ["score", "name", "spot"])
        XCTAssertEqual(team.rows[1], ["score": .number(12), "name": .word("Raj"), "spot": .point(3, 4)])
        XCTAssertEqual(team.label(at: 0), "40")
        XCTAssertEqual(team.fields(at: 0)["name"] as? String, "Ann")
        XCTAssertEqual(team.described, "2 rows (score, name, spot)")
        XCTAssertEqual(d.lists["inline"]?.fields, ["zeta", "alpha"])
    }

    func testAJSONSceneKeepsItsRowsFieldOrderFromTheText() throws {
        let url = try write(#"{"size": [64, 48], "data": {"team": [{"zed": 1, "abe": "x"}, {"zed": 2, "abe": "y"}]}}"#, "s.json")
        let d = try (loadDrawing(scene: url) as! Scene).env.data
        XCTAssertEqual(d.lists["team"]?.fields, ["zed", "abe"])
    }

    func testACSVFileWithQuotesCRLFAndABOM() throws {
        let csv = "\u{FEFF}name,score,note\r\n\"Smith, Ann\",40,\"said \"\"hi\"\"\"\r\nRaj,-1.5e2,\"two\r\nlines\"\r\nLee,7,7x\r\n\r\n"
        try write(csv, "team.csv")
        let d = try data("[data]\nteam = { file = \"team.csv\" }\n")
        let team = try XCTUnwrap(d.lists["team"])
        XCTAssertEqual(team.fields, ["name", "score", "note"])
        XCTAssertEqual(team.count, 3)
        XCTAssertEqual(team.rows[0], ["name": .word("Smith, Ann"), "score": .number(40), "note": .word("said \"hi\"")])
        XCTAssertEqual(team.rows[1]["score"], .number(-150))
        XCTAssertEqual(team.rows[1]["note"], .word("two\nlines"))
        XCTAssertEqual(team.rows[2]["score"], .number(7))
        XCTAssertEqual(team.rows[2]["note"], .word("7x"))
        // `inf` parses as a Double but is no number written in digits, so its column is words.
        XCTAssertEqual(try CSVData.parse("best\ninf\n", file: "best.csv").rows[0]["best"], .word("inf"))
        XCTAssertEqual(d.entries[0].source, .file(scratch.appendingPathComponent("team.csv")))
    }

    func testACSVWithAHeaderAndNoRowsIsAnEmptyListOfRows() throws {
        try write("name,score\n", "team.csv")
        let team = try XCTUnwrap(data("[data]\nteam = { file = \"team.csv\" }\n").lists["team"])
        XCTAssertEqual(team.kind, .rows)
        XCTAssertEqual(team.fields, ["name", "score"])
        XCTAssertEqual(team.count, 0)
    }

    func testJSONFilesOfRowsAndOfPoints() throws {
        try write(#"[{"name": "Ann", "score": 40, "at": [1, 2]}, {"name": "Raj", "score": 12, "at": [3, 4]}]"#, "team.json")
        try write("[[1, 2], [3.5, 4]]", "spots.json")
        let d = try data("[data]\nteam = { file = \"team.json\" }\nspots = { file = \"spots.json\" }\n")
        XCTAssertEqual(d.lists["team"]?.fields, ["name", "score", "at"])
        XCTAssertEqual(d.lists["team"]?.rows[1]["at"], .point(3, 4))
        XCTAssertEqual(d.lists["spots"]?.items, [.point(1, 2), .point(3.5, 4)])
    }

    func testTheFileBesideStandsInAndWhatIsHandedInStandsInOverIt() throws {
        try write(#"{"team": [{"name": "Beside", "score": 2}], "scores": [7]}"#, "s.data.json")
        let handed = try write("name,score\nHanded,3\n", "other.csv")
        let body = "[data]\nscores = [1, 2]\n\n[[data.team]]\nname = \"Own\"\nscore = 1\n"
        let beside = try data(body)
        XCTAssertEqual(beside.lists["team"]?.rows[0]["name"], .word("Beside"))
        XCTAssertEqual(beside.lists["scores"]?.items, [.number(7)])
        XCTAssertEqual(beside.entries.first { $0.name == "team" }?.source, .beside(scratch.appendingPathComponent("s.data.json")))
        let drawing = try load(body, given: GivenData(files: ["team": handed]))
        let d = (drawing as! Scene).env.data
        XCTAssertEqual(d.lists["team"]?.rows[0]["name"], .word("Handed"))
        XCTAssertEqual(d.lists["scores"]?.items, [.number(7)], "what is not handed in is still read from beside")
        XCTAssertEqual(d.entries.first { $0.name == "team" }?.source, .handed(handed))
        // Every file read is watched.
        XCTAssertTrue(drawing.sources.contains(handed))
        XCTAssertTrue(drawing.sources.contains(scratch.appendingPathComponent("s.data.json")))
        XCTAssertTrue((drawing as! Scene).summary.contains("data team: 1 row (name, score), handed in, from other.csv"), "\((drawing as! Scene).summary)")
    }

    func testAFileTheSceneNamesIsAmongItsSources() throws {
        let csv = try write("v\n1\n", "v.csv")
        let drawing = try load("[data]\nv = { file = \"v.csv\" }\n")
        XCTAssertEqual(drawing.sources.first, scratch.appendingPathComponent("s.liven"))
        XCTAssertTrue(drawing.sources.contains(csv))
        XCTAssertTrue((drawing as! Scene).summary.contains("data v: 1 row (v), from v.csv"))
    }

    func testASceneWithoutDataReadsNone() throws {
        let drawing = try load("[[shape]]\nkind = \"disc\"\nat = [1, 1]\nsize = 2\n")
        XCTAssertTrue((drawing as! Scene).env.data.isEmpty)
        XCTAssertEqual(drawing.sources, [scratch.appendingPathComponent("s.liven")])
    }

    func testDataHandedToEveryScenePassesOverASceneWithoutTheName() throws {
        let handed = try write("v\n1\n", "v.csv")
        let d = try data("[data]\nscores = [1]\n", given: GivenData(files: ["team": handed], forAll: true))
        XCTAssertEqual(d.entries.map(\.name), ["scores"])
    }

    func testWhatIsRefused() throws {
        XCTAssertEqual(refusal("[data]\nscores = [12, \"x\"]\n"), "`data.scores[1]` is a word: the list's first item is a number")
        XCTAssertEqual(refusal("[data]\nscores = [12, true]\n"), "`data.scores[1]` is true: an item is a number, a point [x, y], a word or a row")
        XCTAssertEqual(refusal("[data]\nteam = [{ name = \"a\", score = 1 }, { name = \"b\", points = 2 }]\n"), "`data.team[1]` has the fields name, points: the first row has name, score")
        XCTAssertEqual(refusal("[data]\nteam = [{ name = \"a\", score = true }]\n"), "`data.team[0].score` is true: a field is a number, a point [x, y] or a word")
        XCTAssertEqual(refusal("[data]\n\"bad name\" = [1]\n"), "`data.bad name`: `bad name` is not a name: letters, digits and `_`, not starting with a digit")
        XCTAssertEqual(refusal("[data]\nteam = { path = \"t.csv\" }\n"), "`data.team` is a list, or `{ file = \"…\" }` naming a .csv or .json file beside the movie")
        XCTAssertEqual(refusal("data = 3\n"), "`data` is a table of lists by name, as `[data]` with `scores = [12, 40]` under it")

        try write("First Name,score\nAnn,1\n", "names.csv")
        XCTAssertEqual(refusal("[data]\nteam = { file = \"names.csv\" }\n"), "names.csv, line 1: the field `First Name` is not a name: letters, digits and `_`, not starting with a digit")
        try write("a,b,c\n1,2,3\n\n4,5\n", "short.csv")
        XCTAssertEqual(refusal("[data]\nteam = { file = \"short.csv\" }\n"), "short.csv, line 3: 1 cell, where the header has 3")
        try write("a,b,c\n1,2,3\n4,5\n", "short2.csv")
        XCTAssertEqual(refusal("[data]\nteam = { file = \"short2.csv\" }\n"), "short2.csv, line 3: 2 cells, where the header has 3")

        let missing = scratch.appendingPathComponent("gone.csv")
        XCTAssertEqual(refusal("[data]\nteam = { file = \"gone.csv\" }\n"), "`data.team.file` is `gone.csv`: no such file (looked for \(missing.path))")
        try write("[1, 2,\n  oops]", "bad.json")
        let bad = refusal("[data]\nteam = { file = \"bad.json\" }\n")
        XCTAssertTrue(bad.hasPrefix("bad.json does not read as JSON: "), bad)
        XCTAssertTrue(bad.contains("line 2"), bad)
        try write("[1, \"x\"]", "mixed.json")
        XCTAssertEqual(refusal("[data]\nv = { file = \"mixed.json\" }\n"), "mixed.json: `v[1]` is a word: the list's first item is a number")

        let many = "[" + Array(repeating: "1", count: DataList.most + 1).joined(separator: ",") + "]"
        try write(many, "many.json")
        XCTAssertEqual(refusal("[data]\nv = { file = \"many.json\" }\n"), "many.json: `v`: 100,001 items: a list holds at most 100,000")

        let other = try write("v\n1\n", "o.csv")
        XCTAssertEqual(refusal("[data]\nscores = [1]\nteam = [1]\n", given: GivenData(files: ["team2": other])), "--data team2: the movie has no data `team2` (it has: scores, team)")
        XCTAssertEqual(refusal("[[shape]]\nkind = \"disc\"\nat = [1, 1]\nsize = 2\n", given: GivenData(files: ["team2": other])), "--data team2: the movie has no data `team2` (it has none)")
        try write(#"{"team2": [1]}"#, "s.data.json")
        XCTAssertEqual(refusal("[data]\nscores = [1]\nteam = [1]\n"), "s.data.json: `team2` is no data of the movie (it has: scores, team)")
    }

    func testCSVNumbersAreDigitsOnly() {
        for s in ["1", "-2", "+3.5", ".5", "5.", "1e3", "2.5E-2"] { XCTAssertTrue(CSVData.isNumber(s), s) }
        for s in ["", "-", ".", "e3", "1e", "inf", "nan", "0x10", "1,000", " 1", "1.2.3"] { XCTAssertFalse(CSVData.isNumber(s), s) }
    }

    func testJSONOrderScansPastStringsAndNesting() {
        let text = #"{"a": {"x": "[{\"no\": 1}]", "y": [1, {"z": 2}]}, "team": [ {"b\"q": 1, "nest": {"in": 2}, "c": [3]}, {"c": 1} ]}"#
        XCTAssertEqual(JSONOrder.firstRowKeys(in: text, path: ["team"]), ["b\"q", "nest", "c"])
        XCTAssertNil(JSONOrder.firstRowKeys(in: text, path: ["missing"]))
        XCTAssertEqual(JSONOrder.firstRowKeys(in: #"[{"k": 1, "j": 2}]"#, path: []), ["k", "j"])
        XCTAssertNil(JSONOrder.firstRowKeys(in: "[1, 2]", path: []))
        XCTAssertEqual(JSONOrder.firstRowKeys(in: #"{"data": {"t": [{"q": 1, "p": 2}]}}"#, path: ["data", "t"]), ["q", "p"])
    }
}
