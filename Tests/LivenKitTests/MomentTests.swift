import XCTest
@testable import LivenKit

/// `ago` and `at_time` in a scene: a `frame` formula worked out as of another moment, over things moved by acts and
/// formulas and over simulated things, whose earlier places the bake keeps.
final class MomentTests: XCTestCase {
    let url = URL(fileURLWithPath: "/tmp/moment-scene.toml")

    func scene(_ text: String) throws -> Scene {
        guard let s = try loadDrawing(text: text, at: url) as? Scene else { throw LivenError("not a scene") }
        return s
    }

    let head = "size = [1000, 1000]\nfps = 30\nend = 3\n"

    /// A disc 40 across with `keys` beside; `at` is `[100, 200]` where `keys` writes none.
    func disc(_ keys: String) -> String {
        let at = keys.split(separator: "\n").contains { $0.hasPrefix("at = ") } ? "" : "at = [100, 200]\n"
        return "\n[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\n\(at)size = 40\n\(keys)\n"
    }

    /// A leader that moves from `[100, 200]` to `[500, 600]` over the first two seconds.
    let leader = "id = \"leader\"\nmove = { at = 0, dur = 2, to = [500, 600], ease = \"linear\" }"

    /// Where the scene's `n`th shape stands in the frame at `t`, or at rest while it is not in it.
    func place(_ s: Scene, _ n: Int, _ t: Double) -> (x: Double, y: Double) {
        let p = s.framePose(s.actors[n], t)?.0 ?? s.restFrame(s.actors[n])
        return (p.x, p.y)
    }

    func assertPlace(_ s: Scene, _ n: Int, at t: Double, is want: (x: Double, y: Double), _ why: String = "", line: UInt = #line) {
        let got = place(s, n, t)
        XCTAssertEqual(got.x, want.x, accuracy: 1e-9, "x at \(t) \(why)", line: line)
        XCTAssertEqual(got.y, want.y, accuracy: 1e-9, "y at \(t) \(why)", line: line)
    }

    // MARK: - A frame formula at another moment

    func testAFollowerStandsWhereTheLeaderWasAMomentAgo() throws {
        let s = try scene(head + disc(leader) + disc("id = \"follower\"\nframe = { at = \"= ago(0.25, at('leader'))\" }"))
        for frame in [0, 15, 30, 60] {
            let t = Double(frame) / 30
            assertPlace(s, 1, at: t, is: place(s, 0, t - 0.25), "frame \(frame)")
        }
        XCTAssertEqual(place(s, 1, 1).x, 100 + 400 * 0.375, accuracy: 1e-9, "three eighths of the way at 0.75 s")
    }

    func testAtTimeReadsTheBeatsMomentInEveryFrame() throws {
        let s = try scene(head + "\n[beats]\ndrop = 1.5\n" + disc(leader) + disc("frame = { at = \"= at_time(drop, at('leader'))\" }"))
        let then = place(s, 0, 1.5)
        for frame in [0, 10, 45, 89] { assertPlace(s, 1, at: Double(frame) / 30, is: then, "frame \(frame)") }
    }

    func testAPoseAgoIsTheActsValueThen() throws {
        let s = try scene(head + disc("move = { at = 1, dur = 1, to = [300, 200], ease = \"linear\" }\nframe = { at = \"= ago(0.5, pose)\" }"))
        assertPlace(s, 0, at: 1.5, is: (100, 200), "the acts at 1 s, where the move starts")
        assertPlace(s, 0, at: 2, is: (200, 200), "the acts at 1.5 s, halfway")
        let flier = try scene(head + disc("at = [400, 400]\nfly = { land = 1, from = [-300, 0] }\nframe = { at = \"= ago(1, pose) + [0, 1]\" }"))
        XCTAssertNotNil(flier.framePose(flier.actors[0], 0.9), "in flight at 0.9 s")
        assertPlace(flier, 0, at: 0.9, is: (400, 401), "before it enters, its written `at`")
    }

    func testAFollowerInAGroupReadsInItsGroupAsItStoodThen() throws {
        let group = "\n[group.carrier]\nat = [0, 0]\nmove = { at = 0, dur = 2, to = [200, 100], ease = \"linear\" }\n"
        let s = try scene(head + group + disc(leader) + disc("in = \"carrier\"\nat = [0, 0]\nframe = { at = \"= ago(0.5, at('leader'))\" }"))
        let t = 1.5, u = 1.0
        let leaderThen = place(s, 0, u)
        let carrierThen = s.framePose(s.groups[0], u)!.0
        let carrierNow = s.framePose(s.groups[0], t)!.0
        let want = (x: leaderThen.x - carrierThen.x + carrierNow.x, y: leaderThen.y - carrierThen.y + carrierNow.y)
        assertPlace(s, 1, at: t, is: want, "the leader then, in the carrier's space then, drawn in the carrier now")
    }

    func testAgoReadsASimulatedThingFromTheBake() throws {
        let s = try scene(head + disc("id = \"ball\"\nmove = { at = 0, dur = 0.5, to = [300, 200], ease = \"linear\" }\nphysics = { from = 0.5, gravity = [0, 400] }")
                          + disc("id = \"watcher\"\nframe = { at = \"= ago(0.2, at('ball'))\" }"))
        let j = try XCTUnwrap(s.actors[0].simulation)
        let baked = try XCTUnwrap(s.simulatedPlace(j, at: 1.1))
        assertPlace(s, 1, at: 1.3, is: baked, "the bake's place at 1.1 s")
        XCTAssertGreaterThan(baked.y, 200, "it has fallen by then")
        let acts = try XCTUnwrap(s.actsPlace(s.actors[0], 0.4))
        assertPlace(s, 1, at: 0.6, is: acts, "before its handover, its acts' place")
    }

    // MARK: - The loop check

    func refusal(_ text: String, line: UInt = #line) -> String {
        do {
            _ = try scene(text)
            XCTFail("not refused:\n\(text)", line: line)
        } catch {
            return "\(error)"
        }
        return ""
    }

    let atAnyMoment = ", at any moment: only a simulated thing's earlier place, which the bake keeps, may be read by itself"

    func testAThingReadingItsOwnPastIsRefused() throws {
        let own = refusal(head + disc("id = \"trail\"\nframe = { at = \"= ago(0.1, at('trail')) + [2, 0]\" }"))
        XCTAssertTrue(own.contains("`trail` reads `trail`: a thing cannot read itself, through others or not" + atAnyMoment), own)
        let pair = refusal(head + disc("id = \"a\"\nframe = { at = \"= ago(0.1, at('b'))\" }") + disc("id = \"b\"\nframe = { at = \"= ago(0.1, at('a'))\" }"))
        XCTAssertTrue(pair.contains("`a` reads `b`, which reads `a`: a thing cannot read itself, through others or not" + atAnyMoment), pair)
        let plain = refusal(head + disc("id = \"a\"\nframe = { at = \"= at('b')\" }") + disc("id = \"b\"\nframe = { at = \"= at('a')\" }"))
        XCTAssertFalse(plain.contains("at any moment"), "a loop with no moment keeps its message: \(plain)")
    }

    func testAChainOfFollowersLoads() throws {
        var text = head + disc(leader)
        for k in 1...10 {
            let ahead = k == 1 ? "leader" : "bead-\(k - 1)"
            text += disc("id = \"bead-\(k)\"\nframe = { at = \"= ago(0.1, at('\(ahead)'))\" }")
        }
        let s = try scene(text)
        assertPlace(s, 10, at: 2.5, is: place(s, 0, 1.5), "the tenth bead is a second behind")
    }

    func testASimulatedThingMayReadItsOwnPast() throws {
        let s = try scene(head + disc("id = \"ball\"\nphysics = { gravity = [0, 400] }\nframe = { opacity = \"= if dist(ago(0.1, at('ball')), ago(0.2, at('ball'))) > 5 then 1 else 0.5\" }"))
        XCTAssertEqual(s.framePose(s.actors[0], 0.05)?.0.alpha ?? -1, 0.5, accuracy: 1e-9, "still at rest a moment ago")
        XCTAssertEqual(s.framePose(s.actors[0], 2)?.0.alpha ?? -1, 1, accuracy: 1e-9, "falling fast by 2 s")
        _ = try s.image(at: 2, scale: 0.25, ground: true)
        let now = refusal(head + disc("id = \"ball\"\nphysics = { gravity = [0, 400] }\nframe = { opacity = \"= if dist(at('ball'), ago(0.1, at('ball'))) > 5 then 1 else 0.5\" }"))
        XCTAssertTrue(now.contains("`ball` reads `ball`: a thing cannot read itself, through others or not"), "its place now is a loop: \(now)")
    }

    func testAMomentReadReachesASimulatedThingsGroupAndTrack() throws {
        let group = "\n[group.carrier]\nat = [500, 500]\nframe = { at = \"= pose + at('follower') * 0\" }\n"
        let inGroup = refusal(head + group + disc("id = \"ball\"\nin = \"carrier\"\nat = [0, 0]\nphysics = { gravity = [0, 400] }")
                              + disc("id = \"follower\"\nframe = { at = \"= ago(0.1, at('ball'))\" }"))
        XCTAssertTrue(inGroup.contains("a thing cannot read itself, through others or not" + atAnyMoment), inGroup)
        let track = "\n[[shape]]\nkind = \"path\"\nid = \"track\"\nd = \"M 0 0 L 100 0\"\nstroke = \"white\"\nat = [100, 100]\nsize = [100, 10]\nframe = { at = \"= ago(0.1, at('rider'))\" }\n"
        let along = refusal(head + track + disc("id = \"rider\"\nat = [0, 0]\nmove = { at = 0, dur = 1, along = \"track\" }\nphysics = { from = 1 }"))
        XCTAssertTrue(along.contains("`track` reads `track`: a thing cannot read itself, through others or not" + atAnyMoment), along)
    }

    // MARK: - A step formula at another moment

    /// A disc at rest at `[100, 200]` falling from 0 s at 120 steps a second, with `keys` added to its `physics`.
    func faller(_ keys: String) -> String {
        head + disc("id = \"me\"\nphysics = { gravity = [0, 400], \(keys) }")
    }

    /// Every step's whole state, from the first to the frontier.
    func states(_ s: Scene) throws -> [SimulationState] {
        let store = try XCTUnwrap(s.store)
        return (store.first...store.frontier).map { k in store.state(at: k, segment: { s.state(at: $0, in: store) }) }
    }

    func testAStepFormulaReadsTheBakesHistory() throws {
        let s = try scene(faller("state = { seen = [0, 0] }, step = { seen = \"= ago(0.5, at('me'))\" }"))
        let all = try states(s)
        XCTAssertEqual(all.count, 361)
        for k in 1..<all.count {
            let seen = try XCTUnwrap(all[k].values[0]["seen"])
            if k >= 61 {
                XCTAssertEqual(seen, .point(all[k - 61].x[0], all[k - 61].y[0]), "step \(k) sees step \(k - 61), the step before the one 0.5 s back")
            } else {
                XCTAssertEqual(seen, .point(100, 200), "step \(k): before its handover, the place its acts give")
            }
        }
        XCTAssertGreaterThan(all[360].y[0], all[299].y[0], "it has fallen meanwhile")
    }

    func testACheckpointedBakeGivesTheDenseBakesBits() throws {
        let text = faller("state = { seen = [0, 0], fast = 0 }, step = { seen = \"= ago(0.5, at('me'))\", fast = \"= ago(1, len(velocity))\" }")
        let dense = try scene(text)
        XCTAssertNil(dense.store?.every)
        let limit = SimulationStore.denseLimit
        SimulationStore.denseLimit = 50
        defer { SimulationStore.denseLimit = limit }
        let checkpointed = try scene(text)
        XCTAssertNotNil(checkpointed.store?.every)
        XCTAssertEqual(try states(checkpointed), try states(dense))
    }

    func testAStepFormulaCannotReadAhead() throws {
        let refused = refusal(faller("step = { place = \"= ago(-0.1, place)\" }"))
        XCTAssertTrue(refused.contains("`shape[0].physics.step.place` is `= ago(-0.1, place)`: a moment no later than this step: a step formula reads the simulation as it was, never ahead of it"), refused)
        XCTAssertTrue(refused.contains("(step 1)"), refused)
    }

    func testAStepFormulaNowIsItsOwnFrame() throws {
        let s = try scene(faller("state = { past = [0, 0], now = [0, 0] }, step = { past = \"= ago(0, at('me'))\", now = \"= at('me')\" }"))
        for state in try states(s).dropFirst() { XCTAssertEqual(state.values[0]["past"], state.values[0]["now"]) }
    }

    func testANegativeAgoReadsAhead() throws {
        let s = try scene(head + disc(leader) + disc("frame = { at = \"= ago(-0.5, at('leader'))\" }"))
        assertPlace(s, 1, at: 1, is: place(s, 0, 1.5))
    }

    // MARK: - Results kept for a pass

    /// Sixteen beads, each standing halfway between where its two before it stood a frame ago; the first two read
    /// the leader.
    func chain() -> String {
        var text = head + disc(leader)
        for k in 1...16 {
            let a = k > 2 ? "b\(k - 1)" : "leader", b = k > 2 ? "b\(k - 2)" : "leader"
            text += disc("id = \"b\(k)\"\nframe = { at = \"= (ago(1/30, at('\(a)')) + ago(1/30, at('\(b)'))) * 0.5\" }")
        }
        return text
    }

    func testAPassWorksEachFormulaOutOnceAtEachMoment() throws {
        let s = try scene(chain())
        let last = s.actors[16]
        let (kept, count) = try MomentMemo.during(true) { () -> (Scene.Pose?, Int) in
            let p = try s.posed(last, 2, strict: false)?.0
            return (p, MomentMemo.current!.values.count)
        }
        // Bead `k` is reached at the 17 − k moments from 16 − k to 32 − 2k frames back: 136 in all.
        XCTAssertLessThanOrEqual(count, 136)
        XCTAssertGreaterThan(count, 0)
        let worked = try MomentMemo.during(false) { () -> Scene.Pose? in
            XCTAssertNil(MomentMemo.current)
            return try s.posed(last, 2, strict: false)?.0
        }
        let a = try XCTUnwrap(kept), b = try XCTUnwrap(worked)
        XCTAssertEqual(a.x.bitPattern, b.x.bitPattern)
        XCTAssertEqual(a.y.bitPattern, b.y.bitPattern)
        XCTAssertNil(MomentMemo.current, "a pass leaves no memo behind")
    }

    func testOnlyASceneWithAMomentKeepsResults() throws {
        XCTAssertTrue(try scene(chain()).hasMoments)
        let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let nudge = try XCTUnwrap(try loadDrawing(scene: package.appendingPathComponent("Examples/nudge.liven")) as? Scene)
        XCTAssertFalse(nudge.hasMoments, "formulas with no moment")
        XCTAssertFalse(try scene(head + disc(leader)).hasMoments)
    }

    // MARK: - The beads example

    let beads = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Examples/beads.liven")

    func testTheBeadsStandWhereTheLeaderWas() throws {
        let s = try XCTUnwrap(try loadDrawing(scene: beads) as? Scene)
        let n = try XCTUnwrap({ if case .shape(let n)? = s.named["leader"] { return n } else { return nil } }())
        let run = try XCTUnwrap(s.run(of: .named("bead-3"), key: "at"))
        guard case .point(let x, let y)? = run.values[60] else { return XCTFail("bead-3 has no place at frame 60") }
        let then = try XCTUnwrap(s.framePose(s.actors[n], 2 - 0.36)?.0)
        XCTAssertEqual(x, then.x, accuracy: 1e-6)
        XCTAssertEqual(y, then.y, accuracy: 1e-6)
    }

    func testTheLeaderDrawsItsTrail() throws {
        let s = try XCTUnwrap(try loadDrawing(scene: beads) as? Scene)
        let text = try String(contentsOf: beads, encoding: .utf8).replacingOccurrences(of: "echo = { count = 8, gap = 0.03 }\n", with: "")
        let plain = try XCTUnwrap(try loadDrawing(text: text, at: beads) as? Scene)
        let n = try XCTUnwrap({ if case .shape(let n)? = s.named["leader"] { return n } else { return nil } }())
        // Five copies back, 0.15 s, the trail stands clear of the leader itself.
        let then = try XCTUnwrap(s.framePose(s.actors[n], 3 - 0.15)?.0)
        let now = try XCTUnwrap(s.framePose(s.actors[n], 3)?.0)
        XCTAssertGreaterThan(hypot(then.x - now.x, then.y - now.y), 38, "outside the leader's own disc")
        func pixel(_ d: Scene) throws -> [UInt8] {
            let image = try d.image(at: 3, scale: 1, ground: true)
            var data = [UInt8](repeating: 0, count: 4)
            let ctx = try XCTUnwrap(CGContext(data: &data, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                              space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            ctx.draw(image, in: CGRect(x: -then.x, y: -(Double(image.height) - then.y), width: Double(image.width), height: Double(image.height)))
            return data
        }
        XCTAssertNotEqual(try pixel(s), try pixel(plain), "the trail is drawn where the leader was")
    }
}
