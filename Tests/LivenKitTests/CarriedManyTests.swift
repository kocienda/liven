import XCTest
import CoreGraphics
import simd
import LivenEngine
@testable import LivenKit

/// A surface carried by more parts than sixteen (`Fixtures/carried-many/each.liven`): the carried panel's 24 regions,
/// each with a carrier of its own, held by numbers and by the picture the painter draws. Frame 0 is the panel at rest,
/// frame k + 1 moves carrier k alone and frame 25 moves all 24, so a carrier's row that reached the shader as another's,
/// or not at all, moves the wrong patch or none.
final class CarriedManyTests: XCTestCase {
    let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/carried-many")
    static let count = 24

    /// The panel of the fixture, with its loft and what it is carried by.
    struct Panel {
        let s: Scene
        let n: Int
        let place: Scene.FormPlace
        let rooted: Scene.Rooted

        /// The time of frame `f`.
        func time(_ f: Int) -> Double { Double(f) / s.env.fps }

        func bones(_ f: Int) throws -> SurfaceBones {
            try XCTUnwrap(Scene.surfaceBones(rooted, pose: try XCTUnwrap(s.skeleton(of: place.use, at: time(f)))))
        }
    }

    func panel() throws -> Panel {
        let s = try XCTUnwrap(try loadDrawing(scene: folder.appendingPathComponent("each.liven")) as? Scene)
        guard case .shape(let n)? = s.named["panel/skin"] else { throw LivenError("no skin in `panel`") }
        return Panel(s: s, n: n, place: try XCTUnwrap(s.formPlaces[n]), rooted: try XCTUnwrap(s.rootedMeshes[n]))
    }

    func point(_ v: SIMD3<Float>) -> Point3 { Point3(Double(v.x), Double(v.y), Double(v.z)) }

    /// A vertex's share of carrier `k`.
    func share(_ c: CarriedShare, of k: Int) -> Double {
        (0..<CarriedShare.most).reduce(0) { $0 + (Int(c.index[$1]) == k ? Double(c.share[$1]) : 0) }
    }

    /// The picture's bytes, four a pixel, its first row the top.
    func bytes(_ image: CGImage) throws -> [UInt8] {
        let ctx = try XCTUnwrap(CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
                                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return [UInt8](Data(bytes: try XCTUnwrap(ctx.data), count: image.width * image.height * 4))
    }

    /// The pixels at which two pictures of one size differ by more than a rounding in any channel.
    func changed(_ a: [UInt8], _ b: [UInt8], width: Int) -> [CGPoint] {
        var out: [CGPoint] = []
        for i in stride(from: 0, to: min(a.count, b.count), by: 4) where (0..<4).contains(where: { abs(Int(a[i + $0]) - Int(b[i + $0])) > 8 }) {
            out.append(CGPoint(x: (i / 4) % width, y: (i / 4) / width))
        }
        return out
    }

    /// Where each carrier's region stands on the picture at rest: the box of the skin's vertices that carrier has any
    /// share of, seen through the frame's lens.
    func boxes(_ p: Panel) throws -> [CGRect] {
        let lens = p.s.formLens(at: 0)
        let (pose, _) = try XCTUnwrap(p.s.framePose(p.s.actors[p.n], 0))
        let solid = try XCTUnwrap(try XCTUnwrap(p.s.formDrawn(p.n, pose, at: 0, lens: lens)).solid)
        let mesh = p.rooted.mesh, shares = try XCTUnwrap(mesh.carried)
        var out = [CGRect](repeating: .null, count: Self.count)
        for i in mesh.positions.indices {
            for k in 0 ..< Self.count where share(shares[i], of: k) > 0 {
                let seen = try XCTUnwrap(lens.seen(solid.moved(point(mesh.positions[i]))))
                out[k] = out[k].union(CGRect(origin: seen.point, size: .zero))
            }
        }
        return out
    }

    /// The panel is carried by 24 parts, `c00` to `c23` in the order its regions are written, and each has vertices
    /// that go wholly with it.
    func testThePanelIsCarriedByTwentyFourParts() throws {
        let p = try panel()
        let carried = try XCTUnwrap(p.rooted.carried)
        let rig = try XCTUnwrap(p.s.useRigs[p.place.use])
        XCTAssertGreaterThan(Self.count, 16)
        XCTAssertEqual(carried.parts.map { rig.names[$0] }, (0 ..< Self.count).map { String(format: "c%02d", $0) })
        XCTAssertEqual(try p.bones(0).carriers.count, Self.count)
        let shares = try XCTUnwrap(p.rooted.mesh.carried)
        for k in 0 ..< Self.count {
            XCTAssertGreaterThan(shares.filter { share($0, of: k) > 1 - 1e-6 }.count, 3, "carrier \(k) carries part of the skin wholly")
        }
    }

    /// By numbers: in the frame that moves carrier k alone, that carrier is off rest and every other is at rest, the
    /// skin that goes wholly with it has moved with its place, and the skin of every other region stands as lofted.
    func testEachCarrierMovesItsOwnSkinByNumbers() throws {
        let p = try panel()
        XCTAssertTrue(try p.bones(0).atRest, "frame 0 is the panel at rest")
        let mesh = p.rooted.mesh, shares = try XCTUnwrap(mesh.carried)
        for k in 0 ..< Self.count {
            let bones = try p.bones(k + 1)
            for j in 0 ..< Self.count {
                XCTAssertEqual(bones.carriers[j].isRest, j != k, "frame \(k + 1): carrier \(j)")
            }
            var moved = 0
            for i in mesh.positions.indices {
                let v = point(mesh.positions[i])
                let carried = bones.carried(v, along: Double(mesh.addresses[i].x), shares: shares[i])
                if share(shares[i], of: k) > 1 - 1e-6 {
                    moved += 1
                    XCTAssertLessThan(carried.distance(to: bones.carriers[k].applied(to: v)), 1e-4, "frame \(k + 1): skin wholly with carrier \(k)")
                    XCTAssertGreaterThan(carried.distance(to: v), 3, "frame \(k + 1): carrier \(k) has moved its skin")
                } else if share(shares[i], of: k) == 0 {
                    XCTAssertLessThan(carried.distance(to: v), 1e-9, "frame \(k + 1): skin with no share of carrier \(k) rests")
                }
            }
            XCTAssertGreaterThan(moved, 3)
        }
        XCTAssertTrue(try p.bones(Self.count + 1).carriers.allSatisfy { !$0.isRest }, "the last frame moves every carrier")
    }

    /// Drawn: the frame that moves carrier k alone differs from the panel at rest inside that carrier's region's stretch
    /// of the picture, where its dot has slid, and nowhere else, for carriers below and above the sixteenth alike; and
    /// the frame that moves all 24 differs inside every region's stretch.
    func testEachCarrierMovesItsOwnPatchOfThePicture() throws {
        let p = try panel()
        let regions = try boxes(p)
        for k in 0 ..< Self.count { XCTAssertGreaterThan(regions[k].width, 20, "region \(k) stands on the picture") }
        let image = { (f: Int) in try p.s.image(at: p.time(f), scale: 1, ground: true) }
        let rest = try image(0)
        let width = rest.width
        let atRest = try bytes(rest)
        // A carried point slides by at most 12 px, so what a region's carrier changes stays this near its box.
        let reach = 14.0
        for k in 0 ..< Self.count {
            let pixels = changed(atRest, try bytes(try image(k + 1)), width: width)
            XCTAssertGreaterThan(pixels.count, 30, "frame \(k + 1): carrier \(k)'s patch has moved on the picture")
            let box = regions[k].insetBy(dx: -reach, dy: -reach)
            let outside = pixels.filter { !box.contains($0) }
            XCTAssertTrue(outside.isEmpty, "frame \(k + 1): carrier \(k) alone moved, and \(outside.count) pixels changed outside its region \(box), the first at \(outside.first ?? .zero)")
        }
        let all = changed(atRest, try bytes(try image(Self.count + 1)), width: width)
        for k in 0 ..< Self.count {
            XCTAssertGreaterThan(all.filter { regions[k].contains($0) }.count, 30, "every carrier moved: region \(k)'s patch has moved on the picture")
        }
    }

    /// Carriers moving in time loft nothing: once the first frame has made the panel and its art, the frames after it
    /// make nothing in the surface cache, since only the carriers' places change.
    func testMovingCarriersLoftNothing() throws {
        let p = try panel()
        _ = try p.s.image(at: p.time(1), scale: 1, ground: true)
        let made = SurfaceCache.shared.made
        for f in [2, 17, 18, 24, 25] { _ = try p.s.image(at: p.time(f), scale: 1, ground: true) }
        XCTAssertEqual(SurfaceCache.shared.made, made, "later frames make no loft and no art")
    }

    /// Loading the panel, one use of 24 regions and 24 dots, takes about 0.05 s of processor time alone, and painting
    /// a frame with every carrier moved, once the panel is made, about 0.003 s; the bounds are many times those, so
    /// only a cost of a worse order fails.
    func testTheFixtureLoadsAndPaintsCheaply() throws {
        let (loaded, load) = try cpuSeconds { try loadDrawing(scene: folder.appendingPathComponent("each.liven")) }
        let s = try XCTUnwrap(loaded as? Scene)
        XCTAssertLessThan(load, 1.0, "loading the carried panel costs \(load) s of processor time")
        _ = try s.image(at: 0, scale: 1, ground: true)
        let (_, paint) = try cpuSeconds { try s.image(at: 2.5, scale: 1, ground: true) }
        XCTAssertLessThan(paint, 0.5, "painting the carried panel with 24 carriers moved costs \(paint) s of processor time")
    }
}
