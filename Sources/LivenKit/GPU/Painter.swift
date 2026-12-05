import Foundation

/// Which painter makes a picture: Core Graphics, the default and the reference, or the GPU painter, written in
/// Metal. It is one switch for the whole process, read where a drawing is asked for an image and nowhere else, so
/// everything that asks for a picture follows it with no change of its own.
public enum Painter: String, CaseIterable, Sendable {
    /// Core Graphics, on the calling thread.
    case coreGraphics = "cg"
    /// Metal.
    case gpu

    /// The environment variable that sets the process's painter where nothing else has: `gpu` for the GPU painter,
    /// anything else for Core Graphics.
    public static let variable = "LIVEN_PAINTER"

    private static let slot = "liven.painter"
    private static let lock = NSLock()
    private static var chosen: Painter?

    /// The painter a picture asked for on this thread is made by: the one `during` set for this thread, else the
    /// one `use` set for the process, else the environment's, else Core Graphics. It is read once, on the thread
    /// that asks for the picture; nothing a paint hands to another thread reads it again.
    public static var current: Painter {
        if let name = Thread.current.threadDictionary[slot] as? String, let painter = Painter(rawValue: name) { return painter }
        lock.lock()
        defer { lock.unlock() }
        return chosen ?? fromEnvironment
    }

    /// The painter the environment names.
    public static let fromEnvironment = named(in: ProcessInfo.processInfo.environment)

    /// The painter `environment` names: the GPU painter where `LIVEN_PAINTER` is `gpu`, else Core Graphics.
    public static func named(in environment: [String: String]) -> Painter {
        environment[variable] == Painter.gpu.rawValue ? .gpu : .coreGraphics
    }

    /// Sets the process's painter, for every thread that has none of its own; nil puts back the environment's.
    public static func use(_ painter: Painter?) {
        lock.lock()
        chosen = painter
        lock.unlock()
    }

    /// `body` with `painter` the painter of the pictures asked for on this thread, restored to what it was after.
    /// Kept per thread, as `Cores.splitting` keeps its workers, so two painters are compared without touching the
    /// process's.
    public static func during<T>(_ painter: Painter, _ body: () throws -> T) rethrows -> T {
        let dictionary = Thread.current.threadDictionary
        let outer = dictionary[slot]
        dictionary[slot] = painter.rawValue
        defer {
            if let outer { dictionary[slot] = outer } else { dictionary.removeObject(forKey: slot) }
        }
        return try body()
    }
}
