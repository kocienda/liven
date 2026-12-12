import XCTest
import CoreGraphics
import LivenEngine
@testable import LivenKit

/// Art under a cover (`Fixtures/covered/`): a ball with a disc of art on its front and a cap over the disc, at four
/// sizes and four headings, under an orthographic camera, a camera facing the frame and the same camera in a very
/// deep world. With no cap the disc is seen whole; under the cap none of it is, however close to the ball the cap
/// stands; and under a cap that is faded it shows through. Each is held by counting the picture's pixels.
final class CoveredArtTests: XCTestCase {
    let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/covered")

    /// The fixture's movies: one sheet under each camera and world.
    static let movies = ["flat", "camera", "deep"]
    /// The sheet's rows, the px the ball is across, and its columns, the degrees each use is turned about y.
    static let sizes = [300, 150, 60, 20], headings = [0, 40, 65, 80]
    /// Where the rows part on the picture, top to bottom; a column is 360 px wide.
    static let rowEdges = [0, 360, 555, 653, 720]
    /// The cap's standoff the movies are written at, px of the picture: well off the ball.
    static let wellOff = 3.0

    /// A movie's text with every use's `gap`, `capped` and `fade` written again.
    func text(_ movie: String, gap: Double, capped: Bool = true, fade: Double = 1) throws -> String {
        let written = "gap = 3, capped = 1, fade = 1"
        let text = try String(contentsOf: folder.appendingPathComponent("\(movie).liven"), encoding: .utf8)
        XCTAssertEqual(text.components(separatedBy: written).count - 1, Self.sizes.count * Self.headings.count, "\(movie).liven writes every use's params alike")
        return text.replacingOccurrences(of: written, with: "gap = \(gap), capped = \(capped ? 1 : 0), fade = \(fade)")
    }

    func scene(_ movie: String, gap: Double, capped: Bool = true, fade: Double = 1) throws -> Scene {
        let at = folder.appendingPathComponent("\(movie).liven")
        return try XCTUnwrap(try loadDrawing(text: try text(movie, gap: gap, capped: capped, fade: fade), at: at) as? Scene)
    }

    /// Whether a pixel shows the art. The disc is blue and nothing else is: in the ball's color, the cap's and the
    /// ground's, and so in any blend of them, blue stands no more than 11 over green, and in the disc's 231 over it.
    /// A pixel a quarter covered by the disc passes.
    static func showsArt(_ r: UInt8, _ g: UInt8, _ b: UInt8) -> Bool {
        Int(b) - max(Int(r), Int(g)) > 30
    }

    /// The pixels of the picture that show the art, counted for each use: a row a size, a column a heading.
    func artSeen(_ s: Scene) throws -> [[Int]] {
        let bitmap = try LookBitmap(try s.image(at: 0, scale: 1, ground: true))
        XCTAssertEqual(bitmap.width, 1440)
        var counts = Array(repeating: Array(repeating: 0, count: Self.headings.count), count: Self.sizes.count)
        for row in Self.sizes.indices {
            for y in Self.rowEdges[row] ..< Self.rowEdges[row + 1] {
                for x in 0 ..< bitmap.width {
                    let i = (y * bitmap.width + x) * 4
                    if Self.showsArt(bitmap.bytes[i], bitmap.bytes[i + 1], bitmap.bytes[i + 2]) { counts[row][x / 360] += 1 }
                }
            }
        }
        return counts
    }

    /// The pixels a disc covers where it faces the viewer whole: it is 0.3 of the ball across.
    static func discArea(size: Int) -> Double {
        let across = 0.3 * Double(size)
        return .pi * across * across / 4
    }

    func testTheMoviesLoadAndCheck() throws {
        for movie in Self.movies {
            let s = try XCTUnwrap(try loadDrawing(scene: folder.appendingPathComponent("\(movie).liven")) as? Scene)
            XCTAssertEqual(s.actors.filter { $0.shape is MeshShape }.count, 2 * Self.sizes.count * Self.headings.count, "\(movie): a ball and a cap a use")
            XCTAssertEqual(s.planeNotes, [], movie)
            XCTAssertEqual(s.rigNotes, [], movie)
        }
    }

    func testWithNoCapTheDiscIsSeenWhole() throws {
        for movie in Self.movies {
            let seen = try artSeen(try scene(movie, gap: Self.wellOff, capped: false))
            for (row, size) in Self.sizes.enumerated() {
                for (column, heading) in Self.headings.enumerated() {
                    let whole = Self.discArea(size: size) * cos(Double(heading) * .pi / 180)
                    let here = "\(movie), \(size) px, headed \(heading): \(seen[row][column]) px of about \(Int(whole))"
                    XCTAssertGreaterThan(seen[row][column], 0, here)
                    // Under the flat lens a turned disc is narrowed by the cosine of its heading; at 80 degrees part
                    // of it is past the ball's edge, so there it is only asked to show. A camera sees the ball's
                    // front larger than the flat lens does and less of its side, so under one the disc is measured
                    // facing the viewer alone, and more loosely.
                    guard heading < 80, movie == "flat" || heading == 0 else { continue }
                    // A small disc's edge pixels are a large share of it, so it is held more loosely.
                    let slack = (size >= 150 ? 0.1 : size >= 60 ? 0.25 : 0.6) + (movie == "flat" ? 0 : 0.15)
                    XCTAssertEqual(Double(seen[row][column]), whole, accuracy: slack * whole + 2, here)
                }
            }
        }
    }

    /// How far off the ball the cap stands, px of the picture, from well off it to a hundredth of a px. None is
    /// farther than `wellOff`: a cap that stands much farther off the smallest ball no longer reaches over the disc
    /// at the ball's edge, and the disc is seen past it.
    static let standoffs = [3, 1.5, 1, 0.5, 0.1, 0.05, 0.01]

    /// Art is painted only where its own surface is the nearest: under the cap, none of the disc is seen at any
    /// size, heading, world or standoff, in a picture painted from nothing and in the next, painted from what the
    /// first kept.
    func testUnderACapNoneOfTheDiscIsSeen() throws {
        let none = Self.sizes.map { _ in Self.headings.map { _ in 0 } }
        for movie in Self.movies {
            for gap in Self.standoffs {
                let s = try scene(movie, gap: gap)
                let here = "\(movie), cap \(gap) px off: px of the disc seen, by size \(Self.sizes) and in each by heading \(Self.headings)"
                XCTAssertEqual(try artSeen(s), none, here)
                XCTAssertEqual(try artSeen(s), none, "\(here), painted again")
            }
        }
    }

    /// The cap is painted after the disc. Faded, it is laid over the ball and the disc alike, so the disc shows
    /// through it: where the cap covers the disc whole, facing the viewer, about as much of it as with no cap.
    func testUnderAFadedCapTheDiscShowsThrough() throws {
        for movie in Self.movies {
            let bare = try artSeen(try scene(movie, gap: Self.wellOff, capped: false))
            for gap in [Self.wellOff, 0.1] {
                let seen = try artSeen(try scene(movie, gap: gap, fade: 0.3))
                for (row, size) in Self.sizes.enumerated() {
                    let here = "\(movie), cap \(gap) px off and faded, \(size) px: \(seen[row][0]) px of \(bare[row][0])"
                    // A pixel the disc half covers no longer reads as art once the cap is laid over it, and a small
                    // disc's edge pixels are a large share of it.
                    let slack = size >= 150 ? 0.15 : size >= 60 ? 0.25 : 0.5
                    XCTAssertEqual(Double(seen[row][0]), Double(bare[row][0]), accuracy: slack * Double(bare[row][0]) + 2, here)
                }
            }
        }
    }
}
