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

        XCTAssertEqual(MemoryLayout<PaintFrame>.stride, 96)
        XCTAssertEqual(MemoryLayout<PaintFrame>.offset(of: \.world), 0)
        XCTAssertEqual(MemoryLayout<PaintFrame>.offset(of: \.size), 64)
        XCTAssertEqual(MemoryLayout<PaintFrame>.offset(of: \.by), 72)
        XCTAssertEqual(MemoryLayout<PaintFrame>.offset(of: \.focal), 76)
        XCTAssertEqual(MemoryLayout<PaintFrame>.offset(of: \.deep), 80)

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
