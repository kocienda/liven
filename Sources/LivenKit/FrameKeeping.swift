import Foundation

/// Whether a load keeps what a frame has worked out for that frame: a `let` that reads the time worked out once for a
/// use at each moment (`FrameLetMemo`). On by default; a test turns it off for the length of a body with `withheld`,
/// to compare a movie kept against the same movie not kept, value for value. Read on the loading thread when a
/// `Scene` is made and kept as `Scene.keepsFrames`, so frames drawn later on other threads follow the load's choice.
/// Nothing in the app or the command sets it.
enum FrameKeeping {
    private static let slot = "liven.frame-keeping-off"

    /// Whether keeping is on for a load made on this thread now.
    static var isOn: Bool { Thread.current.threadDictionary[slot] == nil }

    /// Runs `body` with keeping off for every load it makes on this thread.
    static func withheld<T>(_ body: () throws -> T) rethrows -> T {
        let dictionary = Thread.current.threadDictionary
        let outer = dictionary[slot]
        dictionary[slot] = true
        defer { if outer == nil { dictionary.removeObject(forKey: slot) } }
        return try body()
    }
}

/// How many `frame` formulas this thread has worked out (`Scene.runChain`) while a count is open, so a test can say
/// that a frame was drawn from what the load kept and worked nothing out. Nothing counts outside `counting`.
enum FormulaCount {
    private final class Box { var n = 0 }
    private static let slot = "liven.formula-count"

    /// One formula worked out, counted where a count is open on this thread.
    static func count() {
        (Thread.current.threadDictionary[slot] as? Box)?.n += 1
    }

    /// How many formulas `body` worked out on this thread.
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
