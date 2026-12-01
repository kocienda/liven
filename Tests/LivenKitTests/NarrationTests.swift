import XCTest
@testable import LivenKit

/// A beat that quotes the narration lands on its word's time, read from `<scene>.words.json` beside the scene, and is
/// refused, with what was found, wherever the quote does not say one place.
final class NarrationTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var folder: URL!

    /// Each word half a second after the one before, spoken for 0.4 s.
    static let spoken = "Tug draws charts. A chart comes back as a picture. The picture is yours, and the chart is yours."

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("liven-narration-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    static func wordsJSON(_ text: String = spoken, estimated: Bool = false) -> String {
        let words = text.split(separator: " ").enumerated().map { i, w in
            "{\"text\": \"\(w)\", \"start\": \(Double(i) * 0.5), \"end\": \(Double(i) * 0.5 + 0.4), \"heard\": true}"
        }
        return "{\"source\": \"take.wav\", \"duration\": 10, \"locale\": \"en-US\"\(estimated ? ", \"estimated\": true" : ""), \"words\": [\(words.joined(separator: ", "))]}"
    }

    /// A scene written into the folder as `scene.liven` with a `[beats]` table and a rect that appears at `picture`,
    /// and its words beside it unless `words` is nil.
    @discardableResult
    func write(beats: String, extra: String = "", words: String? = NarrationTests.wordsJSON()) throws -> URL {
        let url = folder.appendingPathComponent("scene.liven")
        let text = """
        size = [400, 400]
        end = 10
        \(extra)

        [beats]
        \(beats)

        [[shape]]
        kind = "rect"
        id = "panel"
        size = [100, 100]
        at = [200, 200]
        appear = { at = "picture-0.1" }
        """
        try text.write(to: url, atomically: true, encoding: .utf8)
        if let words { try words.write(to: FolderExport.wordsFile(for: url), atomically: true, encoding: .utf8) }
        return url
    }

    func scene(beats: String, extra: String = "", words: String? = NarrationTests.wordsJSON()) throws -> Scene {
        let drawing = try loadDrawing(scene: try write(beats: beats, extra: extra, words: words))
        return try XCTUnwrap(drawing as? Scene)
    }

    func refusal(beats: String, words: String? = NarrationTests.wordsJSON(), file: StaticString = #filePath, line: UInt = #line) -> String {
        do {
            _ = try scene(beats: beats, words: words)
            XCTFail("the scene was read", file: file, line: line)
            return ""
        } catch {
            return "\(error)"
        }
    }

    // MARK: Landing

    func testABeatLandsOnTheStartOfTheWordItNames() throws {
        let s = try scene(beats: "picture = { cue = \"comes back as a picture\", on = \"picture\" }")
        XCTAssertEqual(s.beats["picture"]!, 4.5, accuracy: 1e-9)
    }

    func testWithNoOnABeatLandsOnTheQuotesFirstWord() throws {
        let s = try scene(beats: "picture = { cue = \"Comes back, as a picture!\" }")
        XCTAssertEqual(s.beats["picture"]!, 2.5, accuracy: 1e-9)
    }

    func testEdgeEndLandsOnTheWordsEnd() throws {
        let s = try scene(beats: "picture = { cue = \"draws charts\", on = \"charts\", edge = \"end\" }")
        XCTAssertEqual(s.beats["picture"]!, 1.4, accuracy: 1e-9)
    }

    func testNthPicksAmongSeveralPlaces() throws {
        let s = try scene(beats: "picture = { cue = \"is yours\", nth = 2 }")
        XCTAssertEqual(s.beats["picture"]!, 8.5, accuracy: 1e-9)
    }

    func testAnOffsetWhereTheBeatIsUsedAndTheScheduleFollowTheWord() throws {
        let s = try scene(beats: "picture = { cue = \"a picture\", on = \"picture\" }\nfixed = 7")
        let schedule = s.schedule
        XCTAssertEqual(schedule.beats.first { $0.name == "picture" }?.time ?? -1, 4.5, accuracy: 1e-9)
        XCTAssertEqual(schedule.items[0].acts.first?.start ?? -1, 4.4, accuracy: 1e-9)
        XCTAssertEqual(s.beats["fixed"], 7)
        XCTAssertTrue(s.summary.contains("markers: picture 4.50 (cued), fixed 7.00"), "\(s.summary)")
    }

    func testABingoSceneTakesACuedBeatAsANumberedOne() throws {
        let s = try scene(beats: "picture = { cue = \"a picture\", on = \"picture\" }", extra: "bingo = \"let k = 2\"")
        XCTAssertEqual(s.beats["picture"]!, 4.5, accuracy: 1e-9)
        XCTAssertEqual(s.schedule.items[0].acts.first?.start ?? -1, 4.4, accuracy: 1e-9)
    }

    func testAWordsFileHandedInStandsInForTheOneBeside() throws {
        let url = try write(beats: "picture = { cue = \"picture\", nth = 1 }")
        let other = folder.appendingPathComponent("other.words.json")
        try NarrationTests.wordsJSON("Here is the picture.").write(to: other, atomically: true, encoding: .utf8)
        let s = try XCTUnwrap(try loadDrawing(scene: url, words: other) as? Scene)
        XCTAssertEqual(s.beats["picture"]!, 1.5, accuracy: 1e-9)
        XCTAssertTrue(s.sources.contains(other))
    }

    func testAnEstimatedNarrationIsNotedAndFailsNothing() throws {
        let s = try scene(beats: "picture = { cue = \"a picture\" }", words: NarrationTests.wordsJSON(estimated: true))
        XCTAssertTrue(s.summary.contains { $0.hasPrefix("note: the narration's times are estimated") }, "\(s.summary)")
        let heard = try scene(beats: "picture = { cue = \"a picture\" }")
        XCTAssertFalse(heard.summary.contains { $0.hasPrefix("note: the narration's times are estimated") })
    }

    /// Words marked `estimated`, rewritten after the take, are read as runs, and `liven check` notes each run with its
    /// time and first words.
    func testRewrittenWordsAreReadAsRunsAndNoted() throws {
        var json = NarrationTests.wordsJSON()
        for word in ["\"draws\"", "\"charts.\"", "\"yours,\""] {
            json = json.replacingOccurrences(of: "\"text\": \(word),", with: "\"text\": \(word), \"estimated\": true,")
        }
        let url = try write(beats: "picture = { cue = \"a picture\" }", words: json)
        let words = try NarrationWords.read(FolderExport.wordsFile(for: url))
        XCTAssertEqual(words.wanting, [1..<3, 13..<14])
        XCTAssertTrue(words.words[1].estimated)
        XCTAssertFalse(words.words[0].estimated)
        let s = try XCTUnwrap(try loadDrawing(scene: url) as? Scene)
        let note = try XCTUnwrap(s.summary.firstIndex { $0.hasPrefix("note: words rewritten after the take") }, "\(s.summary)")
        XCTAssertEqual(s.summary[note + 1], "  words at 0.50 s (\"draws charts.\") were rewritten after the take: record it again there")
        XCTAssertEqual(s.summary[note + 2], "  words at 6.50 s (\"yours,\") were rewritten after the take: record it again there")
        let plain = try scene(beats: "picture = { cue = \"a picture\" }")
        XCTAssertFalse(plain.summary.contains { $0.hasPrefix("note: words rewritten") })
    }

    // MARK: Refusals

    func testAQuoteTheNarrationDoesNotSayIsRefusedWithTheNearestLines() {
        let message = refusal(beats: "picture = { cue = \"comes back as a photograph\" }")
        XCTAssertEqual(message, "`beats.picture.cue` quotes \"comes back as a photograph\", which the narration does not say; the nearest lines: 1.50 s \"A chart comes back as a picture.\"")
    }

    func testAQuoteSpokenTwiceIsRefusedListingEachPlace() {
        let message = refusal(beats: "picture = { cue = \"is yours\" }")
        XCTAssertEqual(message, "`beats.picture.cue` quotes \"is yours\", which the narration says twice: 6.00 s \"The picture is yours, and the chart is yours.\"; 8.50 s \"The picture is yours, and the chart is yours.\"; say which with `nth`, or quote more words")
    }

    func testANthPastThePlacesIsRefused() {
        let message = refusal(beats: "picture = { cue = \"is yours\", nth = 3 }")
        XCTAssertEqual(message, "`beats.picture.nth` is 3, but the narration says \"is yours\" twice: 6.00 s \"The picture is yours, and the chart is yours.\"; 8.50 s \"The picture is yours, and the chart is yours.\"")
    }

    func testAnOnThatIsNotAWordOfTheQuoteIsRefused() {
        let message = refusal(beats: "picture = { cue = \"a picture\", on = \"chart\" }")
        XCTAssertEqual(message, "`beats.picture.on` is \"chart\", which is not a word of the quote \"a picture\"")
    }

    func testACuedBeatWithNoWordsIsRefused() {
        let message = refusal(beats: "picture = { cue = \"a picture\" }", words: nil)
        XCTAssertEqual(message, "`beats.picture` quotes the narration, but the scene has no words: there is no `<scene>.words.json` beside it and none was handed in (`liven transcribe` makes one)")
    }

    func testACuesKeysAreChecked() {
        XCTAssertEqual(refusal(beats: "picture = { cue = \"a picture\", at = 2 }"),
                       "`beats.picture.at` is not a key here (known: cue, edge, nth, on)")
        XCTAssertEqual(refusal(beats: "picture = { on = \"picture\" }"),
                       "`beats.picture.cue` is the words of the narration the beat lands on, as `cue = \"comes back as a picture\"`")
        XCTAssertEqual(refusal(beats: "picture = { cue = \"a picture\", edge = \"middle\" }"),
                       "`beats.picture.edge` is \"start\" or \"end\": which edge of the word the beat lands on")
        XCTAssertEqual(refusal(beats: "picture = { cue = \"a picture\", nth = 0 }"),
                       "`beats.picture.nth` is a whole number from 1: which of the places the quote is spoken")
    }

    // MARK: Matching

    func testAPhraseMatchesWholeWordsWithCaseAndPunctuationIgnored() {
        let words = NarrationWords(words: NarrationTests.spoken.split(separator: " ").enumerated().map {
            NarrationWords.Word(String($1), Double($0) * 0.5, Double($0) * 0.5 + 0.4)
        })
        XCTAssertEqual(words.find("CHARTS a chart").map(\.words), [2..<5])
        XCTAssertEqual(words.find("chart").map(\.start), [2.0, 8.0])
        XCTAssertTrue(words.find("char").isEmpty)
        XCTAssertTrue(words.find("—").isEmpty)
        XCTAssertEqual(words.lines().map(\.text), ["Tug draws charts.", "A chart comes back as a picture.", "The picture is yours, and the chart is yours."])
    }

    // MARK: Hyphens and dashes

    /// Spoken with a hyphen in one word and a dash in another.
    static let hyphenated = "Tug draws charts on-device, right in the transcript—every one."

    func hyphenatedWords() -> NarrationWords {
        NarrationWords(words: NarrationTests.hyphenated.split(separator: " ").enumerated().map {
            NarrationWords.Word(String($1), Double($0) * 0.5, Double($0) * 0.5 + 0.4)
        })
    }

    func testAWordIsDividedAtHyphensAndDashesForComparingAndNothingElse() {
        XCTAssertEqual(NarrationWords.comparableParts("on-device,"), ["on", "device"])
        XCTAssertEqual(NarrationWords.comparableParts("transcript—every"), ["transcript", "every"])
        XCTAssertEqual(NarrationWords.comparableParts("well–known"), ["well", "known"])
        XCTAssertEqual(NarrationWords.comparableParts("don't"), ["dont"])
        XCTAssertEqual(NarrationWords.comparableParts("and/or"), ["andor"])
        XCTAssertEqual(NarrationWords.comparableParts("—"), [])
        XCTAssertEqual(NarrationWords.comparableParts("-ish"), ["ish"])
        XCTAssertEqual(NarrationWords.comparableWords("on-device, right"), ["on", "device", "right"])
    }

    func testAHyphenatedWordIsFoundQuotedAsOneWordOrTwo() {
        let words = hyphenatedWords()
        XCTAssertEqual(words.find("on-device").map(\.words), [3..<4])
        XCTAssertEqual(words.find("on device").map(\.words), [3..<4])
        XCTAssertEqual(words.find("charts on device right").map(\.words), [2..<5])
        XCTAssertEqual(words.find("the transcript every one").map(\.words), [6..<9])
        XCTAssertEqual(words.find("transcript").map(\.words), [], "a match is whole words: half of transcript—every is not one")
        XCTAssertEqual(words.find("device").map(\.words), [])
        XCTAssertEqual(words.found("ON DEVICE", name: "w").lines, ["   1.50 s  \"on-device,\"  in: Tug draws charts on-device, right in the transcript—every one."])
        XCTAssertEqual(words.nearest("device off").map(\.text), ["Tug draws charts on-device, right in the transcript—every one."])
    }

    func testACueLandsOnAHyphenatedWordQuotedEitherWay() throws {
        let words = NarrationTests.wordsJSON(NarrationTests.hyphenated)
        let quoted = try scene(beats: "picture = { cue = \"charts on device\", on = \"device\" }", words: words)
        XCTAssertEqual(quoted.beats["picture"]!, 1.5, accuracy: 1e-9)
        let whole = try scene(beats: "picture = { cue = \"charts on-device\", on = \"on-device\", edge = \"end\" }", words: words)
        XCTAssertEqual(whole.beats["picture"]!, 1.9, accuracy: 1e-9)
        let after = try scene(beats: "picture = { cue = \"on device right\", on = \"right\" }", words: words)
        XCTAssertEqual(after.beats["picture"]!, 2.0, accuracy: 1e-9)
        let dash = try scene(beats: "picture = { cue = \"transcript every\", on = \"every\" }", words: words)
        XCTAssertEqual(dash.beats["picture"]!, 3.5, accuracy: 1e-9)
        XCTAssertEqual(refusal(beats: "picture = { cue = \"on device\", on = \"devices\" }", words: words),
                       "`beats.picture.on` is \"devices\", which is not a word of the quote \"on device\"")
    }

    // MARK: Unchanged

    /// A scene with no quoting beat never opens the words file: one that would not read lies beside it, and the scene
    /// reads as it does with none.
    func testASceneWithNoCueNeverReadsTheWordsFileAndReadsAsBefore() throws {
        let hello = package.appendingPathComponent("Examples/hello.toml")
        let copy = folder.appendingPathComponent("hello.toml")
        try FileManager.default.copyItem(at: hello, to: copy)
        try "this is not JSON".write(to: FolderExport.wordsFile(for: copy), atomically: true, encoding: .utf8)
        let before = try XCTUnwrap(try loadDrawing(scene: hello) as? Scene)
        let after = try XCTUnwrap(try loadDrawing(scene: copy) as? Scene)
        XCTAssertEqual(after.beats, before.beats)
        XCTAssertEqual(after.summary, before.summary)
        XCTAssertEqual(after.schedule.items.map(\.acts), before.schedule.items.map(\.acts))
        XCTAssertNil(after.env.narration)
        XCTAssertFalse(after.sources.contains(FolderExport.wordsFile(for: copy)))
    }

    // MARK: The example

    /// The example's beats land on the words of its estimated narration, and the scene notes that they are estimated.
    func testTheNarrationExampleLandsOnItsWords() throws {
        let url = package.appendingPathComponent("Examples/narration.liven")
        let s = try XCTUnwrap(try loadDrawing(scene: url) as? Scene)
        XCTAssertEqual(s.beats["files"]!, 2.4, accuracy: 1e-9)
        XCTAssertEqual(s.beats["scene"]!, 3.25, accuracy: 1e-9)
        XCTAssertEqual(s.beats["style"]!, 6.5, accuracy: 1e-9)
        XCTAssertEqual(s.beats["follows"]!, 12.4, accuracy: 1e-9)
        XCTAssertEqual(Set(s.env.cuedBeats), ["files", "scene", "style", "follows"])
        XCTAssertTrue(s.sources.contains(FolderExport.wordsFile(for: url)))
        XCTAssertTrue(s.summary.contains { $0.hasPrefix("note: the narration's times are estimated") })
        XCTAssertLessThanOrEqual(s.beats["follows"]!, s.until)
    }

    // MARK: [narration]

    func testNarrationsKeysAndKindsAreChecked() throws {
        let s = try scene(beats: "fixed = 1\npicture = 2", extra: "[narration]\naudio = \"take.wav\"\nscript = \"script.md\"\nrate = 140")
        XCTAssertEqual(s.beats["fixed"], 1)
        XCTAssertEqual(try NarrationSettings.read(["narration": ["audio": "take.wav", "rate": 140]]), NarrationSettings(audio: "take.wav", rate: 140))
        XCTAssertNil(try NarrationSettings.read([:]))
        XCTAssertThrowsError(try scene(beats: "fixed = 1\npicture = 2", extra: "[narration]\nvoice = \"me\"")) {
            XCTAssertEqual("\($0)", "`narration.voice` is not a key here (known: audio, rate, script)")
        }
        XCTAssertThrowsError(try scene(beats: "fixed = 1\npicture = 2", extra: "[narration]\nrate = 0")) {
            XCTAssertEqual("\($0)", "`narration.rate` is words per minute, a number above 0")
        }
        XCTAssertThrowsError(try scene(beats: "fixed = 1\npicture = 2", extra: "[narration]\naudio = 3")) {
            XCTAssertEqual("\($0)", "`narration.audio` must be a string")
        }
    }
}
