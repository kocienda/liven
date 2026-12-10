import CoreGraphics
import Foundation
@testable import LivenKit
import XCTest

/// That the GPU painter has something to paint of everything: every kind stands in a movie the painters are
/// compared on, and every one of those movies plans at any moment.
final class PainterCoverageTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// The movie files of the examples and of the painter's own looks.
    func movies() throws -> [URL] {
        var out: [URL] = []
        for folder in ["Examples", "Looks/painter"] {
            let walk = try XCTUnwrap(FileManager.default.enumerator(at: package.appendingPathComponent(folder), includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]))
            for case let url as URL in walk {
                if url.lastPathComponent == "props" { walk.skipDescendants(); continue }
                guard ["liven", "toml"].contains(url.pathExtension), !CastMemberFile.isCastMember(url) else { continue }
                out.append(url.standardizedFileURL)
            }
        }
        // And every other movie a look draws as it is written, with no style, styles or bindings handed in: the
        // fixtures' sheets among them.
        for look in try LookSet(contentsOf: package.appendingPathComponent("Looks/looks.toml")).looks {
            guard case .movie(let m) = look.source, m.style == nil, m.styles == nil, m.bind == nil else { continue }
            let url = m.file.standardizedFileURL
            if !out.contains(url) { out.append(url) }
        }
        return out.sorted { $0.path < $1.path }
    }

    /// The kind a shape was written as.
    func kind(of shape: Shape) -> String {
        switch shape {
        case is Pill: "pill"
        case is Page: "page"
        case is Mark: "mark"
        case is Wave: "wave"
        case is Crop: "crop"
        case is Window: "window"
        case is Laptop: "laptop"
        case let block as Block: block.disc ? "disc" : "rect"
        case is PathShape: "path"
        case is LineShape: "line"
        case is LimbShape, is LimbForm: "limb"
        case is BallShape: "ball"
        case is BlockShape: "block"
        case is MeshShape: "mesh"
        case is ReliefShape: "relief"
        case is RegionShape: "region"
        case is RouteShape: "route"
        case is ArcShape: "arc"
        case is PolygonShape: "polygon"
        case is StarShape: "star"
        case is Symbol: "symbol"
        case is Word: "text"
        case is LivenKit.Picture: "picture"
        default: "\(type(of: shape))"
        }
    }

    func testEveryKindStandsInAMovieAndEveryMoviePlansAtAnyMoment() throws {
        let movies = try movies()
        XCTAssertGreaterThan(movies.count, 35)
        var seen: Set<String> = []
        let lock = NSLock()
        try eachAtOnce(movies) { movie in
            guard let scene = try loadDrawing(scene: movie) as? Scene else { return }
            let kinds = Set(scene.actors.compactMap { $0.shape.map(kind(of:)) })
            lock.lock()
            seen.formUnion(kinds)
            lock.unlock()
            let times = scene.schedule.stills.map(\.time) + (0 ..< 8).map { scene.until * Double($0) / 7 }
            for t in times {
                let plan = try scene.plan(at: t, scale: 1, ground: true)
                XCTAssertEqual(plan.routes.direct + plan.routes.layered, plan.items.count, "\(movie.lastPathComponent) at \(t)")
            }
        }
        // A crop plays a capture, which no movie in the tree carries; `GPUPainterTests.testKinds` makes one. A route
        // is drawn nowhere, so it gives a painter nothing to compare; `RouteSceneTests` hold it.
        let named = Set(ShapeKinds.all.map(\.name)).subtracting(["crop", "route"])
        XCTAssertEqual(named.subtracting(seen), [], "kinds in no movie the painters are compared on")
        XCTAssertEqual(seen.subtracting(ShapeKinds.all.map(\.name)), [], "shapes of a kind this test cannot name")
    }
}
