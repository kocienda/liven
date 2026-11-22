import AppKit
@testable import Clay
import XCTest

final class BlocksTests: XCTestCase {
    private let start = Date(timeIntervalSinceReferenceDate: 800_000_000)

    func testTheHeaderNamesTheCallInTheHostsWordsWhenItGivesThem() {
        var call = ToolCall(id: "t", name: "Edit", target: "scene.liven")
        XCTAssertEqual(ClayToolText.header(call), "Edit scene.liven")
        call.presentation = ToolPresentation(title: "Edit scene")
        XCTAssertEqual(ClayToolText.header(call), "Edit scene scene.liven")
        call.presentation = ToolPresentation(title: "Draw frame at 3 s", target: "")
        XCTAssertEqual(ClayToolText.header(call), "Draw frame at 3 s")
        XCTAssertEqual(ClayRowText.tool(call), "Draw frame at 3 s")
    }

    func testTheResultWordIsTheHostsElseFailedElseTheLinesItGaveBack() {
        var call = ToolCall(id: "t", name: "Bash")
        XCTAssertNil(ClayToolText.result(call), "a running call shows its clock, not a result")
        call.state = .done
        XCTAssertEqual(ClayToolText.result(call), "done")
        call.result = "one\n"
        XCTAssertEqual(ClayToolText.result(call), "1 line")
        call.result = "one\ntwo\n\nthree\n  \n"
        XCTAssertEqual(ClayToolText.result(call), "4 lines")
        call.state = .failed
        XCTAssertEqual(ClayToolText.result(call), "failed")
        call.presentation = ToolPresentation(result: "3 problems")
        XCTAssertEqual(ClayToolText.result(call), "3 problems")
        call.state = .running
        XCTAssertNil(ClayToolText.result(call))
    }

    func testTheBandShowsAFailedCallsFirstLineWithWordsOnIt() {
        var call = ToolCall(id: "t", name: "Bash", result: "\n   \n  error: no such scene  \nat line 4", state: .failed)
        XCTAssertEqual(ClayToolText.errorLine(call), "error: no such scene")
        call.state = .done
        XCTAssertNil(ClayToolText.errorLine(call))
        XCTAssertNil(ClayToolText.errorLine(ToolCall(id: "t", name: "Bash", state: .failed)))
        XCTAssertNil(ClayToolText.errorLine(ToolCall(id: "t", name: "Bash", result: " \n", state: .failed)))
    }

    /// A call the host gives the caution tone has no error band, whatever its state: it was refused, not broken.
    func testACautionedCallHasNoBand() throws {
        var call = ToolCall(id: "t", name: "Bash", result: "Permission for this tool use was denied.", state: .failed,
                            presentation: ToolPresentation(result: "not allowed", tone: .caution))
        XCTAssertTrue(ClayToolText.cautioned(call))
        XCTAssertNil(ClayToolText.errorLine(call))
        XCTAssertEqual(ClayToolText.result(call), "not allowed")
        call.presentation?.tone = nil
        XCTAssertEqual(ClayToolText.errorLine(call), "Permission for this tool use was denied.")
        // The tone survives a round trip, and a presentation saved before tones existed reads back with none.
        call.presentation?.tone = .caution
        XCTAssertEqual(try JSONDecoder().decode(ToolCall.self, from: JSONEncoder().encode(call)), call)
        let old = #"{"id":"t","name":"Bash","target":"","input":"","state":"failed","presentation":{"result":"failed"}}"#
        XCTAssertNil(try JSONDecoder().decode(ToolCall.self, from: Data(old.utf8)).presentation?.tone)
    }

    func testCopyTakesTheInputAndTheResultAndABodyFallsBackToThem() {
        var call = ToolCall(id: "t", name: "Bash", input: #"{"command":"liven check"}"#)
        XCTAssertEqual(ClayToolText.copy(call), #"{"command":"liven check"}"#)
        XCTAssertEqual(ClayToolText.body(call), .text(#"{"command":"liven check"}"#))
        call.result = "passed"
        XCTAssertEqual(ClayToolText.copy(call), "{\"command\":\"liven check\"}\n\npassed")
        XCTAssertTrue(ClayToolText.opens(call))
        call.presentation = ToolPresentation(body: ToolBody.none)
        XCTAssertFalse(ClayToolText.opens(call))
        XCTAssertFalse(ClayToolText.opens(ToolCall(id: "t", name: "Read")))
        XCTAssertEqual(ClayToolText.clock(since: start, now: start.addingTimeInterval(4.27)), "4.2s")
    }

    func testABlockFoldsAndOpensAndTheUsersChoiceStands() {
        var fold = ClayFold.tool
        XCTAssertFalse(fold.open)
        XCTAssertTrue(fold.showsBand("error"))
        XCTAssertFalse(fold.showsBand(nil))
        fold.settle(open: true)
        XCTAssertTrue(fold.open, "the transcript may move a fold the user has not touched")
        fold.toggle()
        XCTAssertFalse(fold.open)
        XCTAssertTrue(fold.chosen)
        fold.settle(open: true)
        XCTAssertFalse(fold.open, "once the user has chosen, the transcript does not move it")
        fold.toggle()
        XCTAssertTrue(fold.open)
        XCTAssertFalse(fold.showsBand("error"), "an open block shows its body, not the band")
    }

    func testAPresentationSurvivesARoundTripAndATurnTakesIt() throws {
        var turn = Turn(prompt: "p", sent: start)
        turn.apply(.toolStarted(id: "t", name: "Edit"))
        let shown = ToolPresentation(title: "Edit scene", result: "2 lines", body: .diff(old: "a", new: "b"))
        turn.apply(.toolPresented(id: "t", shown))
        guard case .tool(let call) = turn.blocks.first?.kind else { return XCTFail("no tool call") }
        XCTAssertEqual(call.presentation, shown)
        for body: ToolBody in [.none, .text("t"), .diff(old: "a", new: "b"), .image(path: "/tmp/f.png")] {
            var each = call
            each.presentation?.body = body
            XCTAssertEqual(try JSONDecoder().decode(ToolCall.self, from: JSONEncoder().encode(each)), each)
        }
        // A call saved before presentations existed reads back with none.
        let old = #"{"id":"t","name":"Edit","target":"","input":"","state":"done"}"#
        XCTAssertNil(try JSONDecoder().decode(ToolCall.self, from: Data(old.utf8)).presentation)
    }

    func testADiffMarksTheLinesRemovedAndAddedAndKeepsTheRest() {
        let old = "a\nb\nc\nd\n"
        let new = "a\nB\nc\nd\ne\n"
        XCTAssertEqual(ClayDiff.lines(old: old, new: new), [
            ClayDiffLine(.same, "a"), ClayDiffLine(.removed, "b"), ClayDiffLine(.added, "B"),
            ClayDiffLine(.same, "c"), ClayDiffLine(.same, "d"), ClayDiffLine(.added, "e"),
        ])
        XCTAssertEqual(ClayDiff.lines(old: "", new: "x\ny"), [ClayDiffLine(.added, "x"), ClayDiffLine(.added, "y")])
        XCTAssertEqual(ClayDiff.lines(old: "x", new: ""), [ClayDiffLine(.removed, "x")])
        // A line moved down is one removed and one added, the shared run kept.
        XCTAssertEqual(ClayDiff.lines(old: "p\nq\nr", new: "q\nr\np"), [
            ClayDiffLine(.removed, "p"), ClayDiffLine(.same, "q"), ClayDiffLine(.same, "r"), ClayDiffLine(.added, "p"),
        ])
    }

    func testAHunkKeepsThreeLinesEitherSideAndCountsTheRestAsAGap() {
        let old = (1...20).map { "line \($0)" }.joined(separator: "\n")
        let new = old.replacingOccurrences(of: "line 10\n", with: "line ten\n")
        let hunks = ClayDiff.hunks(old: old, new: new)
        XCTAssertEqual(hunks.first, ClayDiffLine(.gap, "", skipped: 6))
        XCTAssertEqual(hunks.dropFirst().prefix(3).map(\.text), ["line 7", "line 8", "line 9"])
        XCTAssertEqual(Array(hunks[4...5]), [ClayDiffLine(.removed, "line 10"), ClayDiffLine(.added, "line ten")])
        XCTAssertEqual(hunks.last, ClayDiffLine(.gap, "", skipped: 7))
        XCTAssertEqual(hunks.count, 1 + 3 + 2 + 3 + 1)
        XCTAssertTrue(ClayDiff.counts(hunks) == (1, 1))
        XCTAssertEqual(ClayDiff.hunks(old: old, new: old), [], "no change is no lines")
        // Two changes close together share one run of context.
        let near = new.replacingOccurrences(of: "line 13\n", with: "line thirteen\n")
        XCTAssertFalse(ClayDiff.hunks(old: old, new: near).dropFirst().dropLast().contains { $0.kind == .gap })
    }

    func testThinkingsPreviewIsItsFirstLineWithWords() {
        XCTAssertEqual(ClayThinkingText.preview("\n\n## **Looking**  at   the `title`\nthen more"), "Looking at the title")
        XCTAssertEqual(ClayThinkingText.preview("- a list item"), "a list item")
        XCTAssertEqual(ClayThinkingText.preview("  \n "), "")
        XCTAssertFalse(ClayThinkingText.opens(""))
        XCTAssertTrue(ClayThinkingText.opens("hm"))
    }

    func testThinkingIsOpenWhileItsTurnRunsAndFoldedOnceItEnds() {
        let view = ClayThinkingBlockView(tokens: .standard)
        view.show("Looking at the title.\nIt is 48 pt.", streaming: true, turnRunning: true)
        XCTAssertTrue(view.isOpen)
        XCTAssertEqual(view.dot.state, .running)
        XCTAssertNil(view.previewText, "an open note shows its body, not its preview")
        view.show("Looking at the title.\nIt is 48 pt.", streaming: false, turnRunning: true)
        XCTAssertTrue(view.isOpen, "words arriving after it keep it open while the turn runs")
        XCTAssertEqual(view.dot.state, .none)
        view.show("Looking at the title.\nIt is 48 pt.", streaming: false, turnRunning: false)
        XCTAssertFalse(view.isOpen)
        XCTAssertEqual(view.previewText, "Looking at the title.")
        XCTAssertEqual(view.bodyText, "Looking at the title.\nIt is 48 pt.")
        view.toggle()
        XCTAssertTrue(view.isOpen)

        // The user's fold stands against the turn's.
        let folded = ClayThinkingBlockView(tokens: .standard)
        folded.show("hm", streaming: true, turnRunning: true)
        folded.toggle()
        folded.show("hm, yes", streaming: true, turnRunning: true)
        XCTAssertFalse(folded.isOpen)

        // A model that thought without saying what is a header alone.
        let bare = ClayThinkingBlockView(tokens: .standard)
        bare.show("", streaming: true, turnRunning: true)
        XCTAssertFalse(bare.isOpen)
        XCTAssertFalse(bare.hasChevron)
        XCTAssertNil(bare.previewText)
        bare.toggle()
        XCTAssertFalse(bare.isOpen)
    }

    func testEachBodyKindOpensToItsView() throws {
        func opened(_ body: ToolBody) throws -> NSView {
            let view = ClayToolBlockView(tokens: .standard)
            view.show(ToolCall(id: "t", name: "Edit", state: .done, presentation: ToolPresentation(body: body)))
            view.toggle()
            return try XCTUnwrap(view.clip.body)
        }
        let text = try XCTUnwrap(try opened(.text("liven check\npassed")) as? ClayTextBodyView)
        XCTAssertEqual(text.text, "liven check\npassed")
        let diff = try XCTUnwrap(try opened(.diff(old: "size = 40\n", new: "size = 60\n")) as? ClayDiffBodyView)
        XCTAssertEqual(diff.lines, [ClayDiffLine(.removed, "size = 40"), ClayDiffLine(.added, "size = 60")])

        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appendingPathComponent("frame.png")
        let bitmap = try XCTUnwrap(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 8, pixelsHigh: 4, bitsPerSample: 8,
                                                    samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                                    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        try XCTUnwrap(bitmap.representation(using: .png, properties: [:])).write(to: file)
        let image = try XCTUnwrap(try opened(.image(path: file.path)) as? ClayImageBodyView)
        XCTAssertEqual(image.image?.size, NSSize(width: 8, height: 4))
        let gone = try XCTUnwrap(try opened(.image(path: folder.appendingPathComponent("gone.png").path)) as? ClayImageBodyView)
        XCTAssertNil(gone.image)
    }

    func testATextBodyIsAsTallAsItsTextUpToTheCap() {
        var tokens = ClayTokens.standard
        tokens.bodyCap = 120
        let short = ClayTextBodyView("one line", tokens: tokens)
        let long = ClayTextBodyView((1...200).map { "line \($0)" }.joined(separator: "\n"), tokens: tokens)
        for view in [short, long] {
            view.frame = NSRect(x: 0, y: 0, width: 400, height: 20)
            view.layout()
        }
        XCTAssertGreaterThan(short.shownHeight, 0)
        XCTAssertLessThan(short.shownHeight, 120)
        XCTAssertEqual(long.shownHeight, 120)
    }

    func testTheBlockShowsItsClockThenItsResultAndFoldsItsBody() {
        let view = ClayToolBlockView(tokens: .standard)
        var call = ToolCall(id: "t", name: "Bash", target: "liven check", input: "liven check s.liven")
        view.show(call, now: start)
        XCTAssertEqual(view.headerText, "Bash liven check")
        XCTAssertEqual(view.dot.state, .running)
        XCTAssertEqual(view.clockText, "0ms")
        XCTAssertNil(view.resultText)
        view.show(call, now: start.addingTimeInterval(12.5))
        XCTAssertEqual(view.clockText, "12s", "the clock runs from when the call was first shown")
        XCTAssertFalse(view.isOpen)
        XCTAssertTrue(view.hasChevron)

        call.state = .failed
        call.result = "error: no such scene\nmore"
        view.show(call)
        XCTAssertEqual(view.dot.state, .failed)
        XCTAssertNil(view.clockText)
        XCTAssertEqual(view.resultText, "failed")
        XCTAssertEqual(view.bandText, "error: no such scene")

        view.toggle()
        XCTAssertTrue(view.isOpen)
        XCTAssertNil(view.bandText)
        view.toggle()
        XCTAssertFalse(view.isOpen)
        XCTAssertEqual(view.bandText, "error: no such scene")

        let read = ClayToolBlockView(tokens: .standard)
        read.show(ToolCall(id: "r", name: "Read", target: "s.liven", state: .done,
                           presentation: ToolPresentation(body: ToolBody.none)))
        XCTAssertFalse(read.hasChevron)
        read.toggle()
        XCTAssertFalse(read.isOpen, "a call with no body has nothing to open")
        XCTAssertEqual(read.resultText, "done")
    }
}
