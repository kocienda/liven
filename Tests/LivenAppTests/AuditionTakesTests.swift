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

    func testARiggedMemberIsTheFullFormTheLadderThenItsPosesWithItsGesturesToPlay() throws {
        let (file, text) = cat
        let read = try CastMemberFile(contentsOf: file)
        XCTAssertFalse(read.poses.isEmpty)
        XCTAssertEqual(AuditionTakes.takes(in: text),
                       [.full, .height(240), .height(96), .height(48), .height(24)] + read.poses.filter { $0 != "rest" }.map(AuditionTakes.Take.pose))
        XCTAssertEqual(AuditionTakes.gestures(in: text), read.gestures)
        XCTAssertEqual(AuditionTakes.Take.height(96).title, "96 px")
    }

    func testAnUnriggedMemberIsTheFullFormAndTheLadderAlone() {
        let sized = "height = 60\n" + plain
        XCTAssertEqual(AuditionTakes.takes(in: sized), [.full, .height(240), .height(96), .height(48), .height(24)])
        XCTAssertEqual(AuditionTakes.gestures(in: plain), [])
    }

    func testAMemberWithNoHeightHasNoLadderSinceNoUseCanSizeIt() throws {
        XCTAssertEqual(AuditionTakes.takes(in: plain), [.full])
        XCTAssertEqual(AuditionTakes.takes(in: "label = \"Box\n[[shape]\n"), [.full])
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
        XCTAssertTrue(row.takes.contains(.pose(pose)))
        XCTAssertTrue(row.takes.contains(.pose("\(pose)-gone")))
        XCTAssertEqual(row.takes.prefix(5), [.full, .height(240), .height(96), .height(48), .height(24)])
        let own = folder.appendingPathComponent("props/cat.toml")
        XCTAssertNoThrow(try AuditionTakes.draw(.pose(pose), text: text, file: own, on: .movie, scene: scene, styles: nil, bake: .later).get())
        if case .success = AuditionTakes.draw(.pose(pose), text: now, file: own, on: .movie, scene: scene, styles: nil, bake: .later) {
            XCTFail("a pose the text no longer has is refused")
        }
        // A member made new on audition has no Before: the row is Now's.
        XCTAssertEqual(AuditionTakes.row(before: nil, now: plain).takes, AuditionTakes.takes(in: plain))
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
    }

    func testTheGroundsAreTheMannersAndTheMovies() {
        let grounds = AuditionTakes.grounds(of: scene, styles: nil)
        XCTAssertEqual(grounds.first, .manner(night: false))
        XCTAssertEqual(grounds.last, .movie)
        let two = Manner.resolve(scene: scene, styles: nil)?.manner.twoGrounds == true
        XCTAssertEqual(grounds.contains(.manner(night: true)), two, "night only where the manner has both")
    }
}
