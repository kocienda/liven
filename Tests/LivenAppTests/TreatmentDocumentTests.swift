import Foundation
@testable import LivenAppCore
import LivenKit
import Underling
import XCTest

/// A Tug transcript exported as markdown as the reference a treatment is made from: read as text, its figure written
/// as its `[[diagram]]` table, a reference on the prompt while a markdown file with no figure stays a script, and the
/// prompt's document branch, which hands the table and each part's line over and never a part's `where`.
final class TreatmentDocumentTests: XCTestCase {
    private var folder: URL!
    private var scene: URL!
    private var transcript: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("treatment-document-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        scene = folder.appendingPathComponent("arcs.liven")
        try "size = [1920, 1080]\nend = 2\n".write(to: scene, atomically: true, encoding: .utf8)
        let fixture = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/tug/tug-transcript.md")
        transcript = folder.appendingPathComponent("lovely-halo.md")
        try FileManager.default.copyItem(at: fixture, to: transcript)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    func testAMarkdownDocumentIsReadAsTextInTheScenesFrame() async throws {
        XCTAssertTrue(ReferenceReading.isDocument(transcript))
        XCTAssertEqual(Treatment.frame(of: scene), [1920, 1080])
        let reading = try await ReferenceReading.read(transcript, frame: Treatment.frame(of: scene))
        XCTAssertEqual(reading.kind, .document)
        XCTAssertTrue(reading.shots.isEmpty)

        var headings: [String] = []
        var figures: [TugDiagrams.Figure] = []
        var paragraphs: [String] = []
        for block in reading.document {
            switch block {
            case let .heading(_, text): headings.append(text)
            case let .paragraph(text): paragraphs.append(text)
            case let .figure(.figure(f)): figures.append(f)
            case .figure: XCTFail("the fixture's one figure is drawn")
            }
        }
        XCTAssertEqual(headings, ["tug/lovely-halo", "Claude", "How Tug plans and builds complex work"])
        XCTAssertEqual(figures.count, 1)
        XCTAssertTrue(try XCTUnwrap(figures.first).toml.contains("at = [960, 540]\nsize = [1800, 960]\n"))
        XCTAssertTrue(paragraphs.contains { $0.hasPrefix("Read it top to bottom.") })
        XCTAssertTrue(paragraphs.contains { $0.hasPrefix("- **A direct arc** is for small work") }, "a list item is a paragraph of its own")
        XCTAssertTrue(paragraphs.last?.hasPrefix("**People land the work.**") ?? false)

        let heard = try await ReferenceReading.words(of: transcript)
        XCTAssertTrue(heard.words.isEmpty)
        XCTAssertEqual(heard.line, "lovely-halo.md is a document, read as text, so it has no spoken words")
    }

    func testAMarkdownFileIsAReferenceOnlyWhereItHoldsAFigure() async throws {
        let maybe = await Attaching.attachment(for: transcript)
        let attached = try XCTUnwrap(maybe)
        XCTAssertEqual(attached.kind, .file)
        XCTAssertEqual(Attaching.role(of: attached), "Reference")
        XCTAssertEqual(Attaching.offer(for: [transcript]), "Import lovely-halo.md")
        let kind = await Importing.kind(of: transcript)
        XCTAssertEqual(kind, .document, "a document is imported, with words typed or none")
        XCTAssertEqual(Treatment.referring("make it short", [attached]), .none, "a document is never a picture to go with words")

        let script = folder.appendingPathComponent("script.md")
        try "# The pitch\n\nSay it plainly.\n\n```json\n{\"tugdiagram\": 1}\n```\n".write(to: script, atomically: true, encoding: .utf8)
        let text = await Attaching.attachment(for: script)
        let narration = try XCTUnwrap(text)
        XCTAssertEqual(narration.kind, .text)
        XCTAssertEqual(Attaching.role(of: narration), "Narration")
        XCTAssertEqual(Attaching.offer(for: [script]), "Narration from script.md")
        let scriptKind = await Importing.kind(of: script)
        XCTAssertEqual(scriptKind, .script)
        XCTAssertEqual(Attaching.role(of: Treatment.attachment(for: transcript)), "Reference")
    }

    func testTheDocumentPromptHandsOverTheTableAndEachPartsLineButNoWhere() async throws {
        let reads = try await Importing.prepare(files: [(transcript, .document)], scene: scene, hear: { _, _ in XCTFail("a document is never heard"); throw CancellationError() })
        XCTAssertTrue(reads.flatMap(\.references).isEmpty)
        let prompt = Importing.prompt(files: reads, development: Development(), scene: scene, tool: Proposal.tool)
        let reading = try await ReferenceReading.read(transcript, frame: Treatment.frame(of: scene))
        let read = Treatment.documentReading(reference: "lovely-halo.md", blocks: reading.document)
        XCTAssertTrue(prompt.contains(read))
        XCTAssertTrue(read.contains("The reference is `lovely-halo.md`, a document"))
        XCTAssertTrue(read.contains("propose the shots yourself: follow the document's argument in order"))
        XCTAssertTrue(read.contains("Read it top to bottom."))
        XCTAssertTrue(read.contains("[Figure 1, \u{201C}Tug settles the work in writing, then hands each stage to a fresh reader\u{201D}, a states figure, given below as `tug-settles-the-work-in-writing-then`]"))
        XCTAssertTrue(read.contains("paste it unchanged into the shot that shows it"))
        XCTAssertTrue(read.contains("```toml\n[[diagram]]\nid = \"tug-settles-the-work-in-writing-then\"\nform = \"states\"\nat = [960, 540]\nsize = [1800, 960]\n"))
        XCTAssertTrue(read.contains("[[diagram.transitions]]\nfrom = \"audit\"\nto = \"joined\"\nlabel = \"/arc-join\"\ntone = \"good\"\n"))
        XCTAssertTrue(read.contains("- `on = \"tug-settles-the-work-in-writing-then/state-1/box\"`, sketch: \u{201C}The shape you and the model converge on in conversation, kept as numbered versions.\u{201D}"))
        XCTAssertEqual(Treatment.drawnFigures(reading.document), 1)
        let told = Treatment.documentRules(scene: scene, drawn: 1)
        XCTAssertTrue(told.contains("stand a thing `on` that part, timed to a marker that quotes the line"))
        XCTAssertTrue(told.contains("with `rate = 150`, the default rate"))
        XCTAssertTrue(told.contains(ClaudeCode.annotatingScript))
        XCTAssertTrue(told.contains("write the treatment and stop"))
        for gone in ["where =", "tugrust/", "tugplug/", "SKILL.md", "\"key\"", "what ="] {
            XCTAssertFalse(prompt.contains(gone), gone)
        }
    }

    func testAFigureNotDrawnIsNamedInThePrompt() {
        let blocks = TugDiagrams.document("# Why\n\nIt flows.\n\n```tugdiagram\n{\"form\": \"flow\", \"title\": \"A request\"}\n```\n", at: [540, 960], size: [960, 1800])
        let reading = ReferenceReading.Reading(kind: .document, duration: 0, width: 0, height: 0, cuts: [], shots: [], document: blocks)
        let read = Treatment.documentReading(reference: "why.md", blocks: reading.document)
        XCTAssertTrue(read.contains("with 1 figure."))
        XCTAssertTrue(read.contains("[Figure 1, \u{201C}A request\u{201D}, a flow figure]"))
        XCTAssertTrue(read.contains("a flow figure, which Liven does not draw yet"))
        XCTAssertFalse(read.contains("[[diagram]]"))
        XCTAssertEqual(Treatment.drawnFigures(blocks), 0)
        XCTAssertFalse(Treatment.documentRules(scene: scene, drawn: 0).contains("stand a thing `on` that part"))
    }

    func testBothConnectionsAreToldWhatADocumentsTreatmentBecomes() {
        let told = ClaudeCode.treating(treatment: "write it", script: "write the script")
        XCTAssertTrue(told.contains("an image, a video or a markdown document"))
        XCTAssertTrue(told.contains("its script is its prose rewritten to be spoken"))
        XCTAssertTrue(told.contains("pasted unchanged into the shot that shows it"))
    }
}
