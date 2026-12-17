import XCTest
import LivenEngine
@testable import LivenKit

/// The moving patch of `Fixtures/cage-moving/`: a raised patch written as a cage on a lofted ball, shaded into the ball
/// by `into` and darkened where the ball closes it in by `occlusion`, its inner points raised by a param that moves in
/// time. Drawn three ways at half a second in, where `bulge` stands at 8: blended on the GPU, smoothed again in each
/// frame with the blend withheld, and the still patch written at that amount. The blend and the rebuild are one
/// picture, each is the still one, and each keeps the join and the occlusion the still one has, shown against the same
/// patch drawn with no join and with no occlusion.
final class CageMovingFixtureTests: XCTestCase {
    static let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/cage-moving")
    static let movie = folder.appendingPathComponent("moving.liven")
    static let moving = "with = { bulge = \"= 16 * t\" }"
    static let time = 0.5

    /// How the patch is moved: blended on the GPU, smoothed again in each frame, or written still at its amount.
    enum Mode: String, CaseIterable { case blended, rebuilt, still }
    /// What the patch keeps: both its join and its occlusion, its join alone, its occlusion alone, or neither.
    enum Kept: String, CaseIterable { case both, joinOnly, occlusionOnly, neither }

    static func with(_ mode: Mode, _ kept: Kept) -> String {
        var values = mode == .still ? ["bulge = 8", "still = 1"] : ["bulge = \"= 16 * t\""]
        switch kept {
        case .both: break
        case .joinOnly: values.append("occ = 0")
        case .occlusionOnly: values.append("joined = 0")
        case .neither: values += ["occ = 0", "joined = 0"]
        }
        return "with = { \(values.joined(separator: ", ")) }"
    }

    /// One way drawn at `time`: its pixels, and its rows of luminance, 0 to 255.
    struct Drawn {
        let bitmap: LookBitmap
        let rows: [[Double]]
    }

    static let lock = NSLock()
    nonisolated(unsafe) static var kept: [String: Result<Drawn, Error>] = [:]

    /// The patch drawn `mode`, keeping `kept`, loaded once for the class.
    static func drawn(_ mode: Mode, _ kept: Kept) throws -> Drawn {
        let key = "\(mode.rawValue)-\(kept.rawValue)"
        lock.lock()
        defer { lock.unlock() }
        if let found = Self.kept[key] { return try found.get() }
        let made = Result { () -> Drawn in
            let text = try String(contentsOf: movie, encoding: .utf8)
            let edited = text.replacingOccurrences(of: moving, with: with(mode, kept))
            guard edited.contains(with(mode, kept)) else { throw LivenError("the movie no longer says `\(moving)`") }
            let load = { try loadDrawing(text: edited, at: movie) }
            guard let s = (mode == .rebuilt ? try CageMorphing.withheld(load) : try load()) as? Scene else { throw LivenError("not a scene") }
            let bitmap = try LookBitmap(try s.image(at: time, scale: 1, ground: true))
            let w = bitmap.width
            let rows = (0 ..< bitmap.height).map { y in
                (0 ..< w).map { x -> Double in
                    let k = (y * w + x) * 4
                    return 0.2126 * Double(bitmap.bytes[k]) + 0.7152 * Double(bitmap.bytes[k + 1]) + 0.0722 * Double(bitmap.bytes[k + 2])
                }
            }
            return Drawn(bitmap: bitmap, rows: rows)
        }
        Self.kept[key] = made
        return try made.get()
    }

    func testTheMovieTakesTheBlendAndTheWithheldLoadTheRebuild() throws {
        let blended = try XCTUnwrap(try loadDrawing(scene: Self.movie) as? Scene)
        XCTAssertEqual(blended.cageMorphNotes, ["morph: patch/moving-joined blended on the GPU, 1 shape"])
        let rebuilt = try XCTUnwrap(try CageMorphing.withheld { try loadDrawing(scene: Self.movie) } as? Scene)
        XCTAssertFalse(rebuilt.morphsCages)
    }

    func testTheBlendAndTheRebuildAreOnePicture() throws {
        for kept in Kept.allCases {
            let comparison = LookComparison.compare(try Self.drawn(.blended, kept).bitmap, try Self.drawn(.rebuilt, kept).bitmap)
            XCTAssertTrue(comparison.passes, "\(kept)")
        }
    }

    func testEachIsTheStillPatchAtItsAmount() throws {
        for mode in [Mode.blended, .rebuilt] {
            for kept in Kept.allCases {
                let comparison = LookComparison.compare(try Self.drawn(.still, kept).bitmap, try Self.drawn(mode, kept).bitmap)
                XCTAssertTrue(comparison.passes, "\(mode), \(kept)")
            }
        }
    }

    /// The patch's box in the picture, which its border and its darkening stand inside.
    let patch = (x: 168 ... 232, y: 88 ... 152)

    /// How the occlusion darkens the patch drawn `mode` with its join: over the patch's box, its luminance with no
    /// occlusion less its luminance with it, the mean and the largest.
    func darkening(_ mode: Mode) throws -> (mean: Double, most: Double) {
        let lit = try Self.drawn(mode, .joinOnly).rows, dark = try Self.drawn(mode, .both).rows
        var sum = 0.0, most = 0.0, count = 0.0
        for y in patch.y {
            for x in patch.x {
                let d = lit[y][x] - dark[y][x]
                sum += d
                most = max(most, d)
                count += 1
            }
        }
        return (sum / count, most)
    }

    /// The moving patch keeps the occlusion it has at rest: its darkening is drawn while it moves, as deep at its
    /// deepest as the still patch's. The shares are those cast on the patch at rest, so over the bulge they are not
    /// the still patch's, and only the deepest darkening is held to it.
    func testTheOcclusionIsThereWhileThePatchMoves() throws {
        let still = try darkening(.still)
        XCTAssertGreaterThan(still.most, 2, "the still patch is darkened where the ball closes it in: \(still)")
        for mode in [Mode.blended, .rebuilt] {
            let moving = try darkening(mode)
            XCTAssertGreaterThan(moving.mean, 0, "\(mode): darkened by \(moving)")
            XCTAssertEqual(moving.most, still.most, accuracy: 0.25 * still.most, "\(mode): darkened by \(moving), the still patch by \(still)")
        }
    }

    /// The mesh a moving patch is drawn with, blended or smoothed again, carries the open shares cast on it at rest
    /// for the step it is drawn at, and no others.
    func testTheMovingMeshCarriesTheRestShares() throws {
        let text = try String(contentsOf: Self.movie, encoding: .utf8)
        for mode in [Mode.blended, .rebuilt] {
            let load = { try loadDrawing(text: text, at: Self.movie) }
            let s = try XCTUnwrap((mode == .rebuilt ? try CageMorphing.withheld(load) : try load()) as? Scene)
            let n = try XCTUnwrap(s.actors.indices.first { s.named["patch/moving-joined"] == .shape($0) }, "the joined patch")
            let (p, _) = try XCTUnwrap(s.framePose(s.actors[n], Self.time))
            let surface = try XCTUnwrap(s.formDrawn(n, p, at: Self.time, lens: s.formLens(at: Self.time))?.surface)
            XCTAssertEqual(surface.morph != nil, mode == .blended, "\(mode)")
            let rest = try XCTUnwrap(s.sized(n, step: surface.step)?.mesh.openShare, "the shares cast at rest")
            XCTAssertEqual(surface.mesh.openShare, rest, "\(mode)")
            if mode == .rebuilt {
                XCTAssertNotEqual(surface.mesh.positions, s.sized(n, step: surface.step)?.mesh.positions, "the patch has moved")
            } else {
                XCTAssertNotEqual(surface.amounts, [0], "the patch has moved")
            }
        }
    }

    /// The largest step in light between two neighboring pixels along row `y` from `x0` to `x1` of the patch drawn
    /// `mode`, keeping `kept`, and the luminance along it for a message.
    func step(_ mode: Mode, _ kept: Kept, row y: Int, from x0: Int, to x1: Int) throws -> (most: Double, seen: [Int]) {
        let line = Array(try Self.drawn(mode, kept).rows[y][x0 ... x1])
        let most = zip(line, line.dropFirst()).map { abs($1 - $0) }.max() ?? 0
        return (most, line.map { Int($0.rounded()) })
    }

    /// The patch's border on the side facing the light, crossed along rows through its middle and a little above and
    /// below it, the patch drawn with no occlusion: plain, it steps plainly, by 6 or more, where it is crossed square,
    /// 12 px above and below its middle; joined, it steps by no more than half that on the same row. (Through its
    /// middle the raised bump's border turns so fast that a meld of 6 px dips into it rather than smoothing it.)
    func testTheJoinIsThereWhileThePatchMoves() throws {
        for mode in Mode.allCases {
            for dy in [-12, 12] {
                let plain = try step(mode, .neither, row: 120 + dy, from: 150, to: 190)
                let joined = try step(mode, .joinOnly, row: 120 + dy, from: 150, to: 190)
                XCTAssertGreaterThanOrEqual(plain.most, 6, "\(mode) plain, \(dy) from the middle: \(plain.seen)")
                XCTAssertLessThanOrEqual(joined.most, 0.5 * plain.most, "\(mode) joined, \(dy) from the middle: \(joined.seen); plain \(plain.seen)")
            }
        }
    }
}
