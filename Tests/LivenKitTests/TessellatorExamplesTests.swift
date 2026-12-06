import CoreGraphics
import Foundation
@testable import LivenKit
import LivenEngine
import XCTest

/// The engine's tessellator over what the movie language hands it: every outline of every example.
final class TessellatorExamplesTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// The summed area of a result's triangles: the area they cover, where none overlaps another.
    func area(_ triangles: [Tessellator.Point]) -> Double {
        XCTAssertEqual(triangles.count % 3, 0)
        var sum = 0.0
        for i in stride(from: 0, to: triangles.count - 2, by: 3) {
            let a = triangles[i], b = triangles[i + 1], c = triangles[i + 2]
            sum += abs(Double((b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x))) / 2
        }
        return sum
    }

    /// The area a path fills by `rule`, by Core Graphics' own geometry: its normalized outline's subpaths, each
    /// an area by the shoelace sum, a hole turning the other way round from what it is cut from. The curves are
    /// cut into chords at `tolerance` first, as the tessellator cuts them, so the two measure one polygon.
    func filled(_ path: CGPath, _ rule: CGPathFillRule, tolerance: Double = 0.01) -> Double {
        let chords = CGMutablePath()
        for line in Tessellator.flatten(path, tolerance: tolerance) {
            chords.addLines(between: line)
            chords.closeSubpath()
        }
        var sum = 0.0
        for line in Tessellator.flatten(chords.normalized(using: rule), tolerance: tolerance) {
            for i in 0..<line.count {
                let a = line[i], b = line[(i + 1) % line.count]
                sum += Double(a.x * b.y - b.x * a.y) / 2
            }
        }
        return abs(sum)
    }

    /// Every outline of every example, as it stands at a few moments of its movie, is cut into slabs that each
    /// hold an even number of edges, and gives triangles where a filled shape's outline has area.
    func testEveryExampleOutline() throws {
        let examples = package.appendingPathComponent("Examples").standardizedFileURL
        var movies: [URL] = []
        let walk = FileManager.default.enumerator(at: examples, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles])!
        for case let url as URL in walk {
            if url.lastPathComponent == "props" { walk.skipDescendants(); continue }
            guard ["liven", "toml"].contains(url.pathExtension), !CastMemberFile.isCastMember(url) else { continue }
            movies.append(url.standardizedFileURL)
        }
        XCTAssertGreaterThan(movies.count, 30)
        Tessellator.oddSlabs = 0
        var outlines = 0
        for movie in movies.sorted(by: { $0.path < $1.path }) {
            guard let scene = try loadDrawing(scene: movie) as? Scene else { continue }
            let last = Double(max(0, scene.frames - 1)) / scene.env.fps
            for n in scene.actors.indices {
                guard let outlined = scene.actors[n].shape as? Outlined else { continue }
                // Where it stands last, else part way through, for a thing that has left by the end.
                guard let (path, rule) = [last, last / 2, last / 4, 0].lazy.compactMap({ scene.frameOutline(n, $0) }).first else { continue }
                let odd = Tessellator.oddSlabs
                let triangles = Tessellator.fill(path, rule: rule, tolerance: 0.1)
                outlines += 1
                XCTAssertEqual(Tessellator.oddSlabs, odd, "\(movie.lastPathComponent): `\(scene.actors[n].name)` (shape \(n)) has a slab with an odd count of edges")
                let box = path.boundingBoxOfPath
                let expected = filled(path, rule, tolerance: 0.1)
                if outlined.paint.fill != nil, !box.isNull, expected > 1 {
                    XCTAssertFalse(triangles.isEmpty, "\(movie.lastPathComponent): `\(scene.actors[n].name)` (shape \(n)) fills \(expected) and gave no triangles")
                    XCTAssertEqual(area(triangles), expected, accuracy: max(1, expected * 0.02), "\(movie.lastPathComponent): `\(scene.actors[n].name)` (shape \(n))")
                }
            }
        }
        XCTAssertGreaterThan(outlines, 1000)
        XCTAssertEqual(Tessellator.oddSlabs, 0)
    }
}
