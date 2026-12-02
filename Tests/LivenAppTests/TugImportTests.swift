@testable import LivenAppCore
@testable import LivenKit
import XCTest

/// Insert ▸ Diagram from Tug…: a Tug transcript's drawable figures listed by title and those not drawn named, and
/// the edit that writes one as a `[[diagram]]` at the center of the space a new thing goes into, sized to it less the
/// margin, its `id` a name the scene does not have, into the scene's own list or a shot's, as one undo step.
final class TugImportTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    private var folder: URL!
    private var transcript: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("tug-import-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        transcript = folder.appendingPathComponent("lovely-halo.md")
        try FileManager.default.copyItem(at: package.appendingPathComponent("Tests/LivenAppTests/Fixtures/tug/tug-transcript.md"), to: transcript)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    /// `edit` made on the file at `scene`, which is saved, and the scene read again by the engine.
    private func made(_ edit: Edit, on scene: URL) throws -> (file: SceneFile, scene: Scene) {
        var changed = try SceneFile(contentsOf: scene)
        try edit.make(&changed)
        try changed.text.write(to: scene, atomically: true, encoding: .utf8)
        return (changed, try XCTUnwrap(try loadDrawing(scene: scene) as? Scene))
    }

    func testTheFiguresAreListedByTitleAndThoseNotDrawnNamed() throws {
        let file = try SceneFile(text: "size = [1080, 1920]\n")
        let box = TugImport.box(of: nil, width: 1080, height: 1920)
        XCTAssertEqual(box.at, [540, 960])
        XCTAssertEqual(box.size, [960, 1800])
        let reading = try TugImport.read(transcript, box: box, in: file)
        XCTAssertEqual(reading.figures.map(TugImport.label), ["Tug settles the work in writing, then hands each stage to a fresh reader"])

        let several = folder.appendingPathComponent("several.md")
        try """
        ```tugdiagram
        {"form": "layers", "title": "Three layers", "layers": [{"name": "Top", "cells": [{"name": "A"}]}]}
        ```

        ```tugdiagram
        {"form": "states", "states": [{"id": "a", "name": "a"}]}
        ```

        ```tugdiagram
        {"form": "flow", "title": "A request"}
        ```
        """.write(to: several, atomically: true, encoding: .utf8)
        let listed = try TugImport.read(several, box: box, in: file)
        XCTAssertEqual(listed.figures.count, 2)
        XCTAssertEqual(TugImport.label(of: listed.figures[0]), "Three layers")
        XCTAssertEqual(TugImport.label(of: listed.figures[1]), "A states figure, `\(listed.figures[1].id)`")
        XCTAssertEqual(listed.undrawn.map(\.form), ["flow"])

        let none = folder.appendingPathComponent("none.md")
        try "```tugdiagram\n{\"form\": \"tree\", \"title\": \"The parts\"}\n```\n".write(to: none, atomically: true, encoding: .utf8)
        XCTAssertEqual(TugImport.nothing(in: try TugImport.read(none, box: box, in: file), from: none),
                       "none.md holds no figure Liven draws, so nothing was inserted: a tree figure (\"The parts\") is not drawn: Liven draws layers and states.")
        let script = folder.appendingPathComponent("script.md")
        try "# A script\n\nSpoken words.\n".write(to: script, atomically: true, encoding: .utf8)
        XCTAssertEqual(TugImport.nothing(in: try TugImport.read(script, box: box, in: file), from: script),
                       "script.md holds no Tug diagram, so nothing was inserted.")
    }

    func testTheFigureGoesInAtTheFramesCenterWithAnIdTheSceneDoesNotHave() throws {
        let scene = folder.appendingPathComponent("arcs.liven")
        try """
        size = [1080, 1920]
        end = 2

        [style]
        name = "neomod"

        [[shape]]
        kind = "rect"
        id = "tug-settles-the-work-in-writing-then"
        at = [100, 100]
        size = [10, 10]

        """.write(to: scene, atomically: true, encoding: .utf8)
        let file = try SceneFile(contentsOf: scene)
        let reading = try TugImport.read(transcript, box: TugImport.box(of: nil, width: 1080, height: 1920), in: file)
        let figure = try XCTUnwrap(reading.figures.first)
        XCTAssertEqual(figure.id, "tug-settles-the-work-in-writing-then-2")

        let (edit, address, said) = TugImport.use(of: figure, in: file)
        XCTAssertEqual(edit.name, "Diagram from Tug")
        XCTAssertEqual(address.description, "diagram[0]")
        XCTAssertEqual(said, "Inserted the states figure `tug-settles-the-work-in-writing-then-2`.")
        let (changed, drawn) = try made(edit, on: scene)
        XCTAssertEqual(changed.value(at: "diagram[0].at") as? [Int], [540, 960])
        XCTAssertEqual(changed.value(at: "diagram[0].size") as? [Int], [960, 1800])
        XCTAssertEqual(drawn.diagrams.map(\.id), ["tug-settles-the-work-in-writing-then-2"])
        XCTAssertEqual(drawn.diagramNotes, [])
        XCTAssertEqual(changed.value(at: "shape[0].id") as? String, "tug-settles-the-work-in-writing-then", "what was there is untouched")

        // A second insert of the same figure is named against the first.
        let again = try XCTUnwrap(try TugImport.read(transcript, box: TugImport.box(of: nil, width: 1080, height: 1920), in: changed).figures.first)
        XCTAssertEqual(again.id, "tug-settles-the-work-in-writing-then-3")
        XCTAssertEqual(TugImport.use(of: again, in: changed).1.description, "diagram[1]")
    }

    func testInAShotTheFigureIsTheShotsAndStandsInItsHalf() throws {
        let scene = folder.appendingPathComponent("breakdown.liven")
        try FileManager.default.copyItem(at: package.appendingPathComponent("Examples/breakdown.liven"), to: scene)
        try FileManager.default.copyItem(at: package.appendingPathComponent("Examples/breakdown.words.json"), to: FolderExport.wordsFile(for: scene))
        let before = try XCTUnwrap(try loadDrawing(scene: scene) as? Scene)
        let numbers = ShapeList(shot: "numbers")
        let shot = numbers.shot(in: before.breakdown)
        XCTAssertNotNil(shot)
        // The example's split is the left half of its tall frame.
        let box = TugImport.box(of: shot, width: 1080, height: 1920)
        XCTAssertEqual(box.at, [270, 960])
        XCTAssertEqual(box.size, [420, 1800])

        let file = try SceneFile(contentsOf: scene)
        let figure = try XCTUnwrap(try TugImport.read(transcript, box: box, in: file).figures.first)
        let (edit, address, _) = TugImport.use(of: figure, in: file, list: numbers)
        XCTAssertEqual(address.description, "shot.numbers.diagram[0]")
        let (changed, drawn) = try made(edit, on: scene)
        XCTAssertEqual(changed.value(at: "shot.numbers.diagram[0].id") as? String, figure.id)
        XCTAssertEqual(changed.value(at: "shot.numbers.diagram[0].at") as? [Int], [270, 960])
        XCTAssertNil(changed.value(at: "diagram"))
        XCTAssertEqual(drawn.diagrams.count, 1)
        XCTAssertTrue(drawn.diagrams[0].id.hasSuffix(figure.id), drawn.diagrams[0].id)
    }
}
