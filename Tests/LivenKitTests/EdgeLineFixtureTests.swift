import XCTest
import CoreGraphics
import LivenEngine
import simd
@testable import LivenKit

/// The edge line read off the picture (`Fixtures/edge-line/`): a ball with a tube run up through it and a small ball
/// in front, all one cream, each asking for a line 4 px wide. The line lies along the crossing and outside the small
/// ball's outline where it stands over the big one, at eight headings under an orthographic camera and turning in time
/// under a perspective one; never against the ground; and a member that asks for none differs only where it is drawn.
final class EdgeLineFixtureTests: XCTestCase {
    let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/edge-line")
    let headings = [0, 45, 90, 135, 180, 225, 270, 315]
    /// The width every surface of the member asks for, in px of the member.
    let width = 4.0

    func load(_ name: String) throws -> Scene {
        try XCTUnwrap(try loadDrawing(scene: folder.appendingPathComponent(name)) as? Scene)
    }

    /// The colors the fixture paints in: the member's cream, Neomod's ground and the line's.
    enum Tone: CaseIterable {
        case cream, ground, line

        var rgb: SIMD3<Double> {
            switch self {
            case .cream: SIMD3(0xf7, 0xec, 0xd7)
            case .ground: SIMD3(0x2f, 0x4f, 0x5a)
            case .line: SIMD3(0x10, 0x10, 0x10)
            }
        }
    }

    func tone(_ bitmap: LookBitmap, at p: CGPoint) -> Tone {
        let x = min(max(Int(p.x), 0), bitmap.width - 1), y = min(max(Int(p.y), 0), bitmap.height - 1)
        let i = (y * bitmap.width + x) * 4
        let c = SIMD3(Double(bitmap.bytes[i]), Double(bitmap.bytes[i + 1]), Double(bitmap.bytes[i + 2]))
        return Tone.allCases.min { simd_distance($0.rgb, c) < simd_distance($1.rgb, c) }!
    }

    /// One use of the member as it stands at a time: its middle and its scale in the world, and where its small ball's
    /// middle is.
    struct Use {
        var middle: SIMD3<Double>, unit: Double, front: SIMD3<Double>

        /// A place in the world off the use's middle by `offset` px of the member along the world's own axes.
        func at(_ offset: SIMD3<Double>) -> Point3 { Point3(middle + unit * offset) }
    }

    func use(_ s: Scene, _ name: String, at t: Double) throws -> Use {
        let n = try XCTUnwrap(s.actors.indices.first { s.named["\(name)/ball"] == .shape($0) }, name)
        let place = try XCTUnwrap(s.formPlaces[n])
        let part = try XCTUnwrap(s.skeleton(of: place.use, at: t)).worlds[place.part]
        let middle = part.moved(.origin).vector
        let unit = simd_distance(part.moved(Point3(1, 0, 0)).vector, middle)
        return Use(middle: middle, unit: unit, front: part.moved(Point3(0, -55, 95)).vector)
    }

    func seen(_ s: Scene, _ p: Point3, at t: Double) throws -> CGPoint {
        try XCTUnwrap(s.formLens(at: t).seen(p)).point
    }

    /// The places a tenth of a px apart on the straight scan from `a` to `b`.
    func scan(from a: CGPoint, to b: CGPoint) -> [CGPoint] {
        let count = Int(hypot(b.x - a.x, b.y - a.y) * 10)
        return (0 ... count).map { let s = Double($0) / Double(count); return CGPoint(x: a.x + s * (b.x - a.x), y: a.y + s * (b.y - a.y)) }
    }

    /// How much of a pixel of the member is line: 0 where it is cream, 1 where it is the line's color, read by how far
    /// it has gone from one to the other, so a pixel the line half covers counts a half.
    func lineShare(_ bitmap: LookBitmap, at p: CGPoint) -> Double {
        let x = min(max(Int(p.x), 0), bitmap.width - 1), y = min(max(Int(p.y), 0), bitmap.height - 1)
        let i = (y * bitmap.width + x) * 4
        let c = SIMD3(Double(bitmap.bytes[i]), Double(bitmap.bytes[i + 1]), Double(bitmap.bytes[i + 2]))
        let way = Tone.line.rgb - Tone.cream.rgb
        return min(max(simd_dot(c - Tone.cream.rgb, way) / simd_dot(way, way), 0), 1)
    }

    /// The runs of line along the straight scan from `a` to `b` over the member, a sample a tenth of a px, each as its
    /// width in px: the sum of the line's share over the run, so the antialiased pixels at its edges count for what
    /// they cover.
    func lineRuns(_ bitmap: LookBitmap, from a: CGPoint, to b: CGPoint) -> [Double] {
        let length = hypot(b.x - a.x, b.y - a.y)
        let count = Int(length * 10)
        let step = length / Double(count)
        var runs: [Double] = [], run = 0.0
        for k in 0 ... count {
            let share = Double(k) / Double(count)
            let cover = lineShare(bitmap, at: CGPoint(x: a.x + share * (b.x - a.x), y: a.y + share * (b.y - a.y)))
            if cover > 0.1 {
                run += cover * step
            } else if run > 0 {
                runs.append(run); run = 0
            }
        }
        if run > 0 { runs.append(run) }
        return runs
    }

    /// The line's width on the picture at a place in the world: the member's width times how long one px of the
    /// member there is seen.
    func seenWidth(_ s: Scene, _ use: Use, at p: Point3, t: Double) throws -> Double {
        let a = try seen(s, p, at: t), b = try seen(s, Point3(p.vector + use.unit * SIMD3(0, 1, 0)), at: t)
        return width * hypot(b.x - a.x, b.y - a.y)
    }

    /// The crossing seen up the tube's front: one run of line, as wide as asked within a px.
    func checkCrossing(_ s: Scene, _ bitmap: LookBitmap, _ name: String, at t: Double, _ label: String) throws {
        let u = try use(s, name, at: t)
        let a = try seen(s, u.at(SIMD3(0, 45, 25)), at: t), b = try seen(s, u.at(SIMD3(0, 90, 25)), at: t)
        let runs = lineRuns(bitmap, from: a, to: b)
        let expected = try seenWidth(s, u, at: u.at(SIMD3(0, 65, 25)), t: t)
        XCTAssertEqual(runs.count, 1, "\(label): the crossing up the tube's front, runs \(runs)")
        if let run = runs.first {
            XCTAssertEqual(run, expected, accuracy: 1, "\(label): the crossing's line is \(run) px, asked \(expected)")
        }
    }

    /// The small ball's outline where it stands over the big ball: from its middle toward the big ball's, one run of
    /// line as wide as asked, outside it.
    func checkFront(_ s: Scene, _ bitmap: LookBitmap, _ name: String, at t: Double, _ label: String) throws {
        let u = try use(s, name, at: t)
        let small = try seen(s, Point3(u.front), at: t), big = try seen(s, Point3(u.middle), at: t)
        let way = CGPoint(x: big.x - small.x, y: big.y - small.y)
        let length = hypot(way.x, way.y)
        let reach = try seenWidth(s, u, at: Point3(u.front), t: t) / width * 50
        let end = CGPoint(x: small.x + way.x / length * reach, y: small.y + way.y / length * reach)
        let runs = lineRuns(bitmap, from: small, to: end)
        let expected = try seenWidth(s, u, at: Point3(u.front), t: t)
        XCTAssertEqual(runs.count, 1, "\(label): the small ball's outline over the big one, runs \(runs)")
        if let run = runs.first {
            XCTAssertEqual(run, expected, accuracy: 1, "\(label): the outline's line is \(run) px, asked \(expected)")
        }
    }

    /// Out across the big ball's sides at its middle's height, where only ground lies beyond it: no line.
    func checkGround(_ s: Scene, _ bitmap: LookBitmap, _ name: String, at t: Double, _ label: String) throws {
        let u = try use(s, name, at: t)
        for side in [-1.0, 1] {
            let a = try seen(s, u.at(SIMD3(side * 40, 0, 0)), at: t), b = try seen(s, u.at(SIMD3(side * 100, 0, 0)), at: t)
            XCTAssertEqual(tone(bitmap, at: b), .ground, "\(label): the scan's end lies on the ground")
            XCTAssertFalse(scan(from: a, to: b).contains { tone(bitmap, at: $0) == .line }, "\(label): a line against the ground at the ball's side \(side)")
        }
    }

    /// Whether the small ball stands in front of the big one, toward the camera.
    func frontFaces(_ heading: Int) -> Bool { [0, 45, 315].contains(heading) }

    func testTheLineFollowsTheCrossingAndTheOutlineAtEightHeadings() throws {
        let s = try load("headings.liven")
        let bitmap = try LookBitmap(try s.image(at: 0, scale: 1, ground: true))
        for heading in headings {
            let name = "h-\(heading)", label = "headed \(heading)"
            try checkCrossing(s, bitmap, name, at: 0, label)
            try checkGround(s, bitmap, name, at: 0, label)
            if frontFaces(heading) { try checkFront(s, bitmap, name, at: 0, label) }
        }
    }

    /// Beside the big ball, the small one stands against the ground alone: out from its middle away from the big
    /// ball, no line.
    func testNoLineWhereTheSmallBallStandsAgainstTheGround() throws {
        let s = try load("headings.liven")
        let bitmap = try LookBitmap(try s.image(at: 0, scale: 1, ground: true))
        for heading in [90, 270] {
            let u = try use(s, "h-\(heading)", at: 0)
            let small = try seen(s, Point3(u.front), at: 0), big = try seen(s, Point3(u.middle), at: 0)
            let away = CGPoint(x: small.x + (small.x - big.x) * 0.6, y: small.y + (small.y - big.y) * 0.6)
            XCTAssertEqual(tone(bitmap, at: away), .ground, "headed \(heading): the scan's end lies on the ground")
            XCTAssertFalse(scan(from: small, to: away).contains { tone(bitmap, at: $0) == .line }, "headed \(heading): a line against the ground")
        }
    }

    /// The member that asks for no line paints no line, and differs from the one that does only within 2 px of
    /// where the line is drawn.
    func testAMemberThatAsksForNoLineIsPaintedAsBefore() throws {
        let lined = try LookBitmap(try load("headings.liven").image(at: 0, scale: 1, ground: true))
        let bare = try LookBitmap(try load("headings-bare.liven").image(at: 0, scale: 1, ground: true))
        XCTAssertEqual(lined.width, bare.width)
        XCTAssertEqual(lined.height, bare.height)
        var bareLines = 0, strays = 0, differ = 0, firstStray: (Int, Int)? = nil
        func isLine(_ b: LookBitmap, _ x: Int, _ y: Int) -> Bool { tone(b, at: CGPoint(x: x, y: y)) == .line }
        for y in 0 ..< bare.height {
            for x in 0 ..< bare.width {
                if isLine(bare, x, y) { bareLines += 1 }
                let i = (y * bare.width + x) * 4
                guard lined.bytes[i ..< i + 4] != bare.bytes[i ..< i + 4] else { continue }
                differ += 1
                var near = false
                for dy in -2 ... 2 { for dx in -2 ... 2 where isLine(lined, x + dx, y + dy) { near = true } }
                if !near { strays += 1; firstStray = firstStray ?? (x, y) }
            }
        }
        XCTAssertEqual(bareLines, 0, "the member with no line paints line-colored pixels")
        XCTAssertGreaterThan(differ, 0, "the line changes nothing")
        XCTAssertEqual(strays, 0, "pixels changed more than 2 px from any line, of \(differ) changed, the first at \(String(describing: firstStray))")
    }

    /// Turning in time under a perspective camera, its heading a formula of the time and no param handed in: the
    /// crossing is lined at every frame and between two, and the small ball's outline wherever it faces the camera.
    func testTheLineHoldsAsTheMemberTurnsUnderAPerspectiveCamera() throws {
        let s = try load("turning.liven")
        for k in 0 ..< 8 {
            let t = Double(k) / 8, heading = 45 * k, label = "turning, headed \(heading)"
            let bitmap = try LookBitmap(try s.image(at: t, scale: 1, ground: true))
            try checkCrossing(s, bitmap, "turning", at: t, label)
            try checkGround(s, bitmap, "turning", at: t, label)
            if frontFaces(heading) { try checkFront(s, bitmap, "turning", at: t, label) }
        }
        let between = try LookBitmap(try s.image(at: 1.0 / 16, scale: 1, ground: true))
        try checkCrossing(s, between, "turning", at: 1.0 / 16, "turning, headed 22.5")
        try checkFront(s, between, "turning", at: 1.0 / 16, "turning, headed 22.5")
    }
}
