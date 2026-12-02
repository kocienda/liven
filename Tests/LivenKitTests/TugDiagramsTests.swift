import XCTest
@testable import LivenKit

/// A Tug transcript's figures, read from its markdown alone and written as `[[diagram]]` tables by rote: the
/// fixture's `states` figure loads with no diagram notes, a `layers` figure keeps both kinds of crossing, a form
/// Liven does not draw is named and writes nothing, and only a closed `tugdiagram` fence counts as a figure.
final class TugDiagramsTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    var url: URL { package.appendingPathComponent("Examples/hello.toml") }

    var transcript: String {
        get throws { try String(contentsOf: package.appendingPathComponent("Tests/LivenKitTests/Fixtures/tug/tug-transcript.md"), encoding: .utf8) }
    }

    func scene(_ tables: String) throws -> Scene {
        let text = "size = [1080, 1920]\nfps = 30\nend = 2\n\n[style]\nname = \"neomod\"\n\n" + tables
        return try XCTUnwrap(try loadDrawing(text: text, at: url) as? Scene)
    }

    func testTheTranscriptsFigureLoadsAsADiagramWithNoNotes() throws {
        let reading = TugDiagrams.read(try transcript, at: [540, 960], size: [960, 1760])
        XCTAssertTrue(reading.undrawn.isEmpty)
        XCTAssertTrue(reading.unreadable.isEmpty)
        let figure = try XCTUnwrap(reading.figures.first)
        XCTAssertEqual(reading.figures.count, 1)
        XCTAssertEqual(figure.form, "states")
        XCTAssertEqual(figure.id, "tug-settles-the-work-in-writing-then")
        for dropped in ["tugdiagram", "motion", "key =", "what =", "where ="] {
            XCTAssertFalse(figure.toml.contains(dropped), dropped)
        }

        let s = try scene(figure.toml)
        XCTAssertEqual(s.diagramNotes, [])
        XCTAssertEqual(s.diagrams.first?.id, figure.id)
        XCTAssertNoThrow(try s.image(at: 0, panels: []))
        for n in 1...11 { XCTAssertTrue(s.groups.contains { $0.name == "\(figure.id)/state-\(n)" }, "state \(n)") }

        XCTAssertEqual(figure.explained.count, 8)
        XCTAssertEqual(figure.explained.first, TugDiagrams.Explained(
            on: "\(figure.id)/state-1/box", name: "sketch",
            what: "The shape you and the model converge on in conversation, kept as numbered versions."))
        XCTAssertEqual(figure.explained.last?.on, "\(figure.id)/state-9/box")
        XCTAssertEqual(figure.explained.last?.name, "stopped")
        // Each part a `what` names is one a thing can stand on.
        let marker = figure.explained.map { "\n[[shape]]\nkind = \"disc\"\non = \"\($0.on)\"\nsize = [10, 10]\n" }.joined()
        XCTAssertNoThrow(try scene(figure.toml + marker))
    }

    func testALayersFigureKeepsBothCrossingsAndAnUnknownFieldIsNoted() throws {
        let markdown = """
        Some prose.

        ```tugdiagram
        {"tugdiagram": 1, "form": "layers", "motion": "none", "legend": [{"tone": "good", "text": "saved"}],
         "title": "A keystroke passes through three layers",
         "layers": [
          {"name": "Editor", "sub": "the browser", "below": {"via": "HTTP", "down": "a \\"patch\\"", "up": "the revision"},
           "cells": [{"key": 1, "name": "Keymap", "sub": "binds the chord", "what": "Turns the chord into a save.", "where": "web/keymap.ts"},
                     {"name": "Buffer"}]},
          {"name": "Server", "below": "one transaction", "cells": [{"name": "Save", "mono": true}]},
          {"name": "Storage", "tone": "outside", "cells": [{"name": "documents", "mono": true}]}
         ]}
        ```
        """
        let reading = TugDiagrams.read(markdown, at: [540, 960], size: [960, 1500], taken: ["a-keystroke-passes-through-three-layers"])
        let figure = try XCTUnwrap(reading.figures.first)
        XCTAssertEqual(figure.id, "a-keystroke-passes-through-three-layers-2")
        XCTAssertTrue(figure.toml.contains("below = { via = \"HTTP\", down = \"a \\\"patch\\\"\", up = \"the revision\" }"), figure.toml)
        XCTAssertTrue(figure.toml.contains("below = \"one transaction\""), figure.toml)
        XCTAssertEqual(figure.explained, [TugDiagrams.Explained(on: "\(figure.id)/layer-1/cell-1", name: "Keymap", what: "Turns the chord into a save.")])

        let s = try scene(figure.toml + "\n[[shape]]\nkind = \"disc\"\non = \"\(figure.id)/layer-1/cell-1\"\nsize = [10, 10]\n")
        XCTAssertEqual(s.diagramNotes.count, 1, "\(s.diagramNotes)")
        XCTAssertTrue(s.diagramNotes[0].contains("legend"), s.diagramNotes[0])
        XCTAssertEqual(s.groups.filter { $0.name.hasPrefix("\(figure.id)/layer-") }.count, 3)
    }

    func testAPartsLineNamesTheStateLivenNumbersIt() throws {
        let markdown = """
        ```tugdiagram
        {"form": "states", "title": "Blank", "states": [
          {"id": " ", "name": "gone", "what": "Left out by Liven."},
          {"id": "a", "name": "a", "what": "The first state drawn."}
        ], "transitions": []}
        ```
        """
        let figure = try XCTUnwrap(TugDiagrams.read(markdown, at: [540, 960], size: [960, 1800]).figures.first)
        XCTAssertEqual(figure.explained, [TugDiagrams.Explained(on: "blank/state-1/box", name: "a", what: "The first state drawn.")])
    }

    func testAFormNotDrawnIsNamedAndWritesNothing() {
        let markdown = """
        ```tugdiagram
        {"tugdiagram": 1, "form": "flow", "title": "A request is checked", "columns": []}
        ```

        ~~~tugdiagram
        not json
        ~~~

        ```tugdiagram
        {"tugdiagram": 1, "form": "pie", "title": "A slice"}
        ```
        """
        let reading = TugDiagrams.read(markdown, at: [540, 960], size: [960, 1500])
        XCTAssertTrue(reading.figures.isEmpty)
        XCTAssertEqual(reading.undrawn, [TugDiagrams.Undrawn(form: "flow", title: "A request is checked")])
        XCTAssertEqual(reading.unreadable.map(\.line), [5, 9])
        XCTAssertEqual(reading.lines.first, "a flow figure (\"A request is checked\") is not drawn: Liven draws layers and states")
    }

    func testWhatImportPrintsIsTOMLAScenePastesAsItStands() throws {
        let box = TugDiagrams.box(in: TugDiagrams.frame)
        XCTAssertEqual(box.at, [540, 960])
        XCTAssertEqual(box.size, [1080 - 2 * TugDiagrams.margin, 1920 - 2 * TugDiagrams.margin])
        let markdown = try transcript + "\n```tugdiagram\n{\"tugdiagram\": 1, \"form\": \"tree\", \"title\": \"The parts\"}\n```\n"
        let text = TugDiagrams.importText(TugDiagrams.read(markdown, at: box.at, size: box.size))
        XCTAssertTrue(text.hasPrefix("[[diagram]]\nid = \"tug-settles-the-work-in-writing-then\"\nform = \"states\"\nat = [540, 960]\nsize = [960, 1800]\n"), text)
        XCTAssertTrue(text.hasSuffix("\n# a tree figure (\"The parts\") is not drawn: Liven draws layers and states\n"), text)
        let s = try scene(text)
        XCTAssertEqual(s.diagrams.map(\.form), ["states"])
    }

    func testOnlyAClosedTugdiagramFenceIsAFigure() throws {
        XCTAssertTrue(TugDiagrams.holdsFigure(try transcript))
        XCTAssertFalse(TugDiagrams.holdsFigure("# A script\n\nSpoken words.\n"))
        XCTAssertFalse(TugDiagrams.holdsFigure("```json\n{\"form\": \"states\"}\n```\n"))
        XCTAssertFalse(TugDiagrams.holdsFigure("```tugdiagram\n{\"form\": \"states\"}\n"))
        XCTAssertTrue(TugDiagrams.holdsFigure("````tugdiagram\n```\n{}\n````\n"))
        // A fence of another language holding the word is code, and its lines are not read as fences.
        XCTAssertFalse(TugDiagrams.holdsFigure("````markdown\n```tugdiagram\n{}\n```\n````\n"))
    }
}
