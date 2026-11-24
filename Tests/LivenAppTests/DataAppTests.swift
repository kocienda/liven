import LivenKit
import XCTest
@testable import LivenAppCore

/// A scene's data in the app: the Document pane's Data rows, the `.data.json` watched beside the scene, the timeline's
/// copy rows named by their row, a template and Save As carrying the data the scene reads, and a list param's field.
final class DataAppTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var examples: URL { package.appendingPathComponent("Examples") }
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-data-app-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDown() { try? FileManager.default.removeItem(at: scratch) }

    func write(_ text: String, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
    }

    func testTheDataRowsSayHowManyOfWhatFromWhere() throws {
        let scene = scratch.appendingPathComponent("s.liven")
        try write("""
        size = [64, 48]

        [data]
        scores = [12, 40, 33]
        team = { file = "team.csv" }
        spots = [[1, 2], [3, 4]]
        none = []

        """, to: scene)
        try write("name,score\nAnn,40\nRaj,12\nLee,27\nKim,8\n", to: scratch.appendingPathComponent("team.csv"))
        try write(#"{"scores": [1, 2, 3, 4, 5]}"#, to: FolderExport.dataFile(for: scene))
        try write("[[1, 1], [2, 2]]", to: scratch.appendingPathComponent("other.json"))
        let given = GivenData(files: ["spots": scratch.appendingPathComponent("other.json")])
        let rows = DataListing.rows(of: try loadDrawing(scene: scene, data: given))
        XCTAssertEqual(rows.map(\.name), ["none", "scores", "spots", "team"])
        XCTAssertEqual(rows.map(\.detail), ["0 items · in the scene", "5 numbers · s.data.json", "2 points · handed in", "4 rows · team.csv"])
        // A scene with no data lists none.
        XCTAssertEqual(DataListing.rows(of: try loadDrawing(scene: examples.appendingPathComponent("hello.toml"))), [])
        XCTAssertEqual(DataListing.rows(of: try loadDrawing(scene: examples.appendingPathComponent("chart.liven"))), [DataListing.Row(name: "team", detail: "5 rows · in the scene")])
    }

    func testTheDataAndTheWordsBesideTheSceneAreWatchedWhetherOrNotTheyAreThere() {
        let scene = scratch.appendingPathComponent("s.liven")
        let options = Settings(UserDefaults(suiteName: "liven-data-\(UUID().uuidString)")!).options(for: scene)
        XCTAssertEqual(options.data, FolderExport.dataFile(for: scene))
        XCTAssertEqual(options.words, FolderExport.wordsFile(for: scene))
        XCTAssertFalse(FileManager.default.fileExists(atPath: FolderExport.dataFile(for: scene).path))
        XCTAssertEqual(options.watched, [FolderExport.bindingsFile(for: scene), FolderExport.dataFile(for: scene), FolderExport.wordsFile(for: scene)])
        XCTAssertEqual(OpenOptions().watched, [])
    }

    func testTheChartsCopyRowsAreNamedByTheTeamsNames() throws {
        let url = examples.appendingPathComponent("chart.liven")
        let scene = try XCTUnwrap(try loadDrawing(scene: url) as? Scene)
        let rows = TimelineRows.make(scene.schedule, file: try SceneFile(contentsOf: url))
        let copies = rows.filter { $0.copy != nil && $0.address == "group.bar" }.map(\.name)
        XCTAssertEqual(copies, ["Ann", "Raj", "Lee", "Kim", "Bo"])
        // A copy that counts rather than runs over a list keeps its number.
        let counted = "size = [64, 48]\n\n[[shape]]\nkind = \"disc\"\nid = \"dot\"\ncolor = \"blue\"\nsize = 4\neach = 3\nat = \"= [10 + i * 10, 10]\"\n"
        let plain = try XCTUnwrap(try loadDrawing(text: counted, at: scratch.appendingPathComponent("c.liven")) as? Scene)
        XCTAssertEqual(TimelineRows.make(plain.schedule, file: try SceneFile(text: counted)).filter { $0.copy != nil }.map(\.name), ["dot-1", "dot-2", "dot-3"])
    }

    func testATemplateAndSaveAsCarryTheDataTheSceneReads() throws {
        let project = scratch.appendingPathComponent("project")
        for name in ["leaderboard.liven", "leaderboard.csv", "props/board.toml"] {
            try write(try String(contentsOf: examples.appendingPathComponent(name), encoding: .utf8), to: project.appendingPathComponent(name))
        }
        let scene = project.appendingPathComponent("leaderboard.liven")
        try write(#"{"players": [{"name": "Zed", "score": 1}]}"#, to: FolderExport.dataFile(for: scene))
        // A words file beside the scene travels with it as its data does, under the copy's name.
        try write(#"{"source": "take.wav", "duration": 1, "locale": "en-US", "words": []}"#, to: FolderExport.wordsFile(for: scene))

        let library = Library(scratch.appendingPathComponent("library", isDirectory: true))
        try library.saveTemplate(of: scene, named: "Board", styles: nil).perform()
        let templates = library.folder(.templates)
        XCTAssertTrue(FileManager.default.fileExists(atPath: templates.appendingPathComponent("leaderboard.csv").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: templates.appendingPathComponent("Board.data.json").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: templates.appendingPathComponent("Board.words.json").path))
        let made = scratch.appendingPathComponent("elsewhere/new.liven")
        try library.newScene(from: templates.appendingPathComponent("Board.liven"), at: made).perform()
        XCTAssertTrue(FileManager.default.fileExists(atPath: scratch.appendingPathComponent("elsewhere/leaderboard.csv").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: scratch.appendingPathComponent("elsewhere/new.words.json").path))
        let drawn = try loadDrawing(scene: made, lenient: false)
        XCTAssertEqual(DataListing.rows(of: drawn), [DataListing.Row(name: "players", detail: "1 row · new.data.json")])

        // Save As carries the same.
        let to = scratch.appendingPathComponent("saved/copy.liven")
        let copy = try TemplateCopy.saveAs(scene, to: to, styles: nil)
        XCTAssertEqual(Set(copy.files.map { $0.to.lastPathComponent }), ["board.toml", "leaderboard.csv", "copy.data.json", "copy.words.json"])
        try copy.perform()
        XCTAssertEqual(DataListing.rows(of: try loadDrawing(scene: to, lenient: false)).map(\.detail), ["1 row · copy.data.json"])
    }

    func testAListParamsFieldShowsItsSampleBySize() throws {
        let declared = Params.declared(in: try SceneFile(contentsOf: examples.appendingPathComponent("props/board.toml")))
        XCTAssertEqual(declared.first { $0.name == "rows" }?.fallback, "1 row")
        XCTAssertEqual(declared.first { $0.name == "color" }?.fallback, "white")
    }
}
