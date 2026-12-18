// What the app knows of a scene's bake without a window: which bake is the one that counts, how far it has got,
// what the window's toast says meanwhile, and when a drawing may be shown.

import Foundation
import LivenKit

/// A document's bake. A scene whose simulation is not yet worked out is read with its bake left for later and baked
/// off the main thread; each bake has a generation, and a newer edit's bake makes an older one's progress, end and
/// failure count for nothing. The window keeps the drawing it has until the new one is baked.
public struct Baking {
    /// The generation of the bake that counts: the last one started.
    public private(set) var generation = 0
    /// How far the bake that counts has got, from 0 to 1; nil while none is under way.
    public private(set) var share: Double?
    /// Why the bake that counts failed, in the engine's words; nil while it has not.
    public private(set) var failure: String?
    /// Play was pressed while the bake ran: the scene plays once its drawing is shown.
    public var playWaits = false

    public init() {}

    /// A bake started, which makes every one before it stale: its generation.
    public mutating func start() -> Int {
        generation += 1
        share = 0
        failure = nil
        return generation
    }

    /// Whether `generation` is the bake that counts.
    public func isCurrent(_ generation: Int) -> Bool { generation == self.generation }

    /// The bake `generation` has got as far as `f`; an older bake's progress changes nothing.
    public mutating func progress(_ f: Double, generation: Int) {
        guard isCurrent(generation), share != nil else { return }
        share = min(max(f, 0), 1)
    }

    /// The bake `generation` ended. True when it is the one that counts, whose drawing may now be shown.
    @discardableResult
    public mutating func finished(generation: Int) -> Bool {
        guard isCurrent(generation), share != nil else { return false }
        share = nil
        return true
    }

    /// The bake `generation` failed with the engine's `text`. True when it is the one that counts.
    @discardableResult
    public mutating func failed(_ text: String, generation: Int) -> Bool {
        guard isCurrent(generation), share != nil else { return false }
        share = nil
        failure = text
        return true
    }

    /// No bake counts any more: the document closed, or what was baking was dropped.
    public mutating func cancel() {
        generation += 1
        share = nil
        playWaits = false
    }

    /// Whether a bake is under way.
    public var running: Bool { share != nil }

    /// The line the window's toast shows while the bake runs; nil while none does.
    public var text: String? {
        share.map { "Working out the physics… \(Int(($0 * 100).rounded(.down)))%" }
    }

    /// The line the window's toast shows while the movie named `movie` is read past a moment: that it is being read
    /// and, while what is under way is a load, that a newer change to its files stops it and reads the movie again
    /// (`Settling.loading`), which a load of big work lets the user know before it ends. An edit made in the window
    /// is no such change: it is made on what the read shows, so it waits for the read to land.
    public static func reading(_ movie: String, load: Bool) -> String {
        load ? "Reading \(movie)… a newer change to its files stops this read and starts it again" : "Reading \(movie)…"
    }

    /// Whether a drawing may be shown: one with a simulation still to work out keeps the window on the one it has.
    public static func shouldInstall(_ drawing: Drawing) -> Bool { !drawing.needsBake }

    /// The largest simulation, things times steps, a drag's preview bakes before it draws: small enough to take
    /// milliseconds. A larger one previews unbaked, its simulated things where their acts put them.
    public static let previewLimit = 200_000

    /// Whether a drag's preview of `drawing` bakes it first.
    public static func previewBakes(_ drawing: Drawing) -> Bool { drawing.bakeSize <= previewLimit }
}
