import Foundation

/// What `liven timing --load` reads: the edit it loads after the cold load, and the line it prints for each load.
public enum LoadReading {
    /// A movie's text after one small edit, and the words that say what was edited.
    public struct Edit {
        public let text: String
        public let what: String
    }

    /// The movie's text with one use's number param made 1 larger: the first `[[shape]]` with `cast-member` whose `with`
    /// holds a number, its first number param by name. A movie with no such use has its first `[[shape]]`'s `at` x made 1
    /// larger instead, and one with neither is loaded as written, the edit saying so.
    public static func edit(_ text: String) throws -> Edit {
        var file = try SceneFile(text: text)
        let shapes = (file.value(at: SceneFile.Address([.key("shape")])) as? [Any]) ?? []
        for (k, any) in shapes.enumerated() {
            guard let shape = any as? [String: Any], shape["cast-member"] != nil,
                  let with = shape["with"] as? [String: Any] else { continue }
            for name in with.keys.sorted() {
                guard let raised = raised(with[name]) else { continue }
                let address = SceneFile.Address([.key("shape"), .index(k), .key("with"), .key(name)])
                try file.set(raised, at: address)
                return Edit(text: file.text, what: "shape[\(k)].with.\(name) + 1")
            }
        }
        if let first = shapes.first as? [String: Any], let at = first["at"] as? [Any], let x = raised(at.first) {
            try file.set(x, at: SceneFile.Address([.key("shape"), .index(0), .key("at"), .index(0)]))
            return Edit(text: file.text, what: "shape[0].at x + 1, no use with a number param")
        }
        return Edit(text: text, what: "no edit: no use with a number param and no shape at a written place")
    }

    /// A number made 1 larger in its own kind, or nil for anything else.
    private static func raised(_ value: Any?) -> Any? {
        if let n = value as? Int { return n + 1 }
        if let x = value as? Double { return x + 1 }
        return nil
    }

    /// One load's line: `load cold 5312 ms wall, 13390 ms processor (note)`.
    public static func line(_ label: String, wall: Double, processor: Double, note: String?) -> String {
        "load \(label) \(Int(wall.rounded())) ms wall, \(Int(processor.rounded())) ms processor" + (note.map { " (\($0))" } ?? "")
    }

    /// The line under a load's line, its phases in order, each its wall clock and its processor time (all cores added
    /// up) in whole milliseconds and the cores it kept busy, processor over wall:
    /// `  expand 768 wall, 5,210 processor, 6.8 busy   build 794 wall, 3,120 processor, 3.9 busy`. Nil where the load
    /// marked no phase, as a pile's does.
    public static func line(phases: [LoadPhases.Phase]) -> String? {
        if phases.isEmpty { return nil }
        return "  " + phases.map { phase in
            let busy = phase.wall > 0 ? String(format: "%.1f", phase.processor / phase.wall) : "–"
            return "\(phase.name) \(Bingo.formatted(phase.wall, "count")) wall, \(Bingo.formatted(phase.processor, "count")) processor, \(busy) busy"
        }.joined(separator: "   ")
    }
}
