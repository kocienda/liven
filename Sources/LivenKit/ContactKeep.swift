import CoreGraphics
import Foundation
import LivenEngine

/// The contact shadows a scene has worked out once their thing and floor stopped (`Scene.contactSettle`), each kept
/// for every later picture: what it draws then is what it drew the first time, so a warm picture of resting things
/// works none out. Read by frames on several threads at once, so behind a lock; two threads that ask for one at once
/// both work it out, and work out the same thing.
final class ContactKeep {
    typealias Contact = (path: CGPath, color: CGColor, on: Int?)

    private let lock = NSLock()
    /// Per owner, its kept contact, or nil kept where it draws none.
    private var kept: [Scene.Target: Contact?] = [:]

    /// The kept contact of `o`, worked out by `make` the first time it is asked.
    func answer(_ o: Scene.Target, _ make: () -> Contact?) -> Contact? {
        lock.lock()
        if let known = kept[o] {
            lock.unlock()
            return known
        }
        lock.unlock()
        let made = make()
        lock.lock()
        kept[o] = .some(made)
        lock.unlock()
        return made
    }

    /// Everything kept is dropped.
    func empty() {
        lock.lock()
        kept = [:]
        lock.unlock()
    }
}

/// How low and high each mesh stands over its floor, kept while it stands as it did: read once for a mesh at rest and
/// again only when its place, its bones, its floor's plane, the mesh drawn or a blended cage's amounts change. The
/// mesh is held and compared by reference, never by an `ObjectIdentifier`, which a freed mesh's successor may reuse.
/// Behind a lock, as `ContactKeep` is.
final class PatchHeights {
    typealias Heights = (low: Double, high: Double)

    private let lock = NSLock()
    private var kept: [Int: (mesh: SurfaceMesh, amounts: [Float], solid: Transform3, bones: SurfaceBones?, plane: Plane, heights: Heights?)] = [:]

    /// Mesh `n`'s heights, drawn as `mesh` at `amounts`, as it stands under `solid` and `bones` over `plane`, worked
    /// out by `make` where any of them has changed.
    func answer(_ n: Int, mesh: SurfaceMesh, amounts: [Float], solid: Transform3, bones: SurfaceBones?, plane: Plane, _ make: () -> Heights?) -> Heights? {
        lock.lock()
        if let known = kept[n], known.mesh === mesh, known.amounts == amounts, known.solid == solid, known.bones == bones, known.plane == plane {
            lock.unlock()
            return known.heights
        }
        lock.unlock()
        let made = make()
        lock.lock()
        kept[n] = (mesh, amounts, solid, bones, plane, made)
        lock.unlock()
        return made
    }
}

/// How many contact shadows were worked out on this thread, for a test.
enum ContactCount {
    private final class Box { var n = 0 }
    private static let slot = "liven.contact-count"

    /// One contact worked out, counted where a count is open on this thread.
    static func count() {
        (Thread.current.threadDictionary[slot] as? Box)?.n += 1
    }

    /// How many contacts `body` worked out on this thread.
    static func counting(_ body: () throws -> Void) rethrows -> Int {
        let dictionary = Thread.current.threadDictionary
        let box = Box()
        let outer = dictionary[slot]
        dictionary[slot] = box
        defer { dictionary[slot] = outer }
        try body()
        return box.n
    }
}
