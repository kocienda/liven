import LivenAppCore
import LivenKit
import XCTest

/// New Prop…: where it writes, the name it refuses, and the starter it writes, which draws on both of Tooled's
/// grounds.
final class NewPropTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("NewPropTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    /// From the File menu it writes beside a saved scene, else into Shared, and nowhere with neither.
    func testTheFileMenuWritesBesideTheSceneElseIntoShared() {
        let scene = scratch.appendingPathComponent("show.liven")
        let library = Library(scratch.appendingPathComponent("library", isDirectory: true))
        XCTAssertEqual(NewProp.folder(scene: scene, library: library), Library.propsFolder(of: scene))
        XCTAssertEqual(NewProp.folder(scene: scene, library: nil), Library.propsFolder(of: scene))
        XCTAssertEqual(NewProp.folder(scene: nil, library: library), library.folder(.props))
        XCTAssertNil(NewProp.folder(scene: nil, library: nil))
    }

    /// A name that is no file's name, and one a prop there already has, are refused, and nothing is written.
    func testItRefusesANameThatIsNoFileNameOrIsTaken() throws {
        let props = scratch.appendingPathComponent("props", isDirectory: true)
        for typed in ["", "  ", "lamp.toml", "a/b"] {
            XCTAssertThrowsError(try NewProp.write(named: typed, in: props), "`\(typed)`")
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: props.path))

        let lamp = try NewProp.write(named: " lamp ", in: props)
        XCTAssertEqual(lamp, props.appendingPathComponent("lamp.toml"))
        try Data("label = \"mine\"\n".utf8).write(to: lamp)
        XCTAssertThrowsError(try NewProp.write(named: "lamp", in: props)) { error in
            XCTAssertEqual("\(error)", "There is a prop named `lamp` there already. Choose another name, or open that one with Edit Prop.")
        }
        XCTAssertEqual(try String(contentsOf: lamp, encoding: .utf8), "label = \"mine\"\n", "the one there is left as it was")
    }

    /// The starter is a prop: its label is the name, and it carries every way the manner draws.
    func testTheStarterIsAPropInTheMannersShape() throws {
        let text = NewProp.starter(named: "lamp")
        let file = try SceneFile(text: text)
        XCTAssertEqual(file.values["label"] as? String, "lamp")
        XCTAssertEqual(file.values["height"] as? Double ?? (file.values["height"] as? Int).map(Double.init), 240)
        XCTAssertEqual(file.values["lines"] as? String, "scale")
        XCTAssertNotNil(file.values["about"] as? String)
        for way in ["edge = true", "color = \"hide\"", "color = \"cobalt\"", "fill = false", "core = ", "shed_below = ", "each = "] {
            XCTAssertTrue(text.contains(way), way)
        }
        XCTAssertEqual(try SceneFile(text: NewProp.starter(named: "say \"hi\"")).values["label"] as? String, "say \"hi\"")
    }

    /// Read through `loadDrawing(prop:)`, it draws on the day and the night ground, and at 100 px its marks are shed.
    func testTheStarterDrawsOnBothGroundsAndShedsItsMarksSmall() throws {
        let file = try NewProp.write(named: "lamp", in: scratch.appendingPathComponent("props", isDirectory: true))
        for style in ["tooled", "tooled-night"] {
            let s = try loadDrawing(prop: file, style: style)
            XCTAssertNotNil(try s.image(at: 0, panels: []), style)
            let full = s.layout(at: 0).items.count
            let small = try loadDrawing(prop: file, style: style, size: 100).layout(at: 0).items.count
            XCTAssertEqual(full - small, 7, "\(style): the seven marks are left out at 100 px")
        }
    }
}
