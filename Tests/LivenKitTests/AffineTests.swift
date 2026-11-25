import XCTest
@testable import LivenKit

/// Skew, a two-number `scale` and `pivot`: the whole transform of a shape or a group, built by one placement that
/// drawing, clipping, traveling and anchoring all read.
final class AffineTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private func scene(_ text: String) throws -> Scene {
        try XCTUnwrap(try loadDrawing(text: "size = [400, 300]\n" + text, at: package.appendingPathComponent("Examples/hello.toml")) as? Scene)
    }

    /// A frame's pixels, read by the scene's points.
    private struct Picture {
        var data: [UInt8], width: Int, height: Int, scale: Int

        func at(_ x: Int, _ y: Int) -> [Int] {
            let i = ((y * scale) * width + x * scale) * 4
            return [Int(data[i]), Int(data[i + 1]), Int(data[i + 2])]
        }

        /// The leftmost and rightmost columns, in the scene's points, where a pixel differs from `ground`.
        func inkColumns(from ground: [Int]) -> (Int, Int)? {
            var lo: Int?, hi: Int?
            for x in 0..<(width / scale) {
                for y in 0..<(height / scale) where zip(at(x, y), ground).contains(where: { abs($0 - $1) > 40 }) {
                    lo = lo ?? x
                    hi = x
                    break
                }
            }
            return lo.flatMap { l in hi.map { (l, $0) } }
        }
    }

    private func picture(_ d: Scene, at t: Double = 0) throws -> Picture {
        let image = try d.image(at: t, panels: [])
        let w = image.width, h = image.height
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = try XCTUnwrap(CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        return Picture(data: data, width: w, height: h, scale: w / 400)
    }

    private func rect(_ keys: String) -> String {
        "\n[[shape]]\nkind = \"rect\"\nradius = 0\ncolor = \"#000000\"\nshadow = false\n\(keys)"
    }

    private let black = [0, 0, 0]

    private func message(_ text: String, line: UInt = #line) -> String {
        do {
            _ = try loadDrawing(text: "size = [400, 300]\n" + text, at: package.appendingPathComponent("Examples/hello.toml"))
            XCTFail("read without complaint", line: line)
            return ""
        } catch { return "\(error)" }
    }

    // MARK: The placement

    func testAPlainPoseIsPlacedByTranslateAndTurnAlone() {
        let p = Scene.Pose(x: 30, y: 40, w: 100, h: 50, tilt: 0)
        XCTAssertTrue(p.isPlain)
        XCTAssertEqual(Scene.placement(p, group: false), CGAffineTransform(translationX: 30, y: 40))
    }

    func testAQuarterTurnAboutTheBottomSwingsTheBoxAboutItsBottomEdge() {
        // A 100 by 50 box hung at its bottom middle, which `at` places at (200, 150), turned a quarter.
        let p = Scene.Pose(x: 200, y: 150, w: 100, h: 50, tilt: 90, px: 0, py: 25)
        XCTAssertFalse(p.isPlain)
        let m = Scene.placement(p, group: false)
        let pivot = CGPoint(x: 0, y: 25).applying(m), center = CGPoint.zero.applying(m)
        XCTAssertEqual(pivot.x, 200, accuracy: 1e-9)
        XCTAssertEqual(pivot.y, 150, accuracy: 1e-9)
        // The center was 25 above the pivot; a quarter turn clockwise (y down) puts it 25 to the right.
        XCTAssertEqual(center.x, 225, accuracy: 1e-9)
        XCTAssertEqual(center.y, 150, accuracy: 1e-9)
    }

    func testASkewOfFortyFiveLeansTheTopEdgeByHalfTheHeight() {
        let p = Scene.Pose(x: 0, y: 0, w: 100, h: 60, tilt: 0, skewX: 45)
        let q = CGPoint(x: 0, y: -30).applying(Scene.placement(p, group: false))
        XCTAssertEqual(q.x, -30, accuracy: 1e-9)
        XCTAssertEqual(q.y, -30, accuracy: 1e-9)
    }

    // MARK: Drawn

    func testASkewedRectIsAParallelogram() throws {
        let ground = try picture(try scene("")).at(5, 5)
        // A 200 by 100 box at (200, 150): its top edge leans left by 50·tan 20° ≈ 18 px, its bottom right.
        let plain = try picture(try scene(rect("at = [200, 150]\nsize = [200, 100]\n")))
        let skewed = try picture(try scene(rect("at = [200, 150]\nsize = [200, 100]\nskew = [20, 0]\n")))
        XCTAssertEqual(plain.at(88, 105), ground)
        XCTAssertEqual(skewed.at(88, 105), black)
        XCTAssertEqual(plain.at(110, 195), black)
        XCTAssertEqual(skewed.at(110, 195), ground)
    }

    func testAGroupScaledMinusOneAcrossMirrorsItsChildren() throws {
        let ground = try picture(try scene("")).at(5, 5)
        let child = rect("in = \"card\"\nat = [60, 0]\nsize = [40, 40]\n")
        let plain = try picture(try scene("[group.card]\nat = [200, 150]\n" + child))
        let mirrored = try picture(try scene("[group.card]\nat = [200, 150]\nscale = [-1, 1]\n" + child))
        XCTAssertEqual(plain.at(260, 150), black)
        XCTAssertEqual(plain.at(140, 150), ground)
        XCTAssertEqual(mirrored.at(140, 150), black)
        XCTAssertEqual(mirrored.at(260, 150), ground)
    }

    /// A group that stretches what is in it stretches an outline and not its line: the side of a box in a group
    /// scaled `[1, 0.5]` under a group scaled 2 is the 6 px it was written, as it is under the 2 alone.
    func testALineKeepsItsWidthInAGroupScaledUnevenly() throws {
        let box = "\n[[shape]]\nkind = \"rect\"\nradius = 0\ncolor = \"#ffffff\"\nstroke = \"#000000\"\nstroke_width = 6\njoin = \"miter\"\nshadow = false\nin = \"lid\"\nat = [0, 0]\n"
        let groups = "[group.outer]\nat = [200, 150]\nscale = 2\n[group.lid]\nin = \"outer\"\nat = [0, 0]\nscale = [1, 0.5]\n"
        let p = try picture(try scene(groups + box + "size = [100, 100]\n"))
        // The box is 200 by 100 in the frame, its left side at 100 and its top at 100.
        XCTAssertEqual(p.at(98, 150), black)
        XCTAssertEqual(p.at(101, 150), black)
        XCTAssertNotEqual(p.at(95, 150), black)
        XCTAssertNotEqual(p.at(105, 150), black)
        XCTAssertEqual(p.at(200, 98), black)
        XCTAssertEqual(p.at(200, 101), black)
        XCTAssertNotEqual(p.at(200, 95), black)
        XCTAssertNotEqual(p.at(200, 105), black)
        // A shape's own two-number scale still stretches its line: twice as wide across, and as written down,
        // which the group's 0.5 no longer halves.
        let own = try picture(try scene("end = 1\n[group.lid]\nat = [200, 150]\nscale = [1, 0.5]\n" + box + "size = [50, 100]\nframe = { scale = \"= [2, 1]\" }\n"))
        XCTAssertEqual(own.at(145, 150), black)
        XCTAssertEqual(own.at(154, 150), black)
        XCTAssertNotEqual(own.at(142, 150), black)
        XCTAssertEqual(own.at(200, 123), black)
        XCTAssertEqual(own.at(200, 126), black)
        XCTAssertNotEqual(own.at(200, 121), black)
    }

    func testTextInAGroupScaledTwiceAcrossIsTwiceAsWide() throws {
        let ground = try picture(try scene("")).at(5, 5)
        let text = "\n[[shape]]\nkind = \"text\"\ntext = \"hi\"\nin = \"label\"\nshadow = false\nat = [0, 0]\nsize = [60, 40]\n"
        let one = try XCTUnwrap(try picture(try scene("[group.label]\nat = [200, 150]\n" + text)).inkColumns(from: ground))
        let two = try XCTUnwrap(try picture(try scene("[group.label]\nat = [200, 150]\nscale = [2, 1]\n" + text)).inkColumns(from: ground))
        XCTAssertEqual(Double(two.1 - two.0 + 1) / Double(one.1 - one.0 + 1), 2, accuracy: 0.15)
        // About the group's origin: the line's middle stays where it was.
        XCTAssertEqual(Double(two.0 + two.1) / 2, Double(one.0 + one.1) / 2, accuracy: 2)
    }

    func testAMoveScaledMinusOneDownFlipsThroughNothingAtItsMiddle() throws {
        let ground = try picture(try scene("")).at(5, 5)
        let d = try scene("end = 3\n" + rect("at = [200, 150]\nsize = [100, 60]\nmove = { at = 1, dur = 1, scale = [1, -1] }\n"))
        XCTAssertEqual(try picture(d, at: 0.5).at(200, 150), black)
        XCTAssertEqual(try picture(d, at: 1.5).at(200, 150), ground)
        XCTAssertEqual(try picture(d, at: 2.5).at(200, 150), black)
        let p = try XCTUnwrap(d.pose(d.actors[0], 2.5)?.0)
        XCTAssertEqual(p.sx, 1)
        XCTAssertEqual(p.sy, -1)
        // A one-number scale keeps its meaning: the box itself, here half its size, and no true scale.
        let k = try scene("end = 3\n" + rect("at = [200, 150]\nsize = [100, 60]\nmove = { at = 1, dur = 1, scale = 0.5 }\n"))
        let q = try XCTUnwrap(k.pose(k.actors[0], 2.5)?.0)
        XCTAssertEqual([q.w, q.h, q.sx, q.sy], [50, 30, 1, 1])
    }

    func testAClipInASkewedGroupLeansWithTheShapeItClips() throws {
        let ground = try picture(try scene("")).at(5, 5)
        // The mask and the shape it clips are the same square in a group skewed 30°: if the clip's outline is
        // placed as the shape is drawn, the whole slanted square shows.
        let d = try scene("[group.tray]\nat = [200, 150]\nskew = [30, 0]\n"
            + rect("id = \"mask\"\nin = \"tray\"\nhide = true\nat = [0, 0]\nsize = [100, 100]\n")
            + rect("in = \"tray\"\nclip = \"mask\"\nat = [0, 0]\nsize = [100, 100]\n"))
        let p = try picture(d)
        XCTAssertEqual(p.at(135, 105), black)       // inside the slant, outside the upright square
        XCTAssertEqual(p.at(165, 195), ground)      // the other way about
        XCTAssertEqual(p.at(200, 150), black)
    }

    func testAMoveAlongATrackInAnUnevenlyScaledGroupStaysOnTheDrawnTrack() throws {
        let d = try scene("end = 3\n[group.rig]\nat = [200, 150]\nscale = [2, 0.5]\n"
            + "\n[[shape]]\nkind = \"path\"\nid = \"rail\"\nin = \"rig\"\nd = \"M 0 0 L 100 100\"\nbox = [100, 100]\nfill = false\nstroke = \"#00ff00\"\nat = [0, 0]\nsize = [100, 100]\nshadow = false\n"
            + rect("in = \"rig\"\nat = [-50, -50]\nsize = [4, 4]\nmove = { at = 1, dur = 1, along = \"rail\", ease = \"linear\" }\n"))
        let rail = try XCTUnwrap(d.frameOutline(0, 1.5)).path.copy(strokingWithWidth: 1, lineCap: .round, lineJoin: .round, miterLimit: 1)
        for t in [1.25, 1.5, 1.75] {
            let p = try XCTUnwrap(d.framePose(d.actors[1], t)?.0)
            XCTAssertTrue(rail.contains(CGPoint(x: p.x, y: p.y)), "off the rail at \(t): \(p.x), \(p.y)")
        }
        // Half way along a diagonal 200 across and 50 down, from (100, 125) to (300, 175).
        let mid = try XCTUnwrap(d.framePose(d.actors[1], 1.5)?.0)
        XCTAssertEqual(mid.x, 200, accuracy: 0.5)
        XCTAssertEqual(mid.y, 150, accuracy: 0.5)
    }

    func testOnAPivotedShapesBoxLandsOnTheBoxsCenter() throws {
        // The sign's `at` is its top middle, so its box's center is 40 below it.
        let d = try scene(rect("id = \"sign\"\nat = [200, 100]\nsize = [120, 80]\npivot = \"top\"\n")
            + rect("on = \"sign\"\nsize = [10, 10]\n"))
        let p = try XCTUnwrap(d.framePose(d.actors[1], 0)?.0)
        XCTAssertEqual(p.x, 200, accuracy: 1e-9)
        XCTAssertEqual(p.y, 140, accuracy: 1e-9)
    }

    func testCornerBesidePivotKeepsTheBoxWhereCornerPutsIt() throws {
        let d = try scene(rect("corner = [100, 100]\nsize = [120, 80]\npivot = \"bottom-right\"\n"))
        let a = d.actors[0]
        XCTAssertEqual([a.x, a.y], [220, 180])
        let m = try XCTUnwrap(d.pose(a, 0)?.0).frameMatrix(group: false)
        let topLeft = CGPoint(x: -60, y: -40).applying(m)
        XCTAssertEqual([topLeft.x, topLeft.y], [100, 100])
    }

    func testATuckFromASkewLandsUnskewedOnItsCell() throws {
        let d = try scene("end = 3\n" + rect("at = [100, 100]\nsize = [60, 40]\nskew = [10, 0]\ntilt = 15\ntuck = { at = 1, dur = 1, cell = [200, 150, 80, 60], fit = \"rect\" }\n"))
        let p = try XCTUnwrap(d.pose(d.actors[0], 1.999)?.0)
        XCTAssertEqual(p.skewX, 0, accuracy: 1e-3)
        XCTAssertEqual(p.tilt, 0, accuracy: 1e-3)
        XCTAssertEqual(p.x, 240, accuracy: 1e-3)
        XCTAssertEqual(p.y, 180, accuracy: 1e-3)
        XCTAssertEqual(p.w, 80, accuracy: 1e-3)
        XCTAssertEqual(p.h, 60, accuracy: 1e-3)
    }

    func testAMovesSkewIsATargetThatHolds() throws {
        let d = try scene("end = 5\n" + rect("at = [200, 150]\nsize = [60, 40]\nmove = [{ at = 1, dur = 1, skew = [20, -10] }, { at = 3, dur = 1, to = [210, 150] }]\n"))
        let mid = try XCTUnwrap(d.pose(d.actors[0], 1.5)?.0), held = try XCTUnwrap(d.pose(d.actors[0], 4.5)?.0)
        XCTAssertEqual(mid.skewX, 10, accuracy: 1e-9)
        XCTAssertEqual([held.skewX, held.skewY], [20, -10])
    }

    // MARK: The layout and the guides

    func testASkewedShapesOutlineHasItsSlantedCornersAndAPlainOneNoMatrix() throws {
        let d = try scene(rect("at = [200, 150]\nsize = [200, 100]\nskew = [45, 0]\n") + rect("at = [50, 50]\nsize = [20, 20]\n"))
        let l = d.layout(at: 0)
        let skewed = try XCTUnwrap(l.items[0].outline), plain = try XCTUnwrap(l.items[1].outline)
        XCTAssertNil(plain.affine)
        XCTAssertNotNil(skewed.affine)
        // The top edge leans left by half the height, the bottom right.
        let c = skewed.corners
        XCTAssertEqual(c[0].x, 50, accuracy: 1e-9); XCTAssertEqual(c[0].y, 100, accuracy: 1e-9)
        XCTAssertEqual(c[2].x, 350, accuracy: 1e-9); XCTAssertEqual(c[2].y, 200, accuracy: 1e-9)
        XCTAssertTrue(skewed.contains(x: 60, y: 105))
        XCTAssertFalse(skewed.contains(x: 110, y: 195))
    }

    func testAPivotedShapesOutlineIsItsBoxAndItsRestIsTheBoxsCenter() throws {
        let d = try scene(rect("at = [200, 200]\nsize = [100, 60]\npivot = \"bottom\"\n"))
        let o = try XCTUnwrap(d.layout(at: 0).items[0].outline)
        XCTAssertEqual([o.x, o.y], [200, 170])
        XCTAssertEqual(o.pivotInFrame.x, 200, accuracy: 1e-9)
        XCTAssertEqual(o.pivotInFrame.y, 200, accuracy: 1e-9)
        let rest = try XCTUnwrap(d.rest(at: "shape[0]"))
        XCTAssertEqual([rest.x, rest.y], [200, 170])
    }

    func testASkewedPathsGuidesStandWhereItIsDrawn() throws {
        let d = try scene("\n[[shape]]\nkind = \"path\"\nd = \"M 0 0 L 100 0 L 100 100\"\nbox = [100, 100]\nfill = false\nstroke = \"#000000\"\nat = [200, 150]\nsize = [100, 100]\nskew = [30, 0]\n")
        let place = try XCTUnwrap(d.pathPlace("shape[0]", at: 0))
        let first = CGPoint.zero.applying(place.transform), corner = try XCTUnwrap(d.layout(at: 0).items[0].outline).corners[0]
        XCTAssertEqual(Double(first.x), corner.x, accuracy: 1e-9)
        XCTAssertEqual(Double(first.y), corner.y, accuracy: 1e-9)
    }

    // MARK: Refusals

    func testTheAffineRefusals() {
        let skew = "is [x, y] in degrees, each between -90 and 90"
        XCTAssertTrue(message(rect("at = [0, 0]\nsize = [10, 10]\nskew = [90, 0]\n")).contains("skew` \(skew)"))
        XCTAssertTrue(message(rect("at = [0, 0]\nsize = [10, 10]\nskew = 10\n")).contains("skew` \(skew)"))
        XCTAssertTrue(message("[group.g]\nat = [0, 0]\nskew = [0, -95]\n").contains("group.g.skew` \(skew)"))
        XCTAssertTrue(message(rect("at = [0, 0]\nsize = [10, 10]\nmove = { at = 1, skew = [1, 2, 3] }\n")).contains("move.skew` \(skew)"))

        let flip = "a flip is two numbers: `scale = [-1, 1]`"
        XCTAssertTrue(message(rect("at = [0, 0]\nsize = [10, 10]\nmove = { at = 1, scale = -1 }\n")).contains(flip))
        XCTAssertTrue(message(rect("at = [0, 0]\nsize = [10, 10]\nappear = { at = 1, scale = -0.5 }\n")).contains(flip))
        XCTAssertNoThrow(try scene("[group.g]\nat = [0, 0]\nscale = -1\n"))

        let names = "is one of center, top-left, top, top-right, left, right, bottom-left, bottom, bottom-right, or [dx, dy]"
        XCTAssertTrue(message(rect("at = [0, 0]\nsize = [10, 10]\npivot = \"middle\"\n")).contains("pivot` \(names)"))
        XCTAssertTrue(message(rect("at = [0, 0]\nsize = [10, 10]\npivot = [1]\n")).contains("pivot` \(names)"))
        XCTAssertTrue(message("[group.g]\nat = [0, 0]\npivot = \"top\"\n").contains("a group turns about its origin; `pivot` is for a shape"))

        let op = rect("id = \"a\"\nat = [0, 0]\nsize = [10, 10]\n") + rect("id = \"b\"\nat = [5, 0]\nsize = [10, 10]\n")
        for key in ["skew = [5, 0]", "pivot = \"top\""] {
            let m = message(op + "\n[[shape]]\nkind = \"path\"\nop = \"union\"\nof = [\"a\", \"b\"]\n\(key)\n")
            XCTAssertTrue(m.contains("a path built by `op` stands where its operands do, so it takes no `\(key.prefix { $0 != " " })`"), m)
        }
    }
}
