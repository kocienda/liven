import Foundation

/// A cage: control points and faces of any arrangement, the mesh a smooth surface of any topology is made from. A
/// face is three or more corners, each a point by its index, in the order that runs counter-clockwise seen from the
/// surface's outside; an edge used by one face alone is an open border, so a sheet, a hole and a tube's open end are
/// all cages. An edge may be marked a crease, which the smoothing keeps sharp.
///
/// It knows nothing of how a member writes it. The arrangement, its faces and creases, is read and checked once and
/// kept apart from the points (`Cage.Arrangement`), so a cage whose points move keeps the arrangement it had.
public struct Cage: Equatable, Sendable {
    /// Where each control point stands, in the surface's own space.
    public var points: [Point3]
    /// The faces, the creases and the topology they give, which the points do not change.
    public let arrangement: Arrangement

    /// The faces and creases checked and their topology built; a refusal names the face or edge at fault.
    public init(points: [Point3], faces: [[Int]], creases: [Edge] = []) throws {
        self.points = points
        arrangement = try Arrangement(pointCount: points.count, faces: faces, creases: creases)
    }

    /// The same arrangement over other points, as many as it was made for.
    public init(points: [Point3], arrangement: Arrangement) throws {
        guard points.count == arrangement.pointCount else {
            throw LivenError("a cage made for \(arrangement.pointCount) points was given \(points.count)")
        }
        self.points = points
        self.arrangement = arrangement
    }

    /// An edge between two points, either way round: `a` the lesser index.
    public struct Edge: Hashable, Comparable, Sendable, CustomStringConvertible {
        public let a: Int
        public let b: Int

        public init(_ p: Int, _ q: Int) {
            a = min(p, q)
            b = max(p, q)
        }

        public static func < (l: Edge, r: Edge) -> Bool { (l.a, l.b) < (r.a, r.b) }
        public var description: String { "\(a)–\(b)" }
    }

    /// The faces and creases of a cage and what they give: its edges, the faces each edge borders and each point's
    /// ring of neighbors in order round it. Equal, and hashed, by the point count, the faces, the creases and the
    /// corners alone, since the rest is worked out from them.
    public struct Arrangement: Hashable, Sendable {
        public let pointCount: Int
        public let faces: [[Int]]
        /// The edges marked sharp, in order.
        public let creases: [Edge]
        /// The points held where they stand at every level, in order: a point of three sharp edges or more is one of
        /// its own, and these besides. A cage cut along a chart's seams holds the points where a seam turns a corner.
        public let corners: [Int]
        /// Each point's corner mark.
        public let cornered: [Bool]

        /// Every edge, in the order the faces first name them.
        public let edges: [Edge]
        /// The faces on each edge, one for a border and two for an inner edge.
        public let edgeFaces: [[Int]]
        /// Each edge's crease mark, by its index in `edges`.
        public let edgeCreased: [Bool]
        /// Each face's edges, the `k`th the one from its corner `k` to corner `k + 1`.
        public let faceEdges: [[Int]]
        /// Each point's ring: its neighbors round it, counter-clockwise seen from outside, and the faces between them,
        /// `faces[i]` lying between `neighbors[i]` and `neighbors[i + 1]`. Empty for a point no face names.
        public let rings: [Ring]

        /// A point's neighbors and faces in order round it. A closed ring has a face between its last neighbor and its
        /// first, as many faces as neighbors; an open one, at a border, has one face fewer, its ends the two border
        /// neighbors.
        public struct Ring: Equatable, Sendable {
            public let neighbors: [Int]
            public let faces: [Int]
            public var isOpen: Bool { faces.count < neighbors.count }
        }

        /// Whether an edge, by index, lies on an open border.
        public func isBorder(_ edge: Int) -> Bool { edgeFaces[edge].count == 1 }

        /// The edge between two points, by index, if they share one.
        public func edge(_ p: Int, _ q: Int) -> Int? { edgeIndex[Edge(p, q)] }

        private let edgeIndex: [Edge: Int]

        public init(pointCount: Int, faces: [[Int]], creases: [Edge] = [], corners: [Int] = []) throws {
            try Self.checkFaces(faces, pointCount: pointCount)
            let built = try Self.edges(of: faces)
            var creased = [Bool](repeating: false, count: built.edges.count)
            for crease in creases {
                guard let e = built.index[crease] else { throw LivenError("a cage's crease \(crease) is no edge of its faces") }
                creased[e] = true
            }
            var held = [Bool](repeating: false, count: pointCount)
            for p in corners {
                guard p >= 0, p < pointCount else {
                    throw LivenError("a cage's corner names point \(p), and the cage has points 0 to \(pointCount - 1)")
                }
                held[p] = true
            }
            self.pointCount = pointCount
            self.faces = faces
            self.creases = Array(Set(creases)).sorted()
            self.corners = Array(Set(corners)).sorted()
            cornered = held
            edges = built.edges
            edgeFaces = built.faces
            edgeCreased = creased
            faceEdges = built.faceEdges
            edgeIndex = built.index
            rings = try Self.rings(of: faces, pointCount: pointCount)
        }

        public static func == (l: Arrangement, r: Arrangement) -> Bool {
            l.pointCount == r.pointCount && l.faces == r.faces && l.creases == r.creases && l.corners == r.corners
        }

        public func hash(into hasher: inout Hasher) {
            hasher.combine(pointCount)
            hasher.combine(faces)
            hasher.combine(creases)
            hasher.combine(corners)
        }

        /// A face of three or more corners, each a point of the cage, none twice.
        private static func checkFaces(_ faces: [[Int]], pointCount: Int) throws {
            guard !faces.isEmpty else { throw LivenError("a cage needs at least one face") }
            for (f, face) in faces.enumerated() {
                guard face.count >= 3 else {
                    throw LivenError("a cage's face \(f) has \(face.count) corners, and a face needs at least 3")
                }
                for corner in face where corner < 0 || corner >= pointCount {
                    throw LivenError("a cage's face \(f) names point \(corner), and the cage has points 0 to \(pointCount - 1)")
                }
                guard Set(face).count == face.count else {
                    throw LivenError("a cage's face \(f) names a point twice: \(face)")
                }
            }
        }

        /// Every edge with its faces, each edge on at most two faces that run it opposite ways, so the faces agree on
        /// which side is outside.
        private static func edges(of faces: [[Int]]) throws
            -> (edges: [Edge], faces: [[Int]], faceEdges: [[Int]], index: [Edge: Int]) {
            var edges: [Edge] = [], edgeFaces: [[Int]] = [], index: [Edge: Int] = [:]
            var runs: [Edge: Int] = [:]
            var faceEdges: [[Int]] = []
            for (f, face) in faces.enumerated() {
                var own: [Int] = []
                for k in face.indices {
                    let p = face[k], q = face[(k + 1) % face.count], edge = Edge(p, q)
                    let e: Int
                    if let known = index[edge] {
                        e = known
                        guard edgeFaces[e].count < 2 else {
                            throw LivenError("a cage's edge \(edge) is on three or more faces: \(edgeFaces[e] + [f])")
                        }
                        guard runs[edge] != (p < q ? 1 : -1) else {
                            throw LivenError("a cage's faces \(edgeFaces[e][0]) and \(f) run edge \(edge) the same way, so they disagree on which side is outside")
                        }
                        edgeFaces[e].append(f)
                    } else {
                        e = edges.count
                        index[edge] = e
                        edges.append(edge)
                        edgeFaces.append([f])
                        runs[edge] = p < q ? 1 : -1
                    }
                    own.append(e)
                }
                faceEdges.append(own)
            }
            return (edges, edgeFaces, faceEdges, index)
        }

        /// Each point's ring, walked face to face across the edges round it. A point whose faces make more than one
        /// fan, two surfaces touching at a point, is refused: it has no one ring to smooth by.
        private static func rings(of faces: [[Int]], pointCount: Int) throws -> [Ring] {
            // Each corner of each face: the point before it and the point after it, counter-clockwise round the face.
            var corners = [[(face: Int, before: Int, after: Int)]](repeating: [], count: pointCount)
            for (f, face) in faces.enumerated() {
                for k in face.indices {
                    corners[face[k]].append((f, face[(k + face.count - 1) % face.count], face[(k + 1) % face.count]))
                }
            }
            return try corners.enumerated().map { p, round in try ring(of: p, corners: round) }
        }

        /// One point's ring. Round a point counter-clockwise, a face's `after` neighbor comes before its `before`, and
        /// the next face is the one whose `after` is this face's `before`.
        private static func ring(of p: Int, corners: [(face: Int, before: Int, after: Int)]) throws -> Ring {
            guard !corners.isEmpty else { return Ring(neighbors: [], faces: []) }
            var byAfter: [Int: Int] = [:]
            for (c, corner) in corners.enumerated() { byAfter[corner.after] = c }
            let befores = Set(corners.map(\.before))
            // An open ring starts at the face whose `after` edge has no face beyond it.
            let start = corners.indices.first { !befores.contains(corners[$0].after) } ?? 0
            var neighbors = [corners[start].after], ringFaces: [Int] = []
            var c = start, seen = 0
            while true {
                ringFaces.append(corners[c].face)
                seen += 1
                let next = corners[c].before
                guard let following = byAfter[next], following != start else {
                    if byAfter[next] == nil { neighbors.append(next) }
                    break
                }
                guard seen < corners.count else { break }
                neighbors.append(next)
                c = following
            }
            guard seen == corners.count else {
                throw LivenError("a cage's point \(p) joins faces that make more than one fan round it, \(corners.map(\.face)), so the surface touches itself there")
            }
            return Ring(neighbors: neighbors, faces: ringFaces)
        }
    }
}
