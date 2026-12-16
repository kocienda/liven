import Foundation
import LivenEngine

/// The cages the cage tests share.
enum CageShapes {
    /// A cube 2 on a side about the origin, its faces counter-clockwise seen from outside.
    static let cubePoints = [Point3(-1, -1, -1), Point3(1, -1, -1), Point3(1, 1, -1), Point3(-1, 1, -1),
                             Point3(-1, -1, 1), Point3(1, -1, 1), Point3(1, 1, 1), Point3(-1, 1, 1)]
    static let cubeFaces = [[0, 3, 2, 1], [4, 5, 6, 7], [0, 1, 5, 4], [2, 3, 7, 6], [1, 2, 6, 5], [0, 4, 7, 3]]
    /// The cube's top face's four edges.
    static let cubeTopEdges = [Cage.Edge(4, 5), Cage.Edge(5, 6), Cage.Edge(6, 7), Cage.Edge(7, 4)]
    /// Every edge of the cube.
    static let cubeEdges = cubeTopEdges + [Cage.Edge(0, 1), Cage.Edge(1, 2), Cage.Edge(2, 3), Cage.Edge(3, 0),
                                           Cage.Edge(0, 4), Cage.Edge(1, 5), Cage.Edge(2, 6), Cage.Edge(3, 7)]

    /// A sheet of `n` by `n` quads on the plane z = 0, facing +z, its points row by row from the bottom left, less
    /// the quads `gone` names, counted row by row from the bottom left.
    static func sheet(_ n: Int, leaving gone: Set<Int> = []) -> (points: [Point3], faces: [[Int]]) {
        var points: [Point3] = []
        for y in 0...n { for x in 0...n { points.append(Point3(Double(x), Double(y), 0)) } }
        var faces: [[Int]] = []
        for y in 0..<n {
            for x in 0..<n where !gone.contains(y * n + x) {
                let a = y * (n + 1) + x
                faces.append([a, a + 1, a + n + 2, a + n + 1])
            }
        }
        return (points, faces)
    }

    /// A pentagon fanned into a middle point by three triangles and a quad and a pentagon beside them, faces of three,
    /// four and five corners in one cage, on the plane z = 0.
    static func mixed() -> (points: [Point3], faces: [[Int]]) {
        var points = (0..<6).map { k in Point3(cos(Double(k) * .pi / 3), sin(Double(k) * .pi / 3), 0) }
        points.append(Point3(0, 0, 0))
        // 7, 8 and 9 stand outside the edge from 0 to 1, making a pentagon with it.
        points += [Point3(1.6, 0.3, 0), Point3(1.3, 1.1, 0), Point3(0.8, 1.6, 0)]
        let faces = [[6, 0, 1], [6, 1, 2], [6, 2, 3], [6, 3, 4, 5], [6, 5, 0], [0, 7, 8, 9, 1]]
        return (points, faces)
    }

    /// A nose-sized cage: the cube subdivided twice, 98 points, squeezed to a nose's proportions, 1 tall, 0.55 wide
    /// and 0.65 deep, and jostled so no two of its faces agree.
    static func nose() throws -> Cage {
        let cube = try Cage(points: cubePoints, faces: cubeFaces)
        let fine = CageMap.subdivided(cube, levels: 2)
        let squeezed = fine.points.map { Point3(0.275 * $0.x, 0.5 * $0.y, 0.325 * $0.z) }
        return try Cage(points: jostled(squeezed, by: 0.04), arrangement: fine.arrangement)
    }

    /// Points `amount` off where they stand, each by a fixed pseudo-random step, the same on every run.
    static func jostled(_ points: [Point3], by amount: Double, seed: UInt64 = 7) -> [Point3] {
        var state = seed
        func next() -> Double {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return Double(state >> 11) / Double(1 << 53) * 2 - 1
        }
        return points.map { Point3($0.x + amount * next(), $0.y + amount * next(), $0.z + amount * next()) }
    }
}
