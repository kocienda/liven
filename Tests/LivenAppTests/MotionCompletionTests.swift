import LivenAppCore
import LivenKit
import Underling
import XCTest

/// The prompt's `!` completion: what it offers, what it knows, the scenes its previews are drawn from, and what a sent
/// prompt says of each name it mentions.
final class MotionCompletionTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    let completion = MotionCompletion(catalog: MotionCatalog(folders: []))

    func testItOffersTheMovesByRoleThenTheBehaviorsThenEveryCurve() {
        let items = completion.items()
        XCTAssertEqual(items.filter { ![MotionCompletion.behaviors, MotionCompletion.curves].contains($0.section) }.count, 21)
        XCTAssertEqual(items.filter { $0.section == MotionCompletion.behaviors }.map(\.name), BehaviorCatalog.builtIn.map(\.name))
        XCTAssertEqual(items.filter { $0.section == MotionCompletion.curves }.map(\.name), Curve.names)
        // Each section's rows stand together, in the provider's order.
        var order: [String] = []
        for item in items where order.last != item.section { order.append(item.section) }
        XCTAssertEqual(order, completion.sections)
        XCTAssertEqual(items.first?.name, "fade-in")
        XCTAssertTrue(items.first { $0.name == "pop" }!.detail.hasPrefix("0.45 s · Grows"))
        XCTAssertEqual(completion.trigger, "!")
    }

    func testItKnowsMovesAndCurves() {
        XCTAssertTrue(completion.knows("pop"))
        XCTAssertTrue(completion.knows("spring"))
        XCTAssertFalse(completion.knows("poop"))
    }

    func testARowAtRestShowsTheShapeStanding() {
        let items = completion.items()
        let fadeOut = items.first { $0.name == "fade-out" }!
        let pop = items.first { $0.name == "pop" }!
        let spring = items.first { $0.name == "spring" && $0.section == MotionCompletion.curves }!
        XCTAssertEqual(completion.restingFrame(for: fadeOut, count: 24), 0)
        XCTAssertEqual(completion.restingFrame(for: pop, count: 24), 23)
        XCTAssertEqual(completion.restingFrame(for: spring, count: 24), 23)
    }

    func testAMovesPreviewIsASceneThatUsesIt() throws {
        let pop = try XCTUnwrap(try MotionCatalog(folders: []).move(named: "pop"))
        let text = MotionPreview.scene(for: pop)
        let drawing = try loadDrawing(text: text, at: package.appendingPathComponent("Examples/preview-test.liven"))
        let scene = try XCTUnwrap(drawing as? Scene)
        let acts = scene.schedule.items.flatMap(\.acts)
        XCTAssertEqual(acts.map(\.name), ["appear"])
        XCTAssertEqual(acts.first?.named?.move, "pop")
        XCTAssertEqual(drawing.until, 1.05, accuracy: 1e-9)
        XCTAssertEqual(MotionPreview.times(until: drawing.until).count, 24)

        // A move that draws a stroke is previewed on a path with one.
        let drawOn = try XCTUnwrap(try MotionCatalog(folders: []).move(named: "draw-on"))
        let drawn = try XCTUnwrap(try loadDrawing(text: MotionPreview.scene(for: drawOn), at: package.appendingPathComponent("Examples/preview-test.liven")) as? Scene)
        XCTAssertEqual(drawn.schedule.items.first?.kind, .shape("path"))
        XCTAssertEqual(drawn.schedule.items.flatMap(\.acts).map(\.name), ["draw"])
        XCTAssertEqual(drawn.schedule.items.flatMap(\.acts).first?.named?.move, "draw-on")
    }

    func testACurvesPreviewMovesADotOnIt() throws {
        let text = MotionPreview.scene(curve: "spring")
        XCTAssertTrue(text.contains("ease = \"spring\""))
        let drawing = try loadDrawing(text: text, at: package.appendingPathComponent("Examples/preview-test.liven"))
        XCTAssertEqual(drawing.until, 1.6, accuracy: 1e-9)
    }

    func testAPreviewDrawsItsFramesAtTheRowsSize() throws {
        let item = try XCTUnwrap(completion.items().first { $0.name == "pulse" })
        let frames = completion.previewFrames(for: item, side: 32, scale: 2)
        XCTAssertEqual(frames.count, 24)
        XCTAssertEqual(frames.first?.width, 64)
        XCTAssertEqual(frames.first?.height, 64)
    }

    func testAPromptCarriesWhatEachNameMeans() {
        let catalog = MotionCatalog(folders: [])
        let said = MotionMentions.definitions(in: "make it !pop then !spring, and !pop again", catalog: catalog)
        XCTAssertEqual(said.count, 2)
        XCTAssertEqual(said[0], "`!pop` is the move `pop` (enter, 0.45 s, ease back): Grows from half its size past full and settles: a cheerful arrival for something worth noticing. "
            + "Write it on the shape or group as `enter = \"pop\"`, or `enter = { move = \"pop\", at = <time>, dur = <seconds>, ease = <curve>, from = <number> }`. "
            + "It draws as `appear = { at = <at>, dur = 0.45, scale = 0.5, ease = \"back\" }`.")
        XCTAssertEqual(said[1], "`!spring` is the curve `spring`: Overshoots a little and settles, inside the act's time: lively, physical. "
            + "Write it as `ease = \"spring\"` on a fly, appear, move, tuck or exit, or on a move's use.")
        XCTAssertEqual(MotionMentions.definitions(in: "no motion here, not even x!pop", catalog: catalog), [])
    }

    func testANameThatIsAMoveAndACurveSaysBoth() {
        let said = MotionMentions.definitions(in: "!bounce", catalog: MotionCatalog(folders: []))
        XCTAssertEqual(said.count, 1)
        XCTAssertTrue(said[0].hasPrefix("`!bounce` is the move `bounce` (accent"))
        XCTAssertTrue(said[0].contains("`!bounce` is the curve `bounce`"))
    }

    /// A move and a behavior may share a name: one paragraph says both, the move's first, then the behavior's
    /// with how a use is written and its params, then the curve's.
    func testANameThatIsAMoveABehaviorAndACurveSaysEach() {
        let said = MotionMentions.definitions(in: "!bounce and !wiggle", catalog: MotionCatalog(folders: []), behaviors: BehaviorCatalog(folders: []))
        XCTAssertEqual(said.count, 2)
        let bounce = said[0]
        XCTAssertTrue(bounce.hasPrefix("`!bounce` is the move `bounce`"), bounce)
        XCTAssertTrue(bounce.contains("`!bounce` is the behavior `bounce`: "), bounce)
        XCTAssertTrue(bounce.contains("`behave = { use = \"bounce\" }`, with params bounce (its material's, else 0.7), friction ("), bounce)
        let move = bounce.range(of: "is the move")!, behavior = bounce.range(of: "is the behavior")!, curve = bounce.range(of: "is the curve")!
        XCTAssertTrue(move.lowerBound < behavior.lowerBound && behavior.lowerBound < curve.lowerBound, bounce)
        // The accent move `wiggle` keeps its name; the behavior it shared it with is `jitter`.
        XCTAssertTrue(said[1].hasPrefix("`!wiggle` is the move `wiggle`"), said[1])
        XCTAssertFalse(said[1].contains("is the behavior"), said[1])
        let jitter = MotionMentions.definitions(in: "!jitter", catalog: MotionCatalog(folders: []), behaviors: BehaviorCatalog(folders: []))
        XCTAssertEqual(jitter.count, 1)
        XCTAssertTrue(jitter[0].contains("`behave = { use = \"jitter\" }`, with params amount ("), jitter[0])
        let orbit = MotionMentions.definitions(in: "!orbit", catalog: MotionCatalog(folders: []), behaviors: BehaviorCatalog(folders: []))
        XCTAssertEqual(orbit.count, 1)
        XCTAssertTrue(orbit[0].contains("`behave = { use = \"orbit\", around = … }`, with params around (place, required), period (4)"), orbit[0])
        XCTAssertTrue(completion.knows("orbit"))
    }

    /// Each built-in behavior's preview is a scene that reads and moves: its first frame and its last differ.
    func testEveryBehaviorsPreviewMoves() throws {
        let behaviors = completion.items().filter { $0.section == MotionCompletion.behaviors }
        XCTAssertEqual(behaviors.count, BehaviorCatalog.builtIn.count)
        for item in behaviors {
            let text = try XCTUnwrap(completion.previewScene(for: item), item.name)
            XCTAssertNoThrow(try loadDrawing(text: text, at: package.appendingPathComponent("Examples/preview-test.liven")), item.name)
            let frames = completion.previewFrames(for: item, side: 32, scale: 2)
            XCTAssertEqual(frames.count, MotionPreview.frames, item.name)
            let first = try XCTUnwrap(frames.first?.dataProvider?.data as Data?, item.name)
            let last = try XCTUnwrap(frames.last?.dataProvider?.data as Data?, item.name)
            XCTAssertNotEqual(first, last, "\(item.name) moves")
            XCTAssertEqual(completion.restingFrame(for: item, count: frames.count), frames.count - 1)
        }
    }

    /// The move `bounce` and the behavior `bounce` are two rows, each previewed from its own scene.
    func testAMoveAndABehaviorOfOneNameArePreviewedApart() throws {
        let items = completion.items().filter { $0.name == "bounce" && $0.section != MotionCompletion.curves }
        XCTAssertEqual(items.map(\.section), [MotionCompletion.emphasis, MotionCompletion.behaviors])
        let move = try XCTUnwrap(completion.previewScene(for: items[0]))
        let behavior = try XCTUnwrap(completion.previewScene(for: items[1]))
        XCTAssertNotEqual(move, behavior)
        XCTAssertTrue(behavior.contains("behave = { use = \"bounce\" }"), behavior)
        XCTAssertTrue(move.contains("accent = { move = \"bounce\""), move)
    }

    func testAMoveFromAnEdgeIsWrittenWithTheFramesSize() {
        let catalog = MotionCatalog(folders: [])
        let open = MotionMentions.definitions(in: "!move-in", catalog: catalog)[0]
        XCTAssertTrue(open.contains("side = <bottom, left, right or top>"), open)
        XCTAssertTrue(open.contains("fly = { land = <at> + 0.6, flight = 0.6, from = [\"= $dx * $frame_w\""), open)
        let sized = MotionMentions.definitions(in: "!move-in", catalog: catalog, frame: (w: 1080, h: 1920))[0]
        XCTAssertTrue(sized.contains("from = [-1080, 0]"), sized)
    }
}
