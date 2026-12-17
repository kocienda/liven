import Foundation

/// One step of a kind of subject, as data: its name, where it stands, whether it ends at a stop for the user, whether
/// it holds a raw stop inside it, where the user looks at a first form raw before any stranger does, and whether it
/// builds on the model file.
public struct Step: Hashable, CustomStringConvertible {
    public var name: String
    public var number: Int
    public var asksUser: Bool
    /// The step holds a raw stop: the user's `raw` word is taken here and nowhere else, is tied to the subject's stay
    /// at the step, and the step's gate wants it.
    public var raw: Bool
    public var builds: Bool
    /// How a state line writes it: the name capitalized unless the kind says otherwise.
    public var title: String
    /// The page that says how it is done.
    public var page: String

    public var description: String { title }
}

/// A kind of subject: the steps it goes through, in order. The core reads this table and knows nothing else of what a
/// step is for; a step's gate is looked up by its kind and name.
public struct Kind: Equatable {
    public var name: String
    public var steps: [Step]

    init(name: String, steps: [(String, asks: Bool, builds: Bool)], raw: Set<String> = [], titles: [String: String] = [:], page: String? = nil) {
        self.name = name
        self.steps = steps.enumerated().map {
            let step = $0.element.0
            return Step(name: step, number: $0.offset + 1, asksUser: $0.element.asks, raw: raw.contains(step), builds: $0.element.builds,
                        title: titles[step] ?? step.prefix(1).uppercased() + step.dropFirst(), page: page ?? "parts/steps/\(step).md")
        }
    }

    public static func == (a: Kind, b: Kind) -> Bool { a.name == b.name }

    /// A part of a creature, made by the nine steps of `parts/README.md`. It stops for the user five times, at the end
    /// of Visualize, Design, Block, Vary and Close, and has two raw stops, where the user looks at a first form before
    /// any stranger does: the maquette in Visualize and the block-in in Block.
    public static let part = Kind(name: "part", steps: [
        ("gather", asks: false, builds: false),
        ("look", asks: false, builds: false),
        ("measure", asks: false, builds: false),
        ("visualize", asks: true, builds: false),
        ("design", asks: true, builds: false),
        ("block", asks: true, builds: true),
        ("refine", asks: false, builds: true),
        ("vary", asks: true, builds: true),
        ("close", asks: true, builds: true),
    ], raw: ["visualize", "block"])

    /// A region's map, `parts/<region>.map.md`, the subject `<region>.map`: written once and approved by the user, then
    /// looked at whole twice, when every bone part has passed Block and when every part has passed Vary, the user
    /// asked each time. Each stop's page is `parts/steps/map.md`, and its gates are `MapGates`. It has no raw stop.
    public static let map = Kind(name: "map", steps: [
        ("map", asks: true, builds: false),
        ("skeleton", asks: true, builds: false),
        ("whole", asks: true, builds: false),
    ], titles: ["skeleton": "Skeleton look", "whole": "Whole look"], page: "parts/steps/map.md")

    public static let all = [part, map]

    public static func named(_ name: String) -> Kind? { all.first { $0.name == name } }

    /// The kind a subject's name says: `<region>.map` is a map, and every other name a part.
    public static func of(subject name: String) -> Kind { name.hasSuffix(".map") ? .map : .part }

    /// A step by its name or its title, in any case.
    public func step(named name: String) -> Step? {
        let asked = name.lowercased()
        return steps.first { $0.name == asked || $0.title.lowercased() == asked }
    }

    public func step(_ name: String) -> Step {
        guard let step = step(named: name) else { preconditionFailure("the kind \(self.name) has no step \(name)") }
        return step
    }

    public func next(after step: Step) -> Step? { step.number < steps.count ? steps[step.number] : nil }
}

/// Where a subject stands: at a step, at a step waiting on the user, or done.
public enum Standing: Equatable {
    case at(Step)
    case forUser(Step)
    case done

    public init?(_ text: String, kind: Kind) {
        let words = text.trimmingCharacters(in: .whitespaces)
        if words == "done" { self = .done; return }
        if words.hasSuffix(", for the user"), let step = kind.step(named: String(words.dropLast(14))) {
            self = .forUser(step)
            return
        }
        guard let step = kind.step(named: words) else { return nil }
        self = .at(step)
    }

    public var text: String {
        switch self {
        case .at(let step): return step.title
        case .forUser(let step): return "\(step.title), for the user"
        case .done: return "done"
        }
    }
}
