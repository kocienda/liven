import Foundation
import LivenAppCore
import LivenKit
import XCTest

final class AuditionTakesTests: XCTestCase {
    private var folder: URL!
    private var scene: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("takes-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        scene = folder.appendingPathComponent("movie.liven")
        try "size = [400, 400]\n[style]\nname = \"neomod\"\n".write(to: scene, atomically: true, encoding: .utf8)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: folder)
    }

    private var cat: (file: URL, text: String) {
        let file = Cast.builtInFile(named: "cat")
        return (file, Cast.builtInText(of: file) ?? "")
    }

    private let plain = """
    label = "Box"

    [[shape]]
    kind = "rect"
    at = [0, 0]
    size = [100, 60]
    fill = "ink"
    """

    func testARiggedMemberIsTheStageItsPosesInTheStripAndTheLadderWithItsGesturesToPlay() throws {
        let (file, text) = cat
        let read = try CastMemberFile(contentsOf: file)
        XCTAssertFalse(read.poses.isEmpty)
        let parts = AuditionTakes.parts(in: text)
        XCTAssertEqual(parts.stage, .full)
        XCTAssertEqual(parts.strip, read.poses.filter { $0 != "rest" }.map(AuditionTakes.Take.pose))
        XCTAssertEqual(parts.ladder, [.height(240), .height(96), .height(48), .height(24)])
        XCTAssertEqual(AuditionTakes.gestures(in: text), read.gestures)
        XCTAssertEqual(AuditionTakes.Take.height(96).title, "96 px")
    }

    func testASizedMemberWithNoRigIsTheStageAndTheLadderWithAnEmptyStrip() {
        let sized = "height = 60\n" + plain
        let parts = AuditionTakes.parts(in: sized)
        XCTAssertEqual(parts.stage, .full)
        XCTAssertEqual(parts.strip, [])
        XCTAssertEqual(parts.ladder, [.height(240), .height(96), .height(48), .height(24)])
        XCTAssertEqual(AuditionTakes.gestures(in: plain), [])
    }

    func testAMemberWithNoHeightHasNoLadderSinceNoUseCanSizeIt() throws {
        XCTAssertEqual(AuditionTakes.parts(in: plain), AuditionTakes.Parts())
        XCTAssertEqual(AuditionTakes.parts(in: plain).all, [.full])
        XCTAssertEqual(AuditionTakes.parts(in: "label = \"Box\n[[shape]\n"), AuditionTakes.Parts(), "a text that does not read is the stage alone")
        let file = folder.appendingPathComponent("props/box.toml")
        let drawable = plain.replacingOccurrences(of: "fill = \"ink\"", with: "color = \"ink\"")
        if case .success = AuditionTakes.draw(.height(96), text: drawable, file: file, on: .movie, scene: scene, styles: nil, bake: .later) {
            XCTFail("a member with no height is refused a size, so the ladder is not offered for it")
        }
        XCTAssertNoThrow(try AuditionTakes.draw(.full, text: drawable, file: file, on: .movie, scene: scene, styles: nil, bake: .later).get())
    }

    func testEachRungIsDrawnInTheFormAUseThatSizeWouldDraw() throws {
        let (file, text) = cat
        // The cat has a small form, which a use under its `under` draws: the 24 px rung is it, the 240 px rung is not.
        let small = try XCTUnwrap(try CastMemberFile(contentsOf: file).forms.first { $0.name == "small" })
        XCTAssertLessThan(24, small.under)
        XCTAssertGreaterThan(240, small.under)
        func drawn(_ take: AuditionTakes.Take) throws -> Drawing {
            try AuditionTakes.draw(take, text: text, file: file, on: .manner(night: false), scene: scene, styles: nil, bake: .later).get().drawing
        }
        let big = try drawn(.height(240)), little = try drawn(.height(24))
        XCTAssertGreaterThan(big.summary.count, little.summary.count, "the small form is fewer shapes of its own")
        let (setting, look) = AuditionTakes.drawing(.height(24), on: .manner(night: false), scene: scene, styles: nil)
        XCTAssertEqual(look.size, 24)
        XCTAssertNil(setting.scene, "the manner's ground draws the member alone")
        XCTAssertEqual(look.style, Manner.resolve(scene: scene, styles: nil)?.manner.day)
        XCTAssertEqual(AuditionTakes.drawing(.full, on: .movie, scene: scene, styles: nil).setting.scene, scene)
    }

    func testAPoseAndAGestureAreDrawnAndAGesturePlays() throws {
        let (file, text) = cat
        let read = try CastMemberFile(contentsOf: file)
        let pose = try XCTUnwrap(read.poses.first { $0 != "rest" })
        XCTAssertNoThrow(try AuditionTakes.draw(.pose(pose), text: text, file: file, on: .movie, scene: scene, styles: nil, bake: .later).get())
        let gesture = try XCTUnwrap(read.gestures.first)
        let played = try AuditionTakes.draw(.full, text: text, file: file, on: .movie, scene: scene, styles: nil, play: gesture, bake: .later).get()
        let still = try AuditionTakes.draw(.full, text: text, file: file, on: .movie, scene: scene, styles: nil, bake: .later).get()
        XCTAssertGreaterThan(played.drawing.until, still.drawing.until, "a gesture played runs for its span")
    }

    func testAFaceSetToLookAtIsDrawnAndWritesNoFile() throws {
        let file = Cast.builtInFile(named: "adult", scene: scene)
        let text = try XCTUnwrap(Cast.builtInText(of: file))
        let rest = try XCTUnwrap(AuditionTakes.face(text: text, file: file, on: .movie, scene: scene, styles: nil, wear: FaceWear()))
        XCTAssertNil(rest.expression)
        // An expression and a gaze, made by the Face section's own edits on the setting.
        var wear = FaceWear().applying(Facing.choose("smug", of: FaceWear.use, face: rest))
        wear = wear.applying(Facing.gaze([1, 0], of: FaceWear.use, face: rest))
        wear = wear.applying(Facing.tilt(-6, of: FaceWear.use))
        XCTAssertFalse(wear.isRest)
        let worn = try XCTUnwrap(AuditionTakes.face(text: text, file: file, on: .movie, scene: scene, styles: nil, wear: wear))
        XCTAssertEqual(worn.expression, "smug")
        XCTAssertEqual(worn.setting.gaze, [1, 0])
        XCTAssertEqual(worn.head?.tilt, -6)
        // A gesture played is drawn wearing it too.
        let gesture = try XCTUnwrap(try CastMemberFile(contentsOf: file).gestures.first)
        let played = try AuditionTakes.draw(.full, text: text, file: file, on: .movie, scene: scene, styles: nil, play: gesture, wear: wear, bake: .later).get()
        XCTAssertEqual(played.drawing.faces.first?.expression, "smug")
        // The setting is kept apart from the picture drawn without it, and the file is as it was.
        XCTAssertNotEqual(AuditionTakes.Key(file: file, text: text, ground: .movie, take: .full, pixels: 100),
                          AuditionTakes.Key(file: file, text: text, ground: .movie, wear: wear, take: .full, pixels: 100))
        XCTAssertEqual(Cast.builtInText(of: file), text)
        // Rest, a gaze straight ahead and no tilt come back to the member's own face.
        var back = wear.applying(Facing.choose("rest", of: FaceWear.use, face: worn))
        back = back.applying(Facing.gaze([0, 0], of: FaceWear.use, face: worn))
        back = back.applying(Facing.tilt(0, of: FaceWear.use))
        XCTAssertEqual(back, FaceWear())
    }

    func testAPartsAmountSetToLookAtIsDrawn() throws {
        let file = Cast.builtInFile(named: "adult", scene: scene)
        let text = try XCTUnwrap(Cast.builtInText(of: file))
        let rest = try XCTUnwrap(AuditionTakes.face(text: text, file: file, on: .movie, scene: scene, styles: nil, wear: FaceWear()))
        let wear = FaceWear().applying(Facing.set("mouth", to: Facing.Value("smirk", amount: 0.3), of: FaceWear.use, face: rest))
        XCTAssertFalse(wear.isRest, wear.text)
        let worn = try XCTUnwrap(AuditionTakes.face(text: text, file: file, on: .movie, scene: scene, styles: nil, wear: wear))
        XCTAssertEqual(worn.setting.parts["mouth"]?.amount, 0.3)
    }

    func testACastMembersWindowDrawsTheFaceItsLookWears() throws {
        let file = Cast.builtInFile(named: "adult", scene: scene)
        let text = try XCTUnwrap(Cast.builtInText(of: file))
        let look = CastMemberDocument.Look(wear: FaceWear().applying(Edit("Expression") { try $0.set("surprised", at: "wear.expression") }))
        let drawn = try CastMemberDocument.draw(text: text, at: file, in: CastMemberDocument.Setting(), look: look, bake: .later).get()
        XCTAssertEqual(drawn.drawing.faces.first?.expression, "surprised")
        XCTAssertEqual(drawn.file?.text, text, "the look writes nothing into the member's text")
    }

    func testEachPoseButRestIsOfferedToPlayGoneToFromRestAndBack() throws {
        let (file, text) = cat
        let read = try CastMemberFile(contentsOf: file)
        let poses = read.poses.filter { $0 != "rest" }
        XCTAssertFalse(poses.isEmpty)
        XCTAssertEqual(AuditionTakes.played(in: text),
                       read.gestures.map(AuditionTakes.Played.gesture) + poses.map(AuditionTakes.Played.pose))
        XCTAssertEqual(AuditionTakes.row(before: nil, now: text).played, AuditionTakes.played(in: text))
        XCTAssertEqual(AuditionTakes.played(in: plain), [])
        let visited = try AuditionTakes.draw(.full, text: text, file: file, on: .movie, scene: scene, styles: nil, visit: poses[0], bake: .later).get()
        let still = try AuditionTakes.draw(.full, text: text, file: file, on: .movie, scene: scene, styles: nil, bake: .later).get()
        XCTAssertGreaterThanOrEqual(visited.drawing.until, Visit.end, "the pose is gone to, held and left")
        XCTAssertGreaterThan(visited.drawing.until, still.drawing.until)
    }

    func testBothHalvesShowTheSameTakesBeforeFromKeptBytesNowFromTheFile() throws {
        let (file, text) = cat
        let pose = try XCTUnwrap(try CastMemberFile(contentsOf: file).poses.first { $0 != "rest" })
        // Now loses a pose Before had: the row keeps it, and Now's half draws the refusal there.
        let now = text.replacingOccurrences(of: "[pose.\(pose)]", with: "[pose.\(pose)-gone]")
        let row = AuditionTakes.row(before: text, now: now)
        XCTAssertEqual(row.parts.strip.first, .pose("\(pose)-gone"), "Now's poses first")
        XCTAssertTrue(row.parts.strip.contains(.pose(pose)), "Before's lost pose kept after them")
        XCTAssertEqual(row.parts.ladder, [.height(240), .height(96), .height(48), .height(24)], "the ladder is not doubled")
        XCTAssertEqual(row.parts.stage, .full)
        let own = folder.appendingPathComponent("props/cat.toml")
        XCTAssertNoThrow(try AuditionTakes.draw(.pose(pose), text: text, file: own, on: .movie, scene: scene, styles: nil, bake: .later).get())
        if case .success = AuditionTakes.draw(.pose(pose), text: now, file: own, on: .movie, scene: scene, styles: nil, bake: .later) {
            XCTFail("a pose the text no longer has is refused")
        }
        // A member made new on audition has no Before: the row is Now's.
        XCTAssertEqual(AuditionTakes.row(before: nil, now: plain).parts, AuditionTakes.parts(in: plain))
        // A member sized in Before alone keeps its ladder in the row.
        XCTAssertEqual(AuditionTakes.row(before: "height = 60\n" + plain, now: plain).parts.ladder, AuditionTakes.ladder.map(AuditionTakes.Take.height))
    }

    /// The stage still, a pose shown on it, a gesture and a pose visited are drawn in one frame, so the member is one
    /// size still and moving; a pose in the strip is fitted alone.
    func testTheStageAndEveryPlayAreDrawnInOneFrame() throws {
        let (file, text) = cat
        let read = try CastMemberFile(contentsOf: file)
        let pose = try XCTUnwrap(read.poses.first { $0 != "rest" }), gesture = try XCTUnwrap(read.gestures.first)
        func size(_ take: AuditionTakes.Take, play: String? = nil, visit: String? = nil, frame: AuditionTakes.Frame? = nil) throws -> [Double] {
            let layout = try AuditionTakes.draw(take, text: text, file: file, on: .manner(night: false), scene: scene, styles: nil,
                                                play: play, visit: visit, frame: frame, bake: .later).get().drawing as? Scene
            let l = try XCTUnwrap(layout).layout(at: 0)
            return [l.width, l.height]
        }
        let stage = try size(.full)
        XCTAssertEqual(try size(.full, play: gesture), stage)
        XCTAssertEqual(try size(.full, visit: pose), stage)
        XCTAssertEqual(try size(.pose(pose), frame: .steady), stage)
        XCTAssertEqual(AuditionTakes.Frame.of(.pose(pose)), .fitted)
        XCTAssertEqual(AuditionTakes.Frame.of(.height(96)), .fitted)
        XCTAssertEqual(AuditionTakes.Frame.of(.full), .steady)
        XCTAssertEqual(AuditionTakes.Frame.of(.pose(pose), visit: pose), .steady)
        XCTAssertNotEqual(try size(.pose(pose)), stage, "a pose in the strip is fitted to itself")
    }

    func testARefusedFileYieldsTheMessageNotAPicture() {
        let file = folder.appendingPathComponent("props/box.toml")
        let result = AuditionTakes.draw(.full, text: "label = \"Box\n[[shape]\n", file: file, on: .movie, scene: scene, styles: nil)
        guard case .failure(let failure) = result else { return XCTFail("a text that does not read draws nothing") }
        XCTAssertTrue(failure.description.contains("line"), failure.description)
    }

    func testAPictureIsKeptByMemberBytesGroundAndSize() {
        let file = folder.appendingPathComponent("props/box.toml")
        let key = AuditionTakes.Key(file: file, text: plain, ground: .movie, take: .full, pixels: 200)
        XCTAssertEqual(key, AuditionTakes.Key(file: file, text: plain, ground: .movie, take: .full, pixels: 200))
        XCTAssertNotEqual(key, AuditionTakes.Key(file: file, text: plain + "\n", ground: .movie, take: .full, pixels: 200))
        XCTAssertNotEqual(key, AuditionTakes.Key(file: file, text: plain, ground: .manner(night: false), take: .full, pixels: 200))
        XCTAssertNotEqual(key, AuditionTakes.Key(file: file, text: plain, ground: .movie, take: .full, pixels: 100))
        XCTAssertNotEqual(key, AuditionTakes.Key(file: folder.appendingPathComponent("props/cup.toml"), text: plain, ground: .movie, take: .full, pixels: 200))
        // A pose in the strip and the same pose shown on the stage are two pictures.
        let strip = AuditionTakes.Key(file: file, text: plain, ground: .movie, take: .pose("sit"), pixels: 200)
        XCTAssertEqual(strip.frame, .fitted)
        XCTAssertNotEqual(strip, AuditionTakes.Key(file: file, text: plain, ground: .movie, take: .pose("sit"), frame: .steady, pixels: 200))
        XCTAssertEqual(key.frame, .steady)
    }

    func testTheSizesDisclosureIsClosedUntilOpenedAndKept() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "audition-\(UUID().uuidString)"))
        XCTAssertFalse(AuditionKept.sizesOpen(in: defaults))
        AuditionKept.setSizesOpen(true, in: defaults)
        XCTAssertTrue(AuditionKept.sizesOpen(in: defaults))
        AuditionKept.setSizesOpen(false, in: defaults)
        XCTAssertFalse(AuditionKept.sizesOpen(in: defaults))
    }

    /// The stage's size starts large, and one kept from the old range is brought into the new.
    func testTheStageSizeStartsLargeAndAnOldKeptSizeIsClampedIn() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "audition-\(UUID().uuidString)"))
        XCTAssertEqual(AuditionKept.size(in: defaults), AuditionKept.defaultSize)
        XCTAssertTrue(AuditionKept.sizes.contains(AuditionKept.defaultSize))
        AuditionKept.setSize(180, in: defaults)
        XCTAssertEqual(AuditionKept.size(in: defaults), AuditionKept.sizes.lowerBound)
        AuditionKept.setSize(5000, in: defaults)
        XCTAssertEqual(AuditionKept.size(in: defaults), AuditionKept.sizes.upperBound)
        AuditionKept.setSize(600, in: defaults)
        XCTAssertEqual(AuditionKept.size(in: defaults), 600)
    }

    /// A pose clicked in the strip is held on the stage; a click on it again, or on the stage, is rest; a pose the
    /// strip no longer has is rest.
    func testAClickedPoseIsHeldOnTheStageUntilClickedAgain() {
        let parts = AuditionTakes.Parts(strip: [.pose("sit"), .pose("wave")])
        XCTAssertEqual(parts.stage(holding: nil), .full)
        let held = AuditionTakes.Parts.held(nil, clicked: "sit")
        XCTAssertEqual(held, "sit")
        XCTAssertEqual(parts.stage(holding: held), .pose("sit"))
        XCTAssertEqual(AuditionTakes.Parts.held("sit", clicked: "wave"), "wave")
        XCTAssertNil(AuditionTakes.Parts.held("sit", clicked: "sit"))
        XCTAssertNil(AuditionTakes.Parts.held("sit", clicked: nil))
        XCTAssertEqual(parts.stage(holding: "gone"), .full)
    }

    func testTheGroundsAreTheMannersAndTheMovies() {
        let grounds = AuditionTakes.grounds(of: scene, styles: nil)
        XCTAssertEqual(grounds.first, .manner(night: false))
        XCTAssertEqual(grounds.last, .movie)
        let two = Manner.resolve(scene: scene, styles: nil)?.manner.twoGrounds == true
        XCTAssertEqual(grounds.contains(.manner(night: true)), two, "night only where the manner has both")
    }
}
