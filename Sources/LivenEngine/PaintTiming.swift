import Foundation

/// What `liven timing` measures of the pictures painted on one thread: for each, where its time went and what it was
/// made of. A recorder is set for a thread with `during`, and the GPU painter writes into the one it finds there.
public final class PaintTiming {
    /// One picture's times, in milliseconds, and its counts.
    public struct Picture: Equatable {
        /// Building the plan: posing, and every item's marks.
        public var plan = 0.0
        /// Turning outlines into triangles.
        public var tessellate = 0.0
        /// Making textures and buffers and encoding the passes.
        public var encode = 0.0
        /// From the commit to the GPU's completion.
        public var gpu = 0.0
        /// Reading the picture back.
        public var readback = 0.0
        /// The items painted, by route, less those under an item that hides them.
        public var direct = 0, layered = 0
        /// How many of them were drawn from what the drawing's store keeps.
        public var kept = 0
        /// The pages layers were flattened in and the pages masks were counted in.
        public var layerPages = 0, clipPages = 0
        public var draws = 0, slots = 0, triangles = 0
        /// The meshes the picture asked the tessellation cache for, cut or found there: none for a picture of
        /// kept things alone.
        public var meshes = 0
        /// Of those, the meshes cut because the cache held none, and the meshes found there: a camera move that
        /// brings nothing to another scale step cuts none.
        public var cut = 0, found = 0
        /// The sets of masks whose coverage was painted for the picture's items to be drawn inside.
        public var clips = 0
        /// The surface draws the picture made, and the surfaces made while it was planned and painted: none for a
        /// surface that only turns.
        public var surfaces = 0, surfacesMade = 0
        /// The triangles of the surfaces it drew, each counted once a draw.
        public var surfaceTriangles = 0
        /// The casters drawn into the light's picture: none where it holds no lit surface or its light's picture
        /// was kept.
        public var lightCasters = 0
        /// The surface draws made into the picture's numbers, where it draws an edge line: none where it draws none.
        public var edgeSurfaces = 0

        public init() {}
    }

    /// The pictures painted under this recorder, oldest first.
    public private(set) var pictures: [Picture] = []
    /// How long the shaders took to compile, in milliseconds, where a picture under this recorder was the one that
    /// compiled them.
    public internal(set) var compile: Double?

    public init() {}

    package func record(_ picture: Picture) { pictures.append(picture) }

    private static let slot = "liven.paint-timing"

    /// The recorder set for this thread, nil where none is.
    package static var current: PaintTiming? { Thread.current.threadDictionary[slot] as? PaintTiming }

    /// `body` with `timing` recording the pictures the GPU painter makes on this thread.
    public static func during<T>(_ timing: PaintTiming, _ body: () throws -> T) rethrows -> T {
        let dictionary = Thread.current.threadDictionary
        let outer = dictionary[slot]
        dictionary[slot] = timing
        defer {
            if let outer { dictionary[slot] = outer } else { dictionary.removeObject(forKey: slot) }
        }
        return try body()
    }

    /// Milliseconds since `start`, a `DispatchTime.now().uptimeNanoseconds`.
    package static func since(_ start: UInt64) -> Double { Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000 }

    package static func now() -> UInt64 { DispatchTime.now().uptimeNanoseconds }

    /// The line `liven timing` prints for a picture at `t`: `cold` for the first picture of a moment and `warm`
    /// for one after it.
    /// With `moved`, the picture is one painted with a thing set down elsewhere, as the Stage paints a gesture.
    public static func line(at t: Double, warm: Bool, moved: Bool = false, _ p: Picture) -> String {
        let total = p.plan + p.tessellate + p.encode + p.gpu + p.readback
        return head(t, warm, moved: moved) + String(format: "%8.2f ms: plan %.2f, tessellate %.2f, encode %.2f, gpu %.2f, readback %.2f", total, p.plan, p.tessellate, p.encode, p.gpu, p.readback)
            + "; items: \(p.direct) direct, \(p.layered) layered, \(p.kept) kept; \(p.draws) draws, \(p.slots) slots, \(p.triangles) triangles, \(p.meshes) meshes (\(p.cut) cut, \(p.found) found); \(p.clips) clips in \(p.clipPages) pages, \(p.layerPages) layer pages; \(p.surfaces) surfaces of \(p.surfaceTriangles) triangles, \(p.surfacesMade) made, \(p.lightCasters) cast"
    }

    /// The line for the shaders' compile.
    public static func line(compile ms: Double) -> String { String(format: "shaders compiled in %.2f ms", ms) }

    private static func head(_ t: Double, _ warm: Bool, moved: Bool = false) -> String {
        String(format: "t = %.3f %@", t, moved ? "moved" : warm ? "warm" : "cold")
    }
}
