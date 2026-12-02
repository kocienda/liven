@testable import LivenAppCore
import LivenKit
import XCTest

/// A breakdown's shots on the ruler: their stretches, the markers left once the shots' own are taken out, and what a
/// shot's marker dropped on a word writes.
final class TimelineShotsTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    private var folder: URL!
    private var scene: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("timeline-shots-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        scene = folder.appendingPathComponent("breakdown.liven")
        try FileManager.default.copyItem(at: package.appendingPathComponent("Examples/breakdown.liven"), to: scene)
        try FileManager.default.copyItem(at: package.appendingPathComponent("Examples/breakdown.words.json"), to: FolderExport.wordsFile(for: scene))
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private var file: SceneFile { get throws { try SceneFile(contentsOf: scene) } }

    private func drawing() throws -> Scene { try XCTUnwrap(try loadDrawing(scene: scene) as? Scene) }

    private func lane() throws -> NarrationLane {
        try XCTUnwrap(NarrationLane.read(scene: scene, file: try file, map: TakeMap(try drawing().breakdown)))
    }

    /// `edit` made on the scene file, which is saved, and the scene read again.
    private func made(_ edit: Edit) throws -> (file: SceneFile, breakdown: Breakdown) {
        var changed = try file
        try edit.make(&changed)
        try changed.text.write(to: scene, atomically: true, encoding: .utf8)
        return (changed, try XCTUnwrap(try drawing().breakdown))
    }

    private func shot(_ name: String, in file: SceneFile) -> [String: Any] {
        (file.value(at: SceneFile.Address([.key("shot"), .key(name)])) as? [String: Any]) ?? [:]
    }

    /// The first word of the lane that starts at or after `time`.
    private func word(from time: Double, in lane: NarrationLane) throws -> Int {
        try XCTUnwrap(lane.words.firstIndex { $0.start >= time })
    }

    func testTheStretchesAreTheShotsAndTheBeatsAreLeftWithoutThem() throws {
        let scene = try drawing()
        let breakdown = try XCTUnwrap(scene.breakdown)
        let stretches = TimelineShots.stretches(of: breakdown)
        XCTAssertEqual(stretches.map(\.label), ["1 open · full", "2 hello · camera", "3 numbers · split", "4 quiet · overlay", "5 back · camera", "6 close · full"])
        XCTAssertEqual(stretches.map(\.start), breakdown.shots.map(\.start))
        XCTAssertEqual(stretches.map(\.end), breakdown.shots.map(\.end))
        XCTAssertEqual(TimelineShots.stretches(of: nil), [])
        // The scenes' band: each scene over its run of shots, from its first shot's start to its last shot's end.
        let shots = breakdown.shots
        XCTAssertEqual(TimelineShots.scenes(of: breakdown), [
            TimelineShots.SceneStretch(name: "opening", note: "The title, then hello", start: shots[0].start, end: shots[1].end),
            TimelineShots.SceneStretch(name: "story", note: "The numbers and a thought", start: shots[2].start, end: shots[3].end),
            TimelineShots.SceneStretch(name: "wrap", note: "Back to camera and the end card", start: shots[4].start, end: shots[5].end),
        ])
        XCTAssertEqual(TimelineShots.scenes(of: nil), [])
        // The engine writes each shot's name among the scene's beats; the ruler's beats are the file's own three.
        XCTAssertEqual(Set(scene.schedule.beats.map(\.name)), ["hundred", "forty", "six", "open", "hello", "numbers", "quiet", "back", "close"])
        XCTAssertEqual(Set(TimelineShots.beats(scene.schedule.beats, without: breakdown).map(\.name)), ["hundred", "forty", "six"])
        XCTAssertEqual(TimelineShots.beats(scene.schedule.beats, without: nil), scene.schedule.beats)
    }

    func testAShotsMarkerDroppedOnAWordWritesItsCueAndNoBeat() throws {
        let lane = try lane()
        let before = try XCTUnwrap(try drawing().breakdown)
        // Two words into `quiet`: its marker carried later.
        let target = try word(from: before.shots[3].start, in: lane) + 2
        let edit = try TimelineShots.drop("quiet", at: lane.words[target].start, lane: lane, in: try file).get()
        XCTAssertEqual(edit.name, "Cue Shot on Word")
        XCTAssertEqual(edit.needs.map(\.description), ["shot.quiet"])
        let (changed, after) = try made(edit)
        let quote = try XCTUnwrap(lane.quote(of: target))
        XCTAssertEqual(shot("quiet", in: changed)["cue"] as? String, quote.cue)
        XCTAssertEqual(shot("quiet", in: changed)["on"] as? String, quote.on)
        XCTAssertEqual(changed.keys(at: "beats"), ["hundred", "forty", "six"], "nothing is written under [beats]")
        // The scene reads, and the shot starts on the word it was dropped on.
        XCTAssertEqual(after.shots[3].start, lane.words[target].start, accuracy: 1e-9)
        XCTAssertEqual(after.shots[2].end, lane.words[target].start, accuracy: 1e-9)
    }

    func testACueLeavesNoStaleOnOrNthAndKeepsTheEdge() throws {
        // `hello` written with an `nth`, an `on` and an `edge`, as a cue that needed them would be.
        var stale = try file
        try stale.set("video starts", at: "shot.hello.cue")
        try stale.set("starts", at: "shot.hello.on")
        try stale.set(1, at: "shot.hello.nth")
        try stale.set("start", at: "shot.hello.edge")
        try stale.text.write(to: scene, atomically: true, encoding: .utf8)
        let lane = try lane()
        // A word of the shot's own stretch whose quote needs neither `on` nor `nth`.
        let next = try XCTUnwrap(try drawing().breakdown).shots[2].start
        let target = try XCTUnwrap(lane.words.indices.first { i in
            guard i > 3, lane.words[i].start < next, let q = lane.quote(of: i) else { return false }
            return q.on == nil && q.nth == nil
        })
        let quote = try XCTUnwrap(lane.quote(of: target))
        let (changed, after) = try made(try TimelineShots.cue("hello", onto: target, lane: lane, in: try file).get())
        let hello = shot("hello", in: changed)
        XCTAssertEqual(hello["cue"] as? String, quote.cue)
        XCTAssertNil(hello["on"])
        XCTAssertNil(hello["nth"])
        XCTAssertEqual(hello["edge"] as? String, "start")
        XCTAssertEqual(after.shots[1].start, lane.words[target].start, accuracy: 1e-9)
    }

    func testAShotThatAddedTimeIsCuedAndGivesUpItsLength() throws {
        let lane = try lane()
        let before = try XCTUnwrap(try drawing().breakdown)
        XCTAssertEqual(before.shots[5].given, 3)
        // The end card dropped on the narration's last word: it starts on it and no longer adds its own time.
        let last = lane.words.count - 1
        let (changed, after) = try made(try TimelineShots.cue("close", onto: last, lane: lane, in: try file).get())
        XCTAssertNotNil(shot("close", in: changed)["cue"])
        XCTAssertNil(shot("close", in: changed)["length"])
        XCTAssertNil(after.shots[5].given)
        XCTAssertTrue(after.shots[5].cued)
        XCTAssertEqual(after.shots[5].start, lane.words[last].start, accuracy: 1e-9)
        XCTAssertEqual(after.gaps.count, 1, "only the title adds time now")
    }

    func testTheFirstShotIsHeldAndADropOffEveryWordWritesNothing() throws {
        let lane = try lane()
        let first: (Result<Edit, Placing.Refusal>) -> String? = { if case .failure(let r) = $0 { return r.message }; return nil }
        XCTAssertEqual(TimelineShots.held("open", in: try file)?.message, "The first shot starts at 0.")
        XCTAssertNil(TimelineShots.held("hello", in: try file))
        XCTAssertEqual(first(TimelineShots.drop("open", at: lane.words[4].start, lane: lane, in: try file)), "The first shot starts at 0.")
        XCTAssertEqual(first(TimelineShots.cue("open", onto: 4, lane: lane, in: try file)), "The first shot starts at 0.")
        // Past the last word there is no word under the marker; and a scene with no words has nowhere to drop one.
        XCTAssertEqual(first(TimelineShots.drop("quiet", at: 1000, lane: lane, in: try file)), "Drop a shot's marker on a word of the Sound channel")
        XCTAssertEqual(first(TimelineShots.drop("quiet", at: 20, lane: nil, in: try file)),
                       "A shot starts on a word of the Sound channel, and this movie has no words yet")
        XCTAssertEqual(first(TimelineShots.cue("nowhere", onto: 4, lane: lane, in: try file)), "The file has no shot `nowhere`")
    }
}
