import CoreGraphics
import Foundation
@testable import LivenEngine
import Metal
import XCTest

/// The painter in depth: plans built by hand and read at fixed pixels, through the engine's own API.
final class PainterInDepthTests: XCTestCase {
    /// The rows, the frame and the line are laid out as the shaders read them, so a field the shader reads at an
    /// offset is the one Swift wrote there.
    func testTheLayoutsAreTheShadersOwn() {
        XCTAssertEqual(MemoryLayout<PaintSlot>.stride, 160)
        XCTAssertEqual(MemoryLayout<PaintSlot>.offset(of: \.place), 0)
        XCTAssertEqual(MemoryLayout<PaintSlot>.offset(of: \.color), 64)
        XCTAssertEqual(MemoryLayout<PaintSlot>.offset(of: \.clip), 80)
        XCTAssertEqual(MemoryLayout<PaintSlot>.offset(of: \.offset), 96)
        XCTAssertEqual(MemoryLayout<PaintSlot>.offset(of: \.g0), 104)
        XCTAssertEqual(MemoryLayout<PaintSlot>.offset(of: \.g1), 112)
        XCTAssertEqual(MemoryLayout<PaintSlot>.offset(of: \.clipAt), 120)
        XCTAssertEqual(MemoryLayout<PaintSlot>.offset(of: \.spare), 128)
        XCTAssertEqual(MemoryLayout<PaintSlot>.offset(of: \.kind), 136)
        XCTAssertEqual(MemoryLayout<PaintSlot>.offset(of: \.ramp), 140)
        XCTAssertEqual(MemoryLayout<PaintSlot>.offset(of: \.flags), 144)
        XCTAssertEqual(MemoryLayout<PaintSlot>.offset(of: \.lineDelta), 148)
        XCTAssertEqual(MemoryLayout<PaintSlot>.offset(of: \.lineScale), 152)

        XCTAssertEqual(MemoryLayout<PaintFrame>.stride, 112)
        XCTAssertEqual(MemoryLayout<PaintFrame>.offset(of: \.world), 0)
        XCTAssertEqual(MemoryLayout<PaintFrame>.offset(of: \.size), 64)
        XCTAssertEqual(MemoryLayout<PaintFrame>.offset(of: \.by), 72)
        XCTAssertEqual(MemoryLayout<PaintFrame>.offset(of: \.focal), 76)
        XCTAssertEqual(MemoryLayout<PaintFrame>.offset(of: \.deep), 80)
        XCTAssertEqual(MemoryLayout<PaintFrame>.offset(of: \.eye), 96)

        XCTAssertEqual(MemoryLayout<PaintLine>.stride, 24)
        XCTAssertEqual(MemoryLayout<PaintLine>.offset(of: \.along), 8)
        XCTAssertEqual(MemoryLayout<PaintLine>.offset(of: \.offset), 16)
    }

    /// A flat picture is the same bytes whether or not the painter has painted a deep one meanwhile: nothing of a
    /// camera, a depth buffer or a line row is left behind for a flat plan to read.
    func testAFlatPlanIsUnchangedByADeepOne() throws {
        try XCTSkipIf(MTLCreateSystemDefaultDevice() == nil, "no Metal device")
        let path = CGPath(ellipseIn: CGRect(x: 40, y: 50, width: 120, height: 90), transform: nil)
        let flat = FramePlan(width: 200, height: 200, pixels: (200, 200), items: [
            FramePlan.Item(source: .shape(0), ops: [.fill(path, rule: .winding, ink: .color(green), box: CGSize(width: 120, height: 90))], route: .direct),
        ])
        func flatBytes() throws -> Data {
            var record = PaintTiming.Picture()
            let image = try MetalPainter.shared.paint(flat, store: PaintStore(), timing: &record)
            return try XCTUnwrap(image.dataProvider?.data) as Data
        }
        let before = try flatBytes()
        var record = PaintTiming.Picture()
        _ = try MetalPainter.shared.paint(plan(keptThings()), store: PaintStore(), timing: &record)
        XCTAssertEqual(try flatBytes(), before)
    }

    // MARK: Seen through a camera

    /// The camera the tests see by: 300 in front of the origin, looking at it, through a field of 60°.
    let camera = Camera(eye: Point3(0, 0, 300), target: Point3(0, 0, 0), lens: .perspective(fieldOfView: .pi / 3), near: 1, far: 1000)

    /// A 200 by 200 picture of the world, its items standing in the world itself.
    func plan(_ items: [FramePlan.Item], camera: Camera? = nil) -> FramePlan {
        FramePlan(width: 200, height: 200, pixels: (200, 200), items: items, camera: camera ?? self.camera, space: .identity)
    }

    /// Where the picture shows a point of the world, in its pixels, worked out from the camera and the viewport as
    /// the shader is told them.
    func projected(_ p: Point3, by camera: Camera? = nil) -> CGPoint {
        let h = (camera ?? self.camera).clip(aspect: 1).homogeneous(p)
        return CGPoint(x: 100 * (h.x / h.w + 1), y: 100 * (1 - h.y / h.w))
    }

    /// The plan's picture as bytes, RGBA.
    func paint(_ plan: FramePlan) throws -> (_ x: Int, _ y: Int) -> [Int] {
        try XCTSkipIf(MTLCreateSystemDefaultDevice() == nil, "no Metal device")
        var record = PaintTiming.Picture()
        let image = try MetalPainter.shared.paint(plan, store: PaintStore(), timing: &record)
        let data = try XCTUnwrap(image.dataProvider?.data) as Data
        let row = image.bytesPerRow
        return { x, y in (0 ..< 4).map { Int(data[y * row + x * 4 + $0]) } }
    }

    /// How much of row `y` is covered, in pixels: its alpha summed.
    func covered(_ at: (Int, Int) -> [Int], row y: Int) -> Double {
        (0 ..< 200).reduce(0) { $0 + Double(at($1, y)[3]) / 255 }
    }

    func square(_ side: Double, _ color: CGColor, at place: Transform3) -> FramePlan.Item {
        let path = CGPath(rect: CGRect(x: -side / 2, y: -side / 2, width: side, height: side), transform: nil)
        return FramePlan.Item(source: .shape(0), place: place, ops: [.fill(path, rule: .winding, ink: .color(color), box: CGSize(width: side, height: side))], route: .direct)
    }

    let red = CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1), blue = CGColor(srgbRed: 0, green: 0, blue: 1, alpha: 1)
    let green = CGColor(srgbRed: 0, green: 1, blue: 0, alpha: 1), white = CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)

    /// Whether a pixel is wholly the color whose channel is `channel`: 0 red, 1 green, 2 blue.
    func assertShows(_ got: [Int], _ channel: Int, _ what: String, file: StaticString = #filePath, line: UInt = #line) {
        for c in 0 ..< 3 where abs(got[c] - (c == channel ? 255 : 0)) > 2 {
            XCTFail("\(what) is \(got)", file: file, line: line)
            return
        }
    }

    /// A pixel's place on the picture as the reader takes it.
    func pixel(_ p: CGPoint) -> (Int, Int) { (Int(p.x), Int(p.y)) }
    /// A plane turned back from the viewer by 60° about x: its top recedes and its bottom comes forward.
    let canted = Transform3.turn(.x(-.pi / 3))

    /// Where the screen segment from `a` to `b` crosses the middle of pixel row `y`.
    func crossing(_ a: CGPoint, _ b: CGPoint, row y: Int) -> Double {
        let t = (Double(y) + 0.5 - a.y) / (b.y - a.y)
        return a.x + (b.x - a.x) * t
    }

    /// A plane turned from the viewer narrows toward its vanishing point: each row it covers is as wide as its
    /// projected corners say, and lines ruled across it stand where they project.
    func testACantedPlaneNarrowsTowardItsVanishingPoint() throws {
        var items = [square(200, red, at: canted)]
        // Lines ruled down the plane, cut in their plane.
        for x in [-50.0, 0, 50] {
            let path = CGMutablePath()
            path.move(to: CGPoint(x: x, y: -100))
            path.addLine(to: CGPoint(x: x, y: 100))
            let style = StrokeStyle(width: 2, narrows: true)
            items.append(FramePlan.Item(source: .shape(1), place: canted, ops: [.stroke(path, style, ink: .color(blue), box: CGSize(width: 2, height: 200), lineSpace: nil)], route: .direct))
        }
        let at = try paint(plan(items))
        func corner(_ x: Double, _ y: Double) -> CGPoint { projected(canted.moved(Point3(x, y, 0))) }
        let nearLeft = corner(-100, -100), nearRight = corner(100, -100), farLeft = corner(-100, 100), farRight = corner(100, 100)
        XCTAssertGreaterThan(nearRight.x - nearLeft.x, farRight.x - farLeft.x + 20, "the near edge is the wider")
        for y in [Int(nearLeft.y) - 2, Int(farLeft.y) + 2] {
            let want = crossing(nearRight, farRight, row: y) - crossing(nearLeft, farLeft, row: y)
            XCTAssertEqual(covered(at, row: y), want, accuracy: 2, "row \(y)")
            for x in [-50.0, 0, 50] {
                let line = crossing(corner(x, -100), corner(x, 100), row: y)
                // The line's middle on the row: the blue in it, weighed.
                var weight = 0.0, sum = 0.0
                for px in Int(line) - 6 ... Int(line) + 6 {
                    let b = Double(at(px, y)[2]) / 255
                    weight += b
                    sum += b * (Double(px) + 0.5)
                }
                XCTAssertGreaterThan(weight, 0, "the line at \(x) shows on row \(y)")
                XCTAssertEqual(sum / weight, line, accuracy: 1.5, "the line at \(x) on row \(y)")
            }
        }
    }

    /// A line keeps its width on the picture however its plane is turned, and its length is foreshortened as its
    /// plane is; a line that `narrows` is cut in its plane and narrows with it.
    func testAStrokeKeepsItsWidthAsItsPlaneCants() throws {
        let flatOn = Camera(eye: Point3(0, 0, 300), target: Point3(0, 0, 0), lens: .orthographic(height: 200), near: 1, far: 1000)
        func line(_ from: CGPoint, _ to: CGPoint, narrows: Bool) -> FramePlan.Item {
            let path = CGMutablePath()
            path.move(to: from)
            path.addLine(to: to)
            let style = StrokeStyle(width: 6, cap: .butt, narrows: narrows)
            return FramePlan.Item(source: .shape(0), place: canted, ops: [.stroke(path, style, ink: .color(red), box: CGSize(width: 160, height: 160), lineSpace: nil)], route: .direct)
        }
        // How much of the column or row through the picture's middle the line covers, in pixels.
        func spans(_ item: FramePlan.Item) throws -> (down: Double, across: Double) {
            let at = try paint(plan([item], camera: flatOn))
            let down = (0 ..< 200).reduce(0.0) { $0 + Double(at(100, $1)[3]) / 255 }
            return (down, covered(at, row: 100))
        }
        let across = try spans(line(CGPoint(x: -80, y: 0), CGPoint(x: 80, y: 0), narrows: false))
        XCTAssertEqual(across.down, 6, accuracy: 1, "a line across the cant keeps its width")
        XCTAssertEqual(across.across, 160, accuracy: 1, "and its length")
        let down = try spans(line(CGPoint(x: 0, y: -80), CGPoint(x: 0, y: 80), narrows: false))
        XCTAssertEqual(down.across, 6, accuracy: 1, "a line down the cant keeps its width")
        XCTAssertEqual(down.down, 80, accuracy: 1, "and is foreshortened along it")

        let narrowAcross = try spans(line(CGPoint(x: -80, y: 0), CGPoint(x: 80, y: 0), narrows: true))
        XCTAssertEqual(narrowAcross.down, 3, accuracy: 1, "a line across the cant that narrows is foreshortened across")
        let narrowDown = try spans(line(CGPoint(x: 0, y: -80), CGPoint(x: 0, y: 80), narrows: true))
        XCTAssertEqual(narrowDown.across, 6, accuracy: 1, "a line down the cant that narrows keeps the width across it")
    }

    /// A floor 50 below the eye that runs from far in front of it to behind it, crossing the eye's plane, and a line
    /// down its middle widened on the picture: both are cut where they pass the eye, so the floor fills each row
    /// below the horizon as wide as it stands there and nothing shows above it, and the line keeps its width as a
    /// thing at its depth, `6 · focal / depth`, row by row down to the picture's foot.
    func testAFillAndAScreenStrokeThatCrossTheEyesPlane() throws {
        let floor = Transform3.move(Direction3(0, -50, 0)) * .turn(.x(-.pi / 2))
        // Its own y runs from 500 behind the eye's 300 to 500 in front of the origin.
        XCTAssertEqual(floor.moved(Point3(0, -500, 0)).z, 500, accuracy: 1e-9)
        XCTAssertEqual(floor.moved(Point3(0, 500, 0)).z, -500, accuracy: 1e-9)
        let rect = CGPath(rect: CGRect(x: -200, y: -500, width: 400, height: 1000), transform: nil)
        var fill = FramePlan.Item(source: .shape(0), place: floor, ops: [.fill(rect, rule: .winding, ink: .color(blue), box: CGSize(width: 400, height: 1000))], route: .direct)
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 0, y: -500))
        path.addLine(to: CGPoint(x: 0, y: 500))
        var line = FramePlan.Item(source: .shape(1), place: floor, ops: [.stroke(path, StrokeStyle(width: 6), ink: .color(red), box: CGSize(width: 6, height: 1000), lineSpace: nil)], route: .direct)
        // The line is drawn on the floor: one plane, in their written order.
        fill.plane = 1
        line.plane = 1
        let focal = plan([]).focal
        // The depth the floor stands at under the middle of row y.
        func depth(_ y: Int) -> Double { 50 * focal / (Double(y) + 0.5 - 100) }

        let floorOnly = try paint(plan([fill]))
        let lineOnly = try paint(plan([line]))
        for (at, what) in [(floorOnly, "the floor"), (lineOnly, "the line")] {
            let above = (0 ..< 98).reduce(0.0) { $0 + covered(at, row: $1) }
            XCTAssertEqual(above, 0, "\(what) shows nothing above the horizon")
        }
        for y in [112, 125, 150, 199] {
            let d = depth(y)
            XCTAssertLessThan(d, 800, "row \(y) is over the floor")
            XCTAssertEqual(covered(floorOnly, row: y), min(400 * focal / d, 200), accuracy: 2, "the floor's row \(y), \(Int(d)) away")
            XCTAssertEqual(covered(lineOnly, row: y), 6 * focal / d, accuracy: 1, "the line's row \(y), \(Int(d)) away")
            if y >= 125 { assertShows(lineOnly(100, y), 0, "the line's middle on row \(y)") }
        }
        // Together, the line over the floor down to the foot.
        let both = try paint(plan([fill, line]))
        assertShows(both(100, 199), 0, "the line at the picture's foot")
        assertShows(both(60, 199), 2, "the floor beside it")
        assertShows(both(100, 50), 3, "the sky")
    }

    /// Planes of their own that lie on one another face on to the camera keep their listed order, a faded one as
    /// well as an opaque one: a faded square listed under an opaque one is not lifted over it for fading.
    func testPlanesOnOneAnotherKeepTheirOrder() throws {
        var faded = square(40, red, at: .move(Direction3(-10, 0, 0)))
        faded.opacity = 0.5
        let solid = square(40, blue, at: .move(Direction3(10, 0, 0)))
        let fadedOver = square(40, green, at: .move(Direction3(-10, 0, 0)))
        var over = fadedOver
        over.opacity = 0.5
        let keys = plan([faded, solid]).keyedGroups(world: plan([]).world) { ($0.place, FramePlan.reach(of: $0.ops)) }
        XCTAssertEqual(keys.map(\.key), [keys[0].key, keys[0].key], "both at one depth exactly")
        let under = try paint(plan([faded, solid]))
        assertShows(under(100, 100), 2, "the opaque square over the faded one listed before it")
        let above = try paint(plan([solid, over]))
        let mixed = above(100, 100)
        XCTAssertEqual(mixed[1], 128, accuracy: 4, "the faded square over the opaque one listed before it: \(mixed)")
        XCTAssertEqual(mixed[2], 127, accuracy: 4, "the faded square over the opaque one listed before it: \(mixed)")
    }

    /// A wall that holds the whole picture hides what stands behind it, and what lies on it listed before it, so
    /// neither is painted at all, as a flat picture paints nothing under its ground; what stands in front of it is.
    /// A wall that holds less hides nothing from the painter, which settles it by depth.
    func testWhatAWallHidesIsNotPainted() throws {
        try XCTSkipIf(MTLCreateSystemDefaultDevice() == nil, "no Metal device")
        func painted(_ items: [FramePlan.Item]) throws -> (at: (Int, Int) -> [Int], direct: Int) {
            var record = PaintTiming.Picture()
            let image = try MetalPainter.shared.paint(plan(items), store: PaintStore(), timing: &record)
            let data = try XCTUnwrap(image.dataProvider?.data) as Data
            let row = image.bytesPerRow
            return ({ x, y in (0 ..< 4).map { Int(data[y * row + x * 4 + $0]) } }, record.direct)
        }
        var wall = square(600, blue, at: .move(Direction3(0, 0, -100)))
        wall.plane = 1
        var onWall = square(40, white, at: .move(Direction3(60, 0, -100)))
        onWall.plane = 1
        let behind = square(40, red, at: .move(Direction3(0, 0, -200)))
        let before = square(40, green, at: .move(Direction3(0, 0, 50)))
        XCTAssertNotNil(plan([]).cover(CGRect(x: -300, y: -300, width: 600, height: 600), at: wall.place), "the wall holds the picture")

        let whole = try painted([behind, onWall, wall, before])
        XCTAssertEqual(whole.direct, 2, "the wall and what stands before it, and nothing it hides")
        assertShows(whole.at(100, 100), 1, "what stands before the wall")
        let side = pixel(projected(Point3(60, 0, -100)))
        assertShows(whole.at(side.0, side.1), 2, "the wall over what lay on it before it")
        assertShows(whole.at(5, 5), 2, "the wall at the picture's corner")

        // A wall of 300 holds only the middle of the picture: everything is painted, settled by depth.
        var small = square(300, blue, at: .move(Direction3(0, 0, -100)))
        small.plane = 1
        XCTAssertNil(plan([]).cover(CGRect(x: -150, y: -150, width: 300, height: 300), at: small.place))
        let behindWide = square(1000, red, at: .move(Direction3(0, 0, -200)))
        let part = try painted([behindWide, small, before])
        XCTAssertEqual(part.direct, 3)
        assertShows(part.at(5, 5), 0, "what stands behind shows past the small wall's edge")
        assertShows(part.at(100, 60), 2, "the small wall")
        assertShows(part.at(100, 100), 1, "what stands before it")
    }

    /// A wall that would hold the whole picture but comes nearer the eye than the camera's near plane is cut away
    /// there by the clipper, so it hides nothing: what stands behind it shows through where it is cut.
    func testAWallCutByTheNearPlaneHidesNothing() throws {
        let close = Camera(eye: Point3(0, 0, 300), target: Point3(0, 0, 0), lens: .perspective(fieldOfView: .pi / 3), near: 350, far: 2000)
        // Turned so its right edge comes to 100 from the eye, its left recedes to 700.
        let place = Transform3.move(Direction3(0, 0, -100)) * .turn(.y(-.pi / 6))
        var wall = square(1200, blue, at: place)
        wall.ops = [.fill(CGPath(rect: CGRect(x: -600, y: -1000, width: 1200, height: 2000), transform: nil), rule: .winding, ink: .color(blue), box: CGSize(width: 1200, height: 2000))]
        let p = plan([wall], camera: close)
        XCTAssertNil(p.cover(CGRect(x: -600, y: -1000, width: 1200, height: 2000), at: place), "a wall the near plane cuts holds no picture")
        // Behind the wall's cut right side, beyond the near plane.
        let behind = square(200, red, at: .move(Direction3(230, 0, -200)))
        let at = try paint(plan([behind, wall], camera: close))
        let seen = pixel(projected(Point3(230, 0, -200), by: close))
        assertShows(at(seen.0, seen.1), 0, "what stands behind where the wall is cut")
        assertShows(at(20, 100), 2, "the wall where it is not cut")
    }

    /// A thing farther off is drawn the smaller as perspective says: 40 units across at a distance d is
    /// 40 · focal / d pixels.
    func testNearAndFarAreDrawnAtTheirSizes() throws {
        let focal = 100 / tan(Double.pi / 6)
        XCTAssertEqual(plan([]).focal, focal, accuracy: 1e-9)
        for (place, distance) in [(Transform3.move(Direction3(-10, 0, 0)), 300.0), (Transform3.move(Direction3(10, 0, -200)), 500.0)] {
            let at = try paint(plan([square(40, red, at: place)]))
            let middle = projected(place.moved(Point3(0, 0, 0)))
            XCTAssertEqual(covered(at, row: Int(middle.y)), 40 * focal / distance, accuracy: 1, "at \(distance)")
        }
        // Where the two overlap the nearer shows, whichever is listed last.
        let near = square(40, red, at: .move(Direction3(-10, 0, 0))), far = square(40, blue, at: .move(Direction3(10, 0, -200)))
        for items in [[near, far], [far, near]] {
            let at = try paint(plan(items))
            assertShows(at(100, 100), 0, "where both stand")
            assertShows(at(108, 100), 2, "where the far one alone stands")
        }
    }

    /// Two cards that pass through one another, each a plane of its own: each shows where it is the nearer, in
    /// either listing order, which no order alone could draw.
    func testTwoSolidsThatCrossEachShowWhereNearer() throws {
        let card = { (color: CGColor, angle: Double) in self.square(100, color, at: .turn(.y(angle))) }
        let a = card(red, .pi / 6), b = card(blue, -.pi / 6)
        for items in [[a, b], [b, a]] {
            let at = try paint(plan(items))
            assertShows(at(80, 100), 0, "left of the middle")
            assertShows(at(120, 100), 2, "right of the middle")
        }
    }

    /// Things on one plane keep their listed order, every time, though a nearer thing in front of them is
    /// settled by depth: the plane's marks write their depth only once the plane is painted.
    func testThingsOnOnePlaneKeepTheirOrder() throws {
        func onPlane(_ color: CGColor, _ x: Double) -> FramePlan.Item {
            var item = square(60, color, at: canted * .move(Direction3(x, 0, 0)))
            item.plane = 1
            return item
        }
        // Nearer, and off to the side of the plane, so the plane is painted first and its depth written.
        let aside = square(20, white, at: .move(Direction3(70, 70, 50)))
        let items = [onPlane(red, -20), onPlane(green, 0), onPlane(blue, 20), aside]
        XCTAssertEqual(plan(items).groups(world: plan(items).world), [[0, 1, 2], [3]])
        let all = pixel(projected(canted.moved(Point3(0, 0, 0)))), two = pixel(projected(canted.moved(Point3(-20, 0, 0))))
        for run in 0 ..< 10 {
            let at = try paint(plan(items))
            assertShows(at(all.0, all.1), 2, "where all three stand, run \(run)")
            assertShows(at(two.0, two.1), 1, "where red and green stand, run \(run)")
            let corner = pixel(projected(Point3(70, 70, 50)))
            XCTAssertEqual(at(corner.0, corner.1).prefix(3), [255, 255, 255], "the nearer square, run \(run)")
        }
    }

    /// A floor that runs back from the viewer, and a sprite standing upright just in front of it far down it: the
    /// sprite is farther than the floor's mean depth, so by the planes' order alone it would be painted first.
    func floorAndSprite(_ sprite: (FramePlan.Item) -> FramePlan.Item) -> (items: [FramePlan.Item], at: Point3) {
        let floor = square(400, blue, at: canted)
        // The floor's own point 100 up it, which stands 50 up and 86.6 back; the sprite stands on it, a little before it.
        let foot = canted.moved(Point3(0, 100, 0))
        let at = Point3(foot.x, foot.y + 20, foot.z + 1)
        return ([floor, sprite(square(40, red, at: .move(Direction3(at.x, at.y, at.z))))], at)
    }

    /// A sprite fading in far down a floor shows over the floor at every opacity, not only once it is opaque:
    /// what is not opaque is painted after everything opaque, and is set against the floor's depth.
    func testAFadedSpriteFarDownAFloorShowsOverIt() throws {
        for opacity in [1, 0.75, 0.5, 0.25] {
            let (items, at) = floorAndSprite { var s = $0; s.opacity = opacity; return s }
            let p = plan(items)
            XCTAssertEqual(p.groups(world: p.world), [[1], [0]], "the sprite is the farther of the two by the mean")
            let (x, y) = pixel(projected(at))
            let got = try paint(p)(x, y)
            XCTAssertEqual(Double(got[0]), 255 * opacity, accuracy: 4, "the sprite's red at opacity \(opacity): \(got)")
            XCTAssertEqual(Double(got[2]), 255 * (1 - opacity), accuracy: 4, "the floor's blue under it at opacity \(opacity): \(got)")
            XCTAssertEqual(got[3], 255, "opaque, at opacity \(opacity)")
        }
    }

    /// A sprite casting a hard shadow far down a floor is ordered after the floor: the sprite shows where it stands
    /// and its shadow, which writes no depth, shows on the floor beside it rather than under it.
    func testAHardShadowFarDownAFloorShowsOnIt() throws {
        let (items, at) = floorAndSprite { var s = $0; s.shadow = PaintShadow(dx: 30, dy: 0, blur: 0, color: SIMD4(0, 1, 0, 1)); return s }
        let at2 = try paint(plan(items))
        let (x, y) = pixel(projected(at))
        assertShows(at2(x, y), 0, "the sprite")
        assertShows(at2(x + 30, y), 1, "its shadow, beside it on the floor")
        assertShows(at2(x - 30, y), 2, "the floor on its other side")
    }

    /// A sprite flattened in a layer far down a floor shows over the floor, at an opacity of 1 and faded: the
    /// layer stands on its own plane, in front of the floor behind it.
    func testALayeredSpriteFarDownAFloorShowsOverIt() throws {
        for opacity in [1, 0.5] {
            let (items, at) = floorAndSprite { var s = $0; s.route = .layered; s.opacity = opacity; return s }
            let (x, y) = pixel(projected(at))
            let got = try paint(plan(items))(x, y)
            XCTAssertEqual(Double(got[0]), 255 * opacity, accuracy: 4, "the sprite's red at opacity \(opacity): \(got)")
            XCTAssertEqual(Double(got[2]), 255 * (1 - opacity), accuracy: 4, "the floor's blue under it at opacity \(opacity): \(got)")
        }
    }

    /// `thing`, a red square on a plane turned back, crossed by an upright blue card through its middle, painted in
    /// either listing order: above the middle the card is nearer and shows, below it the turned plane does. A
    /// layer that stood at one depth, its nearest corner's, would show whole in front of the card.
    func assertCrossedByACard(_ thing: FramePlan.Item, _ what: String, file: StaticString = #filePath, line: UInt = #line) throws {
        let card = square(100, blue, at: .identity)
        let above = pixel(projected(Point3(0, 30, 0))), below = pixel(projected(Point3(0, -30, 0)))
        for items in [[thing, card], [card, thing]] {
            let at = try paint(plan(items))
            assertShows(at(above.0, above.1), 2, "\(what): the card above the middle", file: file, line: line)
            assertShows(at(below.0, below.1), 0, "\(what): the turned plane below the middle", file: file, line: line)
        }
    }

    /// A thing flattened in a layer on a plane turned back stands on that plane at every pixel.
    func testALayerOnACantedPlaneIsCrossedByACard() throws {
        var thing = square(200, red, at: canted)
        thing.route = .layered
        try assertCrossedByACard(thing, "a layer")
    }

    /// A soft shadow stands where what casts it stands, on its plane, and is hidden where the card is nearer.
    func testASoftShadowOnACantedPlaneIsCrossedByACard() throws {
        var thing = square(200, red, at: canted)
        thing.route = .layered
        thing.shadow = PaintShadow(dx: 0, dy: 0, blur: 3, color: SIMD4(0, 1, 0, 1))
        try assertCrossedByACard(thing, "a soft shadow's layer")
    }

    /// A picture flattened on a plane turned back stands on that plane at every pixel.
    func testAPictureOnACantedPlaneIsCrossedByACard() throws {
        let context = try XCTUnwrap(CGContext(data: nil, width: 8, height: 8, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(red)
        context.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
        let image = try XCTUnwrap(context.makeImage())
        let thing = FramePlan.Item(source: .shape(0), place: canted, ops: [.image(image, in: CGRect(x: -100, y: -100, width: 200, height: 200), tint: nil, opacity: 1)], route: .layered)
        try assertCrossedByACard(thing, "a picture's layer")
    }

    /// A gradient across a plane turned away runs across the plane, not across the screen: its ends show at the
    /// projected ends, and its half mix at the projected middle of the plane, which is not the middle of the row.
    func testAGradientOnACantedPlaneIsReadInPerspective() throws {
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        let colors = try XCTUnwrap(CGGradient(colorsSpace: space, colors: [red, blue] as CFArray, locations: [0, 1]))
        let gradient = Gradient(stops: [Gradient.Stop(at: 0, color: "#ff0000"), Gradient.Stop(at: 1, color: "#0000ff")])
        let path = CGPath(rect: CGRect(x: -100, y: -100, width: 200, height: 200), transform: nil)
        // Turned about y, so the gradient's line runs into the picture and its far half is drawn the shorter.
        let place = Transform3.turn(.y(-.pi / 3))
        let item = FramePlan.Item(source: .shape(0), place: place, ops: [.fill(path, rule: .winding, ink: .gradient(gradient, colors), box: CGSize(width: 200, height: 200))], route: .direct)
        let at = try paint(plan([item]))
        let left = projected(place.moved(Point3(-100, 0, 0))), right = projected(place.moved(Point3(100, 0, 0))), middle = projected(place.moved(Point3(0, 0, 0)))
        let y = Int(middle.y)
        XCTAssertGreaterThan(abs(middle.x - (left.x + right.x) / 2), 5, "the plane's middle is off the row's middle")
        func assertNear(_ got: [Int], _ want: [Int], _ what: String, file: StaticString = #filePath, line: UInt = #line) {
            for (g, w) in zip(got.prefix(3), want) where abs(g - w) > 6 {
                XCTFail("\(what) is \(got), not \(want)", file: file, line: line)
                return
            }
        }
        // The mix a pixel shows is the gradient's at the point of the plane the pixel's middle sees, found by halving.
        func mix(at px: Int) -> [Int] {
            var low = -100.0, high = 100.0
            for _ in 0 ..< 60 {
                let mid = (low + high) / 2
                if projected(place.moved(Point3(mid, 0, 0))).x < Double(px) + 0.5 { low = mid } else { high = mid }
            }
            let t = (low + 100) / 200
            return [Int((255 * (1 - t)).rounded()), 0, Int((255 * t).rounded())]
        }
        let leftEnd = Int(left.x) + 2, rightEnd = Int(right.x) - 3
        assertNear(at(leftEnd, y), mix(at: leftEnd), "the left end")
        assertNear(at(rightEnd, y), mix(at: rightEnd), "the right end")
        XCTAssertLessThan(mix(at: leftEnd)[2], 30, "the left end is nearly red")
        XCTAssertLessThan(mix(at: rightEnd)[0], 30, "the right end is nearly blue")
        assertNear(at(Int(middle.x), y), [128, 0, 128], "the plane's middle")
    }

    // MARK: Kept through a camera

    /// A picture of `items` through `camera`, by `store` as a planner asks it: each item the store already keeps
    /// is named stored, with no marks of its own, and moved by `moved` where given.
    func keptPicture(_ items: [FramePlan.Item], camera: Camera, store: PaintStore, moved: Transform3? = nil) throws -> (bytes: Data, record: PaintTiming.Picture, row: Int) {
        try XCTSkipIf(MTLCreateSystemDefaultDevice() == nil, "no Metal device")
        var p = plan([], camera: camera)
        let view = store.view(PaintStore.Config(p), things: items.count)
        p.view = view
        p.items = items.map { item in
            guard let keep = item.keep, view.kept(keep) != nil else { return item }
            return FramePlan.Item(source: item.source, route: .direct, keep: keep, stored: true, moved: moved)
        }
        var record = PaintTiming.Picture()
        let image = try MetalPainter.shared.paint(p, store: store, timing: &record)
        return (try XCTUnwrap(image.dataProvider?.data) as Data, record, image.bytesPerRow)
    }

    /// Three squares and a line widened on the picture, each kept.
    func keptThings() -> [FramePlan.Item] {
        var items = [red, green, blue].enumerated().map { n, color in
            var item = square(30, color, at: .move(Direction3(Double(n - 1) * 60, 0, 0)))
            item.keep = FramePlan.Keep(shape: n, from: 0)
            return item
        }
        let path = CGMutablePath()
        path.move(to: CGPoint(x: -80, y: -60))
        path.addLine(to: CGPoint(x: 80, y: -60))
        items.append(FramePlan.Item(source: .shape(3), ops: [.stroke(path, StrokeStyle(width: 4), ink: .color(white), box: CGSize(width: 160, height: 4), lineSpace: nil)],
                                    route: .direct, keep: FramePlan.Keep(shape: 3, from: 0)))
        return items
    }

    /// What is kept is drawn through a moved camera with no outline cut again, as the picture painted afresh;
    /// a camera that brings a thing near enough to be drawn at another scale step forgets it, and it is cut again
    /// once.
    func testACameraMoveCutsNothing() throws {
        let items = keptThings(), store = PaintStore()
        _ = try keptPicture(items, camera: camera, store: store)
        let second = try keptPicture(items, camera: camera, store: store)
        XCTAssertEqual(second.record.kept, 4)
        XCTAssertEqual(second.record.meshes, 0)
        // Kept, the line's widening is read from the store's lines: the picture painted with nothing kept.
        var record = PaintTiming.Picture()
        let fresh = try MetalPainter.shared.paint(plan(items), store: PaintStore(), timing: &record)
        XCTAssertEqual(record.kept, 0)
        XCTAssertEqual(second.bytes, try XCTUnwrap(fresh.dataProvider?.data) as Data, "what is kept is drawn as it is drawn afresh")

        let panned = Camera(eye: Point3(15, 0, 300), target: Point3(15, 0, 0), lens: .perspective(fieldOfView: .pi / 3), near: 1, far: 1000)
        let third = try keptPicture(items, camera: panned, store: store)
        XCTAssertEqual(third.record.meshes, 0, "a camera pan cuts nothing")
        XCTAssertEqual(third.record.kept, 4)
        XCTAssertEqual(third.record.triangles, second.record.triangles)
        XCTAssertNotEqual(third.bytes, second.bytes, "the pan moves the picture")

        let near = Camera(eye: Point3(0, 0, 120), target: Point3(0, 0, 0), lens: .perspective(fieldOfView: .pi / 3), near: 1, far: 1000)
        let closer = try keptPicture(items, camera: near, store: store)
        XCTAssertEqual(closer.record.meshes, 0, "a thing drawn at another step is drawn as kept once")
        let view = store.view(PaintStore.Config(plan([], camera: near)), things: items.count)
        let forgotten = items.filter { view.kept($0.keep!) == nil }
        XCTAssertFalse(forgotten.isEmpty, "and forgotten, to be cut again at its new step")
        let after = try keptPicture(items, camera: near, store: store)
        XCTAssertGreaterThanOrEqual(after.record.meshes, 1, "the next picture cuts it again")
    }

    /// A clipped thing kept through a camera: its coverage of masks is read from the store while the camera rests,
    /// and painted again when the camera pans, so the kept picture after the pan is the picture painted cold.
    func testAKeptClipIsPaintedAgainWhenTheCameraPans() throws {
        try XCTSkipIf(MTLCreateSystemDefaultDevice() == nil, "no Metal device")
        var item = square(120, red, at: .identity)
        item.keep = FramePlan.Keep(shape: 0, from: 0)
        item.clips = [FramePlan.Mask(shape: 9, path: CGPath(rect: CGRect(x: -20, y: -20, width: 40, height: 40), transform: nil), rule: .winding)]
        let store = PaintStore()
        // As `keptPicture` asks, but a stored item keeps its masks, as a planner names them in each picture.
        func picture(_ camera: Camera, store: PaintStore, kept: Bool = true) throws -> (bytes: Data, record: PaintTiming.Picture, row: Int) {
            var p = plan([], camera: camera)
            if kept {
                let view = store.view(PaintStore.Config(p), things: 1)
                p.view = view
                if view.kept(item.keep!) != nil {
                    var stored = FramePlan.Item(source: item.source, route: .direct, keep: item.keep, stored: true)
                    stored.clips = item.clips
                    p.items = [stored]
                } else {
                    p.items = [item]
                }
            } else {
                p.items = [item]
            }
            var record = PaintTiming.Picture()
            let image = try MetalPainter.shared.paint(p, store: store, timing: &record)
            return (try XCTUnwrap(image.dataProvider?.data) as Data, record, image.bytesPerRow)
        }
        let first = try picture(camera, store: store)
        XCTAssertGreaterThanOrEqual(first.record.clipPages, 1, "the first picture paints the masks")
        let rested = try picture(camera, store: store)
        XCTAssertEqual(rested.record.clipPages, 0, "a camera at rest reads the masks from the store")
        XCTAssertEqual(rested.record.kept, 1)
        XCTAssertEqual(rested.bytes, try picture(camera, store: PaintStore(), kept: false).bytes, "kept at rest is painted cold")

        let panned = Camera(eye: Point3(15, 0, 300), target: Point3(15, 0, 0), lens: .perspective(fieldOfView: .pi / 3), near: 1, far: 1000)
        let moved = try picture(panned, store: store)
        XCTAssertGreaterThanOrEqual(moved.record.clipPages, 1, "a pan paints the masks again")
        let cold = try picture(panned, store: PaintStore(), kept: false)
        XCTAssertEqual(moved.bytes, cold.bytes, "kept after the pan is painted cold")
        // Fixed pixels: the clip stands where the panned camera shows it, not where the old one did.
        func alpha(_ shot: (bytes: Data, record: PaintTiming.Picture, row: Int), _ x: Double) -> Int {
            let p = pixel(projected(Point3(x, 0, 0), by: panned))
            return Int(shot.bytes[p.1 * shot.row + p.0 * 4 + 3])
        }
        XCTAssertEqual(alpha(moved, -15), 255, "inside the panned clip, outside the old one")
        XCTAssertEqual(alpha(moved, 30), 0, "inside the old clip, outside the panned one")
        let again = try picture(panned, store: store)
        XCTAssertEqual(again.record.clipPages, 0, "the panned camera at rest reads them from the store again")
        XCTAssertEqual(again.bytes, cold.bytes)
    }

    /// A kept thing set down moved, as the Stage moves one, stands where the camera shows it moved, with nothing
    /// cut again.
    func testAKeptThingMovedUnderACameraLandsWhereItIsSeen() throws {
        var item = square(40, red, at: .identity)
        item.keep = FramePlan.Keep(shape: 0, from: 0)
        let store = PaintStore()
        _ = try keptPicture([item], camera: camera, store: store)
        _ = try keptPicture([item], camera: camera, store: store)
        let moved = try keptPicture([item], camera: camera, store: store, moved: .move(Direction3(20, 0, 0)))
        XCTAssertEqual(moved.record.meshes, 0)
        // The red on the middle row, weighed: its middle is the moved square's.
        let row = moved.row
        var weight = 0.0, sum = 0.0
        for x in 0 ..< 200 {
            let r = Double(moved.bytes[100 * row + x * 4]) / 255
            weight += r
            sum += r * (Double(x) + 0.5)
        }
        XCTAssertGreaterThan(weight, 0)
        XCTAssertEqual(sum / weight, projected(Point3(20, 0, 0)).x, accuracy: 1)
    }
}
