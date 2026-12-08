import XCTest
@testable import LivenKit

/// A strike from an act: where a curve's speed breaks, the thing it carries is struck by that change of speed, and
/// `impact` and `squash` answer for it as they do for a simulated body.
final class ActStrikeTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        try requireCarried("neomod")
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-act-strike-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func scene(_ text: String) throws -> Scene {
        let at = scratch.appendingPathComponent("s-\(UUID().uuidString).liven")
        try Data(text.utf8).write(to: at)
        guard let s = try loadDrawing(scene: at) as? Scene else { throw LivenError("not a scene") }
        return s
    }

    let head = "size = [1000, 1000]\nfps = 30\nend = 4\n[style]\nname = \"neomod\"\n"

    /// A marker whose `opacity` reads the ball's squash, and the ball with `acts` written into its table.
    func movie(_ acts: String, material: String? = "rubber", marker: String = "= 1 - squash('ball')") -> String {
        head + "\n[[shape]]\nkind = \"disc\"\nid = \"ball\"\ncolor = \"blue\"\nat = [500, 800]\nsize = 40\n"
            + (material.map { "material = \"\($0)\"\n" } ?? "") + acts
            + "\n[[shape]]\nkind = \"disc\"\nid = \"marker\"\ncolor = \"red\"\nat = [100, 100]\nsize = 10\nframe = { opacity = \"\(marker)\" }\n"
    }

    func value(_ s: Scene, _ what: String, at t: Double, of name: String = "ball") throws -> Bingo.Value {
        let kept = try XCTUnwrap(s.actor(try XCTUnwrap(s.named["marker"])).frame["opacity"]?.last)
        return try s.read(Bingo.Read(what: what, name: name, copy: nil, offset: 0), for: kept, parent: nil, at: t)
    }

    func impact(_ s: Scene, at t: Double, line: UInt = #line) throws -> (when: Double, speed: Double, lx: Double, ly: Double) {
        guard case .list(let v) = try value(s, "impact", at: t), v.count == 3,
              case .number(let when) = v[0], case .number(let speed) = v[1], case .point(let lx, let ly) = v[2] else {
            XCTFail("impact is [when, speed, line]", line: line)
            return (.nan, .nan, .nan, .nan)
        }
        return (when, speed, lx, ly)
    }

    func squash(_ s: Scene, at t: Double) throws -> Double {
        guard case .number(let n) = try value(s, "squash", at: t) else { XCTFail("squash is a number"); return .nan }
        return n
    }

    // MARK: - The table

    func testWhichCurvesStrike() {
        // Each strike is the slope into it less the slope out of it, held against the curve's own values.
        func slope(_ c: Curve, from a: Double, to b: Double) -> Double { (c.value(b) - c.value(a)) / (b - a) }
        let h = 1e-6
        for name in Curve.names {
            let c = Curve.named(name)!
            for s in c.strikes {
                XCTAssertGreaterThan(s.at, 0, "\(name) never strikes at its start")
                XCTAssertLessThanOrEqual(s.at, 1)
                let before = slope(c, from: s.at - h, to: s.at)
                let after = s.at >= 1 ? 0 : slope(c, from: s.at, to: s.at + h)
                XCTAssertEqual(s.speed, before - after, accuracy: 1e-4, "\(name) at \(s.at)")
            }
            // A curve that strikes nothing comes to its end slowly, over its last hundredth.
            if c.strikes.isEmpty { XCTAssertEqual(slope(c, from: 0.99, to: 1), 0, accuracy: 0.15, "\(name) ends at rest") }
        }
        XCTAssertEqual(Curve.power(.cubic, .out).strikes, [])
        XCTAssertEqual(Curve.power(.cubic, .inOut).strikes, [])
        XCTAssertEqual(Curve.linear.strikes, [Curve.Strike(at: 1, speed: 1)])
        XCTAssertEqual(Curve.power(.cubic, .in).strikes, [Curve.Strike(at: 1, speed: 3)])
        for c in [Curve.back, .elastic, .spring(bounce: 0.25), .bezier(0.4, 0, 1, 1), .anticipate(share: 0.08, back: false), .anticipate(share: 0.08, back: true)] {
            XCTAssertEqual(c.strikes, [], "\(c)")
        }
        let bounce = Curve.bounce.strikes
        XCTAssertEqual(bounce.map(\.at), [1 / 2.75, 2 / 2.75, 2.5 / 2.75, 1])
        XCTAssertEqual(bounce.map(\.speed), [8.25, 4.125, 2.0625, 0.6875])
        for s in bounce { XCTAssertEqual(Curve.bounce.value(s.at), 1, accuracy: 1e-12, "each landing is on its mark") }
    }

    // MARK: - An act's strikes

    func testAGentleLandingStrikesNothing() throws {
        let s = try scene(movie("fly = { land = 1, from = [0, -600], flight = 0.5 }\n"))
        XCTAssertNil(s.actStrikes[try XCTUnwrap(s.named["ball"])])
        let i = try impact(s, at: 2)
        XCTAssertEqual(i.when, s.until + 1)
        XCTAssertEqual(i.speed, 0)
        XCTAssertEqual(i.lx, 0); XCTAssertEqual(i.ly, 0)
        for t in stride(from: 0.0, through: 3.9, by: 0.1) { XCTAssertEqual(try squash(s, at: t), 0) }
    }

    func testADropOnAnInCurveStrikesOnceAtItsEnd() throws {
        let s = try scene(movie("fly = { land = 1, from = [0, -600], flight = 0.5, ease = \"in-cubic\" }\n"))
        XCTAssertEqual(s.actStrikes[try XCTUnwrap(s.named["ball"])]?.count, 1)
        // Before it lands, nothing.
        XCTAssertEqual(try impact(s, at: 0.9).speed, 0)
        XCTAssertEqual(try squash(s, at: 0.9), 0)
        // The curve's end speed, 3 trips an act, times its distance over its time, straight down.
        let i = try impact(s, at: 1)
        XCTAssertEqual(i.when, 1, accuracy: 1e-12)
        XCTAssertEqual(i.speed, 3 * 600 / 0.5, accuracy: 1e-9)
        XCTAssertEqual(i.lx, 0, accuracy: 1e-12); XCTAssertEqual(i.ly, 1, accuracy: 1e-12)
        // Rubber gives 0.06 at 1000 px/s, held to the cap, and has eased away after `Squash.time`.
        XCTAssertEqual(try squash(s, at: 1), min(0.06 * 3600 / Squash.referenceSpeed, Squash.cap), accuracy: 1e-9)
        XCTAssertEqual(try squash(s, at: 1.2), Squash.share(give: 0.06, ring: 0.4, speed: 3600, since: 0.2), accuracy: 1e-9)
        XCTAssertEqual(try squash(s, at: 1 + Squash.time + 0.01), 0)
        XCTAssertEqual(try impact(s, at: 3).when, 1, accuracy: 1e-12, "and `impact` keeps the latest")
    }

    func testABounceStrikesAtEachLandingEachSofter() throws {
        let s = try scene(movie("fly = { land = 2, from = [0, -550], flight = 1.1, ease = \"bounce\" }\n"))
        let strikes = try XCTUnwrap(s.actStrikes[try XCTUnwrap(s.named["ball"])])
        XCTAssertEqual(strikes.count, 4)
        let start = 0.9
        for (k, share) in [1 / 2.75, 2 / 2.75, 2.5 / 2.75, 1].enumerated() {
            XCTAssertEqual(strikes[k].when, start + share * 1.1, accuracy: 1e-9)
            let i = try impact(s, at: strikes[k].when + 1e-6)
            XCTAssertEqual(i.when, strikes[k].when, accuracy: 1e-9)
            XCTAssertEqual(i.speed, [8.25, 4.125, 2.0625, 0.6875][k] * 550 / 1.1, accuracy: 1e-6)
            XCTAssertEqual(i.ly, 1, accuracy: 1e-12)
            if k > 0 { XCTAssertLessThan(i.speed, try impact(s, at: strikes[k - 1].when + 1e-6).speed, "each softer") }
            XCTAssertGreaterThan(try squash(s, at: strikes[k].when + 1e-6), 0)
        }
    }

    func testAMoveStrikesAlongItsLine() throws {
        // A steady move lands at its whole speed along its line; the default in-and-out move after it strikes nothing.
        let s = try scene(movie("move = [{ at = 1, dur = 0.5, to = [800, 400], ease = \"linear\" }, { at = 2, dur = 0.5, to = [500, 800] }]\n"))
        XCTAssertEqual(s.actStrikes[try XCTUnwrap(s.named["ball"])]?.count, 1)
        let i = try impact(s, at: 3.5)
        XCTAssertEqual(i.when, 1.5, accuracy: 1e-12)
        XCTAssertEqual(i.speed, 500 / 0.5, accuracy: 1e-9)
        XCTAssertEqual(i.lx, 0.6, accuracy: 1e-12); XCTAssertEqual(i.ly, -0.8, accuracy: 1e-12)
        // A thrown trip comes down as it lands: across steady, and down by four times its lift.
        let thrown = try scene(movie("move = { at = 1, dur = 1, to = [800, 800], arc = 100 }\n"))
        let j = try impact(thrown, at: 2)
        XCTAssertEqual(j.speed, (300.0 * 300 + 400 * 400).squareRoot(), accuracy: 1e-9)
        XCTAssertEqual(j.lx, 0.6, accuracy: 1e-12); XCTAssertEqual(j.ly, 0.8, accuracy: 1e-12)
        // A move that ends with the thing gone, and an exit, strike nothing.
        let gone = try scene(movie("move = { at = 1, dur = 0.5, to = [800, 400], ease = \"linear\", gone = true }\n"))
        XCTAssertNil(gone.actStrikes[try XCTUnwrap(gone.named["ball"])])
        let left = try scene(movie("exit = { at = 1, dur = 0.5, by = [0, 600] }\n"))
        XCTAssertNil(left.actStrikes[try XCTUnwrap(left.named["ball"])])
    }

    func testAThingWithNoMaterialOrNoGiveSquashesNothing() throws {
        for material in [nil, "metal"] {
            let s = try scene(movie("fly = { land = 1, from = [0, -600], flight = 0.5, ease = \"in-cubic\" }\n", material: material))
            XCTAssertEqual(try impact(s, at: 1).speed, 3600, accuracy: 1e-9, "struck all the same")
            for t in stride(from: 0.0, through: 3.9, by: 0.05) { XCTAssertEqual(try squash(s, at: t), 0, "\(material ?? "no material") at \(t)") }
        }
    }

    func testAStrikeIsTakenIntoTheFrameThroughItsGroup() throws {
        // In a group at twice the size and a quarter turn, it travels twice as fast in the frame, turned.
        let text = head + "\n[group.g]\nat = [500, 500]\nscale = 2\ntilt = 90\n"
            + "\n[[shape]]\nkind = \"disc\"\nid = \"ball\"\nin = \"g\"\ncolor = \"blue\"\nat = [0, 100]\nsize = 40\nmaterial = \"rubber\"\nfly = { land = 1, from = [0, -300], flight = 0.5, ease = \"in-quad\" }\n"
            + "\n[[shape]]\nkind = \"disc\"\nid = \"marker\"\ncolor = \"red\"\nat = [100, 100]\nsize = 10\nframe = { opacity = \"= 1 - squash('ball')\" }\n"
        let s = try scene(text)
        let i = try impact(s, at: 1.1)
        XCTAssertEqual(i.speed, 2 * (2 * 300 / 0.5), accuracy: 1e-6)
        XCTAssertEqual(i.lx, -1, accuracy: 1e-9); XCTAssertEqual(i.ly, 0, accuracy: 1e-9)
    }

    func testAStrikeUnderAClockIsFoundOnTheThingsOwnTime() throws {
        let text = head + "\n[group.g]\nat = [0, 0]\nclock = { start = 1.5 }\n"
            + "\n[[shape]]\nkind = \"disc\"\nid = \"ball\"\nin = \"g\"\ncolor = \"blue\"\nat = [500, 800]\nsize = 40\nmaterial = \"rubber\"\nfly = { land = 1, from = [0, -600], flight = 0.5, ease = \"in-cubic\" }\n"
            + "\n[[shape]]\nkind = \"disc\"\nid = \"marker\"\ncolor = \"red\"\nat = [100, 100]\nsize = 10\nframe = { opacity = \"= 1 - squash('ball')\" }\n"
        let s = try scene(text)
        XCTAssertEqual(try impact(s, at: 2.4).speed, 0, "not yet, on the movie's time")
        let i = try impact(s, at: 2.5)
        XCTAssertEqual(i.when, 2.5, accuracy: 1e-9, "its `when` on the reader's clock, the movie's")
        XCTAssertEqual(try squash(s, at: 2.7), Squash.share(give: 0.06, ring: 0.4, speed: 3600, since: 0.2), accuracy: 1e-9)
        let stirs = try XCTUnwrap(s.stirs(of: s.actor(try XCTUnwrap(s.named["marker"]))))
        XCTAssertEqual(stirs.map(\.lowerBound).min() ?? .nan, 2.5, accuracy: 1e-9)
    }

    // MARK: - What a reader stirs

    func testAReaderStirsForTheStrikesGiveAndNoLonger() throws {
        // Half opaque at rest, so a ringing squash's stretch, which is negative, shows as well as its flattening.
        let s = try scene(movie("fly = { land = 1, from = [0, -600], flight = 0.5, ease = \"in-cubic\" }\n", marker: "= 0.5 - squash('ball')"))
        let marker = s.actor(try XCTUnwrap(s.named["marker"]))
        let stirs = try XCTUnwrap(s.stirs(of: marker), "it does not stir the whole movie")
        XCTAssertEqual(stirs.map(\.lowerBound).min() ?? .nan, 1, accuracy: 1e-9)
        XCTAssertEqual(stirs.map(\.upperBound).max() ?? .nan, 1 + Squash.time, accuracy: 1e-9)
        XCTAssertFalse(s.rests(try XCTUnwrap(s.named["marker"])))
        // Its drawn opacity follows the curve at each frame, and is whole again once the give has eased away.
        for k in [0, 15, 30, 33, 40, 50, 60, 100] {
            let t = Double(k) / 30
            let pose = try XCTUnwrap(s.framePose(marker, t)?.0)
            XCTAssertEqual(pose.alpha, 0.5 - (try squash(s, at: t)), accuracy: 1e-9, "frame \(k)")
        }
        XCTAssertLessThan(try XCTUnwrap(s.framePose(marker, 31.0 / 30)?.0).alpha, 0.5)
        // A reader of a thing no act strikes never stirs.
        let quiet = try scene(movie("fly = { land = 1, from = [0, -600], flight = 0.5 }\n"))
        XCTAssertEqual(try XCTUnwrap(quiet.stirs(of: quiet.actor(try XCTUnwrap(quiet.named["marker"])))), [])
    }

    func testAThingMayReadItsOwnStrike() throws {
        // The ball flattens along its fall by its own squash: its strikes are its acts', which read no pose.
        let text = head + "\n[[shape]]\nkind = \"disc\"\nid = \"ball\"\ncolor = \"blue\"\nat = [500, 800]\nsize = 40\nmaterial = \"rubber\"\n"
            + "fly = { land = 1, from = [0, -600], flight = 0.5, ease = \"in-cubic\" }\nframe = { scale = \"= [1 + squash('ball'), 1 - squash('ball')]\" }\n"
        let s = try scene(text)
        let ball = s.actor(try XCTUnwrap(s.named["ball"]))
        let struck = try XCTUnwrap(s.framePose(ball, 31.0 / 30)?.0)
        let give = Squash.share(give: 0.06, ring: 0.4, speed: 3600, since: 1.0 / 30)
        XCTAssertEqual(struck.sx, 1 + give, accuracy: 1e-9)
        XCTAssertEqual(struck.sy, 1 - give, accuracy: 1e-9)
        let later = try XCTUnwrap(s.framePose(ball, 3)?.0)
        XCTAssertEqual(later.sx, 1); XCTAssertEqual(later.sy, 1)
    }

    // MARK: - Beside the bake

    func testASimulatedBodysImpactCarriesItsLineAndTheLaterStrikeWins() throws {
        // Flown in on an `in-` curve at 0.5, then dropped by the simulation from 1 onto a floor.
        let text = head + "\n[physics]\ngravity = [0, 2000]\n"
            + "\n[[shape]]\nkind = \"rect\"\nid = \"floor\"\ncolor = \"white\"\nat = [500, 900]\nsize = [1000, 40]\nmaterial = \"metal\"\nphysics = { pushed = false, collide = true }\n"
            + "\n[[shape]]\nkind = \"disc\"\nid = \"ball\"\ncolor = \"blue\"\nat = [500, 200]\nsize = 40\nmaterial = \"rubber\"\n"
            + "fly = { land = 0.5, from = [-300, 0], flight = 0.5, ease = \"linear\" }\nphysics = { from = 1, collide = true }\n"
            + "\n[[shape]]\nkind = \"disc\"\nid = \"marker\"\ncolor = \"red\"\nat = [100, 100]\nsize = 10\nframe = { opacity = \"= 1 - squash('ball')\" }\n"
        let s = try scene(text)
        let first = try XCTUnwrap(s.store?.last.impacts[0].first, "the bake found it struck")
        let when = Double(first.step) / Double(s.physics.rate)
        XCTAssertGreaterThan(when, 1)
        // Before the simulation takes it, its act's strike: across, at its flight's speed.
        let flown = try impact(s, at: 0.75)
        XCTAssertEqual(flown.when, 0.5, accuracy: 1e-12)
        XCTAssertEqual(flown.speed, 600, accuracy: 1e-9)
        XCTAssertEqual(flown.lx, 1, accuracy: 1e-12); XCTAssertEqual(flown.ly, 0, accuracy: 1e-12)
        // Once it has hit the floor, the bake's, with the way it was falling.
        let fell = try impact(s, at: when)
        XCTAssertEqual(fell.when, when, accuracy: 1e-9)
        XCTAssertEqual(fell.speed, first.speed, accuracy: 1e-9)
        XCTAssertEqual(fell.lx, 0, accuracy: 1e-9); XCTAssertEqual(fell.ly, 1, accuracy: 1e-9)
    }
}
