import XCTest
@testable import LivenKit

/// A cast member drawn alone in its steady frame: one frame that holds it at rest, in every pose and through every
/// frame of every gesture, so it is drawn at one size and one place whatever it is asked to show.
final class SteadyFrameTests: XCTestCase {
    func member(_ name: String) throws -> URL {
        try XCTUnwrap(FontCatalog.builtInFolder, "the engine's resource bundle").deletingLastPathComponent()
            .appendingPathComponent("Styles/neomod/props/\(name).toml")
    }

    /// Each way a member is drawn alone: still, standing in each pose, visiting each pose and playing each gesture.
    func drawings(of url: URL, steady: Bool) throws -> [(String, Scene)] {
        let rig = try CastMemberFile(contentsOf: url)
        func draw(pose: String? = nil, play: String? = nil, visit: String? = nil) throws -> Scene {
            try loadDrawing(castMember: url, style: "neomod", pose: pose, play: play, visit: visit, steady: steady, bake: .later)
        }
        var out = [("still", try draw())]
        for p in rig.poses where p != "rest" {
            out.append(("pose \(p)", try draw(pose: p)))
            out.append(("visit \(p)", try draw(visit: p)))
        }
        for g in rig.gestures { out.append(("play \(g)", try draw(play: g))) }
        return out
    }

    func testAMemberIsDrawnAtOneSizeAndOnePlaceWhateverItShows() throws {
        for name in ["dude", "dog"] {
            let url = try member(name)
            let all = try drawings(of: url, steady: true)
            XCTAssertGreaterThan(all.count, 3, "\(name) has a rig to show")
            let first = all[0].1.layout(at: 0)
            for (what, s) in all {
                let l = s.layout(at: 0)
                XCTAssertEqual(l.width, first.width, "\(name), \(what)")
                XCTAssertEqual(l.height, first.height, "\(name), \(what)")
                XCTAssertEqual(l.origin, first.origin, "\(name), \(what)")
            }
        }
    }

    /// Every outline of every frame of each gesture lies inside the steady frame, `walk` among them.
    func testEveryFrameOfEveryGestureStaysInTheFrame() throws {
        for name in ["dude", "dog"] {
            let url = try member(name)
            for (what, s) in try drawings(of: url, steady: true) where what.hasPrefix("play") || what.hasPrefix("visit") {
                let l = s.layout(at: 0), fps = s.env.fps
                for f in 0...Int((s.until * fps).rounded(.up)) {
                    let t = Double(f) / fps
                    for n in s.actors.indices {
                        guard let box = s.frameOutline(n, t)?.path.boundingBoxOfPath, !box.isNull, !box.isEmpty else { continue }
                        XCTAssertTrue(box.minX >= 0 && box.minY >= 0 && box.maxX <= l.width && box.maxY <= l.height,
                                      "\(name), \(what), frame \(f): \(box) leaves \(l.width)×\(l.height)")
                    }
                }
            }
        }
    }

    /// The frame a gesture is fitted to alone is the member's at rest, and `walk` moves nothing by its stride, so its
    /// swinging legs stay inside that frame's margin: the frame a play is drawn in shrinks it only by being other.
    func testAWalkStaysInTheFrameFittedToRest() throws {
        for name in ["dude", "dog"] {
            let s = try loadDrawing(castMember: try member(name), style: "neomod", play: "walk", bake: .later)
            let l = s.layout(at: 0), fps = s.env.fps
            var out = 0.0
            for f in 0...Int((s.until * fps).rounded(.up)) {
                for n in s.actors.indices {
                    guard let b = s.frameOutline(n, Double(f) / fps)?.path.boundingBoxOfPath, !b.isNull, !b.isEmpty else { continue }
                    out = max(out, -b.minX, -b.minY, b.maxX - l.width, b.maxY - l.height)
                }
            }
            XCTAssertEqual(out, 0, "\(name) walk leaves its fitted frame by \(out) px")
        }
    }

    /// Off, nothing changes: each drawing is fitted to what it shows alone, and a pose visited is fitted larger than
    /// the member at rest.
    func testWithoutItEachDrawingIsFittedAlone() throws {
        let url = try member("dude")
        let fitted = try drawings(of: url, steady: false), steady = try drawings(of: url, steady: true)
        let sizes = Set(fitted.map { "\($0.1.layout(at: 0).width)×\($0.1.layout(at: 0).height)" })
        XCTAssertGreaterThan(sizes.count, 1, "the fitted frames differ")
        for ((what, f), (_, s)) in zip(fitted, steady) {
            XCTAssertLessThanOrEqual(f.layout(at: 0).width, s.layout(at: 0).width, what)
            XCTAssertLessThanOrEqual(f.layout(at: 0).height, s.layout(at: 0).height, what)
        }
    }
}
