import LivenAppCore
import LivenKit
import XCTest

/// What the inspector's Arrange panes read and write, over `Examples/chirp.toml` at 3 s, when everything in it stands
/// still: a typed number is set whole in the key that holds the thing, and nothing else in the file changes.
final class MeasuringTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var url: URL { package.appendingPathComponent("Examples/chirp.toml") }
    var original: String { (try? String(contentsOf: url, encoding: .utf8)) ?? "" }

    func layout(_ text: String, at t: Double = 3) throws -> SceneLayout {
        try XCTUnwrap(try loadDrawing(text: text, at: url) as? Scene).layout(at: t)
    }

    func reading(_ a: SceneFile.Address, in text: String, at t: Double = 3) throws -> Measuring.Reading {
        try XCTUnwrap(Measuring.reading(of: a, in: try layout(text, at: t), file: try SceneFile(text: text)))
    }

    /// The text one typed number leaves, made on `text` as the inspector makes it.
    func after(_ m: Measuring.Measure, _ value: Double, _ a: SceneFile.Address, on text: String, at t: Double = 3) throws -> String {
        var file = try SceneFile(text: text)
        try Measuring.set(m, to: value, of: a, in: try layout(text, at: t)).make(&file)
        return file.text
    }

    /// The lines of `b` that differ from `a`'s, which must line up one for one.
    func changed(_ a: String, _ b: String) -> [String] {
        let x = a.components(separatedBy: "\n"), y = b.components(separatedBy: "\n")
        XCTAssertEqual(x.count, y.count)
        return zip(x, y).filter { $0 != $1 }.map { $1 }
    }

    func testAThingAtRestReadsAndWritesAtSizeAndTilt() throws {
        let r = try reading("shape[6]", in: original)
        XCTAssertEqual(r, Measuring.Reading(x: 560, y: 520, size: .pair(width: 860, height: 600), angle: 0))
        XCTAssertEqual(changed(original, try after(.x, 600.4, "shape[6]", on: original)), ["at = [600, 520]"])
        XCTAssertEqual(changed(original, try after(.y, 499.6, "shape[6]", on: original)), ["at = [560, 500]"])
        XCTAssertEqual(changed(original, try after(.width, 900, "shape[6]", on: original)), ["size = [900, 600]"])
        XCTAssertEqual(changed(original, try after(.height, 640, "shape[6]", on: original)), ["size = [860, 640]"])
        // The file says no tilt: the angle reads 0, and a typed one adds the key.
        let turned = try after(.angle, -7.2, "shape[6]", on: original)
        XCTAssertTrue(turned.contains("at = [560, 520]\nsize = [860, 600]\ntilt = -7\n"), turned)
        XCTAssertEqual(try reading("shape[6]", in: turned).angle, -7)
        // A number that is not this thing's to take changes nothing.
        XCTAssertEqual(try after(.scale, 2, "shape[6]", on: original), original)
        XCTAssertEqual(Measuring.Measure.x.name, "Move")
        XCTAssertEqual(Measuring.Measure.height.name, "Resize")
        XCTAssertEqual(Measuring.Measure.angle.name, "Rotate")
    }

    func testASizeOfOneNumberHasAWidthToTypeAndAHeightThatFollows() throws {
        let one = original.replacingOccurrences(of: "size = [860, 600]", with: "size = 860")
        guard case .one(let w, let h) = try reading("shape[6]", in: one).size else { return XCTFail("not one number") }
        XCTAssertEqual(w, 860)
        let l = try layout(one)
        let o = try XCTUnwrap(l.items[try XCTUnwrap(l.index(of: "shape[6]"))].outline)
        XCTAssertEqual(h, o.h, accuracy: 0.01)
        XCTAssertEqual(changed(one, try after(.width, 430, "shape[6]", on: one)), ["size = 430"])
        XCTAssertEqual(try after(.height, 430, "shape[6]", on: one), one)
    }

    func testAThingAtACornerReadsAndWritesItsCorner() throws {
        let cornered = original.replacingOccurrences(of: "at = [560, 520]\nsize = [860, 600]", with: "corner = [130, 220]\nsize = [860, 600]")
        let r = try reading("shape[6]", in: cornered)
        XCTAssertEqual([r.x, r.y], [130, 220])
        XCTAssertEqual(r.placeKey, "corner")
        XCTAssertEqual(changed(cornered, try after(.x, 100, "shape[6]", on: cornered)), ["corner = [100, 220]"])
        // A typed width leaves the corner where it is.
        XCTAssertEqual(changed(cornered, try after(.width, 900, "shape[6]", on: cornered)), ["size = [900, 600]"])
    }

    func testAChildOfAGroupIsInTheGroupsSpaceAndWrittenOnTheShape() throws {
        let r = try reading("shape[3]", in: original)
        XCTAssertEqual(r, Measuring.Reading(x: -170, y: 100, size: .pair(width: 356, height: 16), angle: 0))
        XCTAssertEqual(changed(original, try after(.y, 90, "shape[3]", on: original)), ["at = [-170, 90]"])
        // A tilt its template gives is read from the template and written on the shape.
        let tilted = original.replacingOccurrences(of: "[template.cable]\nin = \"cable\"\n", with: "[template.cable]\nin = \"cable\"\ntilt = 5\n")
        XCTAssertEqual(try reading("shape[3]", in: tilted).angle, 5)
        let turned = try after(.angle, 9, "shape[3]", on: tilted)
        XCTAssertTrue(turned.contains("at = [-170, 100]\nsize = [356, 16]\ntilt = 9\n"), turned)
        XCTAssertTrue(turned.contains("[template.cable]\nin = \"cable\"\ntilt = 5\n"))
        XCTAssertEqual(Measuring.placed("shape[3]", in: try SceneFile(text: original)).in, "cable")
    }

    func testASizedUseReadsAndWritesItsHeight() throws {
        let (text, scene) = try PlacingTests.sizedUse()
        defer { try? FileManager.default.removeItem(at: scene.deletingLastPathComponent()) }
        let l = try XCTUnwrap(try loadDrawing(text: text, at: scene) as? Scene).layout(at: 0)
        var file = try SceneFile(text: text)
        XCTAssertEqual(Measuring.reading(of: "shape[0]", in: l, file: file)?.size, .height(120))
        XCTAssertEqual(Measuring.holder(.size, of: "shape[0]", in: l, file: file)?.key, "shape[0].size")
        try Measuring.set(.size, to: 96, of: "shape[0]", in: l).make(&file)
        XCTAssertEqual(changed(text, file.text), ["size = 96"])
        // A scale typed beside it writes nothing: the use's height sets its scale.
        var scaled = try SceneFile(text: text)
        try Measuring.set(.scale, to: 2, of: "shape[0]", in: l).make(&scaled)
        XCTAssertEqual(scaled.text, text)
    }

    func testAGroupHasAScaleAndOneOnAPartItsOffset() throws {
        let cable = try reading("group.cable", in: original)
        XCTAssertEqual(cable, Measuring.Reading(x: 1400, y: 862, size: .scale(1), angle: 0))
        let scaled = try after(.scale, 1.256, "group.cable", on: original)
        XCTAssertTrue(scaled.contains("[group.cable]\nat = [1400, 862]\nfly = { land = \"plug\", from = [0, 420], flight = 0.5 }\nscale = 1.26\n"), scaled)
        XCTAssertEqual(try after(.width, 300, "group.cable", on: original), original)

        // The terminal stands on the MacBook's screen with no `at`: its offset reads 0, 0, and a typed X gives it one.
        let terminal = try reading("group.terminal", in: original)
        XCTAssertEqual([terminal.x, terminal.y], [0, 0])
        XCTAssertNil(terminal.placeKey)
        let moved = try after(.x, 30, "group.terminal", on: original)
        XCTAssertTrue(moved.contains("[group.terminal]\non = \"mac.screen\"\nat = [30, 0]\n"), moved)
        XCTAssertEqual(Measuring.placed("group.terminal", in: try SceneFile(text: original)).on, "mac.screen")
        // Fitted to the part, it is sized by its `fit`.
        let fitted = original.replacingOccurrences(of: "[group.terminal]\non = \"mac.screen\"\n", with: "[group.terminal]\non = \"mac.screen\"\nfit = 600\n")
        XCTAssertEqual(try reading("group.terminal", in: fitted).size, .fit(600))
        XCTAssertEqual(changed(fitted, try after(.fit, 540.4, "group.terminal", on: fitted)), ["fit = 540"])
        // A cast member's use is placed by its `at`, as a group is.
        XCTAssertEqual(changed(original, try after(.y, 450, "shape[13]", on: original)), ["at = [1400, 450]"])
    }

    /// The MacBook with a move after which it stands somewhere else, smaller and turned.
    var moving: String {
        original.replacingOccurrences(of: "at = [560, 520]\nsize = [860, 600]\n", with: "at = [560, 520]\nsize = [860, 600]\nmove = { at = 0.5, dur = 0.5, to = [700, 500], size = [430, 300], tilt = 10 }\n")
    }

    func testAThingAtTheEndOfAMoveReadsAndWritesTheMove() throws {
        let r = try reading("shape[6]", in: moving)
        XCTAssertEqual(r, Measuring.Reading(x: 700, y: 500, size: .pair(width: 430, height: 300), angle: 10,
                                            placeKey: "move · to", sizeKey: "move · size", angleKey: "move · tilt"))
        XCTAssertEqual(changed(moving, try after(.x, 710, "shape[6]", on: moving)), ["move = { at = 0.5, dur = 0.5, to = [710, 500], size = [430, 300], tilt = 10 }"])
        XCTAssertEqual(changed(moving, try after(.height, 310, "shape[6]", on: moving)), ["move = { at = 0.5, dur = 0.5, to = [700, 500], size = [430, 310], tilt = 10 }"])
        XCTAssertEqual(changed(moving, try after(.angle, 6, "shape[6]", on: moving)), ["move = { at = 0.5, dur = 0.5, to = [700, 500], size = [430, 300], tilt = 6 }"])

        // Before the move it stands at rest, and the same numbers are its own keys'.
        XCTAssertEqual(try reading("shape[6]", in: moving, at: 0.2), Measuring.Reading(x: 560, y: 520, size: .pair(width: 860, height: 600), angle: 0))
        XCTAssertEqual(changed(moving, try after(.x, 561, "shape[6]", on: moving, at: 0.2)), ["at = [561, 520]"])

        // A move that scales holds the size as its scale; one that goes nowhere leaves the place with `at`. The
        // second of two moves is named by its number.
        let two = original.replacingOccurrences(of: "at = [560, 520]\nsize = [860, 600]\n", with: "at = [560, 520]\nsize = [860, 600]\nmove = [{ at = 0.5, dur = 0.5, to = [700, 500] }, { at = 1.5, dur = 0.5, scale = 0.5 }]\n")
        let s = try reading("shape[6]", in: two)
        XCTAssertEqual(s, Measuring.Reading(x: 700, y: 500, size: .scale(0.5), angle: 0, placeKey: "move 1 · to", sizeKey: "move 2 · scale", angleKey: "move 2 · tilt"))
        XCTAssertEqual(changed(two, try after(.scale, 0.755, "shape[6]", on: two)), ["move = [{ at = 0.5, dur = 0.5, to = [700, 500] }, { at = 1.5, dur = 0.5, scale = 0.76 }]"])
        XCTAssertEqual(changed(two, try after(.y, 480, "shape[6]", on: two)), ["move = [{ at = 0.5, dur = 0.5, to = [700, 480] }, { at = 1.5, dur = 0.5, scale = 0.5 }]"])
    }

    func testAThingInMotionReadsNothingAndIsNotWritten() throws {
        let l = try layout(moving, at: 0.75)
        XCTAssertNil(Measuring.reading(of: "shape[6]", in: l, file: try SceneFile(text: moving)))
        XCTAssertEqual(Measuring.held("shape[6]", in: l), "In motion at this time. Move the playhead to where it stands still.")
        var file = try SceneFile(text: moving)
        XCTAssertThrowsError(try Measuring.set(.x, to: 1, of: "shape[6]", in: l).make(&file))
        XCTAssertEqual(file.text, moving)
        // A child of a group in flight is held with it; at 3 s nothing is.
        XCTAssertEqual(Measuring.held("shape[3]", in: try layout(original, at: 1.0)), "Its group is in motion at this time. Move the playhead to where it stands still.")
        XCTAssertNil(Measuring.held("shape[3]", in: try layout(original)))
    }

    func testAMoveATemplateGivesIsReadAndNotWritten() throws {
        let given = original.replacingOccurrences(of: "[template.cable]\nin = \"cable\"\n", with: "[template.cable]\nin = \"cable\"\nmove = { at = 0.5, dur = 0.5, to = [10, 20] }\n")
        let r = try reading("shape[3]", in: given)
        XCTAssertEqual([r.x, r.y], [10, 20])
        var file = try SceneFile(text: given)
        XCTAssertThrowsError(try Measuring.set(.x, to: 1, of: "shape[3]", in: try layout(given)).make(&file)) { error in
            XCTAssertEqual("\(error)", "`shape[3]` stands at the end of a move its template gives: the Stage writes the shape, not the template")
        }
    }

    func testTheShadowIsOnUnlessTheFileSaysOtherwise() throws {
        func made(_ on: Bool, _ a: SceneFile.Address, _ text: String) throws -> String {
            var file = try SceneFile(text: text)
            try Measuring.setShadow(on, of: a).make(&file)
            return file.text
        }
        let file = try SceneFile(text: original)
        XCTAssertTrue(Measuring.shadow(of: "shape[6]", in: file))
        XCTAssertFalse(Measuring.shadow(of: "shape[3]", in: file))   // its template turns it off
        XCTAssertFalse(Measuring.shadow(of: "shape[7]", in: file))   // it says so itself
        XCTAssertEqual(Measuring.setShadow(true, of: "shape[6]").name, "Shadow")
        // Off is written; on again takes the key away.
        let off = try made(false, "shape[6]", original)
        XCTAssertTrue(off.contains("at = [560, 520]\nsize = [860, 600]\nshadow = false\n"), off)
        XCTAssertEqual(try made(true, "shape[6]", off), original)
        // Where the template turns it off, on is written on the shape, and off again leaves it to the template.
        let on = try made(true, "shape[3]", original)
        XCTAssertTrue(on.contains("at = [-170, 100]\nsize = [356, 16]\nshadow = true\n"), on)
        XCTAssertEqual(try made(false, "shape[3]", on), original)
        XCTAssertEqual(try made(true, "shape[6]", original), original)
    }

    func testOpacityIsOneUnlessTheFileSaysOtherwiseAndOneTakesTheKeyAway() throws {
        func made(_ value: Double, _ a: SceneFile.Address, _ text: String) throws -> String {
            var file = try SceneFile(text: text)
            try Measuring.setOpacity(value, of: a).make(&file)
            return file.text
        }
        let file = try SceneFile(text: original)
        XCTAssertEqual(Measuring.opacity(of: "shape[6]", in: file), 1)
        XCTAssertEqual(Measuring.opacity(of: "group.cable", in: file), 1)
        XCTAssertEqual(Measuring.setOpacity(0.5, of: "shape[6]").name, "Opacity")
        // A value is written to two places; 1 again takes the key away, and the scene reads as before.
        let half = try made(0.504, "shape[6]", original)
        XCTAssertTrue(half.contains("at = [560, 520]\nsize = [860, 600]\nopacity = 0.5\n"), half)
        XCTAssertEqual(Measuring.opacity(of: "shape[6]", in: try SceneFile(text: half)), 0.5)
        XCTAssertNoThrow(try loadDrawing(text: half, at: url))
        XCTAssertEqual(try made(1, "shape[6]", half), original)
        // A group's is written on its table, and out of range is held to 0…1.
        let clear = try made(-2, "group.cable", original)
        XCTAssertEqual(Measuring.opacity(of: "group.cable", in: try SceneFile(text: clear)), 0)
        XCTAssertNoThrow(try loadDrawing(text: clear, at: url))
        XCTAssertEqual(try made(1, "shape[6]", original), original)
    }

    /// A shape in a part of a cast member drawn alone is written in the cast member's space, where the part's joint is too: a drag
    /// and a typed place both land there, whatever the joint.
    func testAShapeInAPartIsDraggedAndTypedInTheCastMembersSpace() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("liven-measure-\(UUID().uuidString)/props")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent()) }
        let castMember = folder.appendingPathComponent("kid.toml")
        try Data("""
        [group.arm]
        joint = [40, -20]

        [group.hand]
        joint = [60, 10]
        in = "arm"

        [[shape]]
        kind = "rect"
        size = [20, 10]
        at = [70, 20]
        in = "hand"
        """.utf8).write(to: castMember)
        let file = try SceneFile(contentsOf: castMember)
        let layout = try loadDrawing(castMember: castMember).layout(at: 0)
        XCTAssertEqual(Measuring.reading(of: "shape[0]", in: layout, file: file)?.x, 70)
        XCTAssertEqual(Measuring.reading(of: "shape[0]", in: layout, file: file)?.y, 20)
        let edit = try Placing.edit(.move(dx: 10, dy: 5), of: ["shape[0]"], in: layout, file: file).get()
        var moved = file
        try edit.make(&moved)
        XCTAssertEqual(moved.value(at: "shape[0].at") as? [Int], [80, 25])
        var typed = file
        try Measuring.set(.x, to: 90, of: "shape[0]", in: layout).make(&typed)
        XCTAssertEqual(typed.value(at: "shape[0].at") as? [Int], [90, 20])
    }
}
