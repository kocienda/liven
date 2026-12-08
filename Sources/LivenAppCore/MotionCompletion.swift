// `!` in the prompt: the named moves, behaviors and curves a scene may use, offered as the user types, each with a
// small looping picture of itself drawn by the engine, a known name drawn as a chip, and, with a sent prompt, what each
// name it mentions means, so the AI reads `!pop` as the move it is and `!orbit` as the behavior, and not as words.
import CoreGraphics
import Foundation
import LivenKit
import Underling

/// The `!` provider over a scene's catalogs of moves and behaviors, and the curves.
public final class MotionCompletion: UnderlingCompletionProvider {
    public static let enter = "Enter", leave = "Leave", emphasis = "Emphasis", behaviors = "Behaviors", curves = "Curves"

    public let catalog: MotionCatalog
    /// The behaviors the scene may use: beside it, the library's and the built-ins.
    public let behaviors: BehaviorCatalog
    /// The scene file a preview is drawn as if it stood beside, so a move from its `moves/` draws; nil for none.
    public let scene: URL?
    /// The library's `moves/`, for a preview of a move from it.
    public let moves: URL?
    /// The library's `behaviors/` and `bingo/`, for a preview of a behavior from it.
    public let behaviorsFolder: URL?, bingo: URL?
    private let all: [UnderlingCompletionItem]
    private let names: Set<String>

    public init(catalog: MotionCatalog, behaviors: BehaviorCatalog = BehaviorCatalog(folders: []), scene: URL? = nil, moves: URL? = nil,
                behaviorsFolder: URL? = nil, bingo: URL? = nil) {
        self.catalog = catalog
        self.behaviors = behaviors
        self.scene = scene
        self.moves = moves
        self.behaviorsFolder = behaviorsFolder
        self.bingo = bingo
        let entries = catalog.moves.compactMap(\.move)
        var items: [UnderlingCompletionItem] = []
        for (role, section) in [(Move.Role.enter, Self.enter), (.leave, Self.leave), (.accent, Self.emphasis)] {
            for move in entries where move.role == role {
                items.append(UnderlingCompletionItem(name: move.name, detail: "\(Self.seconds(move.dur)) s · \(move.summary)", section: section))
            }
        }
        for behavior in behaviors.entries.compactMap(\.behavior) {
            items.append(UnderlingCompletionItem(name: behavior.name, detail: behavior.summary, section: Self.behaviors))
        }
        for curve in MotionCatalog.curves {
            items.append(UnderlingCompletionItem(name: curve.name, detail: curve.summary, section: Self.curves))
        }
        all = items
        names = Set(items.map(\.name))
    }

    public var trigger: Character { "!" }
    public var sections: [String] { [Self.enter, Self.leave, Self.emphasis, Self.behaviors, Self.curves] }
    public func items() -> [UnderlingCompletionItem] { all }
    public func knows(_ name: String) -> Bool { names.contains(name) }

    /// The preview's scene for a row: its move's, its behavior's, or its curve's.
    public func previewScene(for item: UnderlingCompletionItem) -> String? {
        if item.section == Self.curves { return MotionPreview.scene(curve: item.name) }
        if item.section == Self.behaviors {
            guard let behavior = (try? behaviors.behavior(named: item.name)) ?? nil else { return nil }
            return MotionPreview.scene(for: behavior)
        }
        guard let move = (try? catalog.move(named: item.name)) ?? nil else { return nil }
        return MotionPreview.scene(for: move)
    }

    public func previewFrames(for item: UnderlingCompletionItem, side: CGFloat, scale: CGFloat) -> [CGImage] {
        guard let text = previewScene(for: item) else { return [] }
        let at = scene ?? FileManager.default.temporaryDirectory.appendingPathComponent("preview.liven")
        guard let drawing = try? loadDrawing(text: text, at: at, moves: moves, behaviors: behaviorsFolder, bingo: bingo) else { return [] }
        let pixels = Double(side * scale) / MotionPreview.side
        return MotionPreview.times(until: drawing.until).compactMap { try? drawing.image(at: $0, scale: pixels, ground: true) }
    }

    /// A leave move rests on its first frame, the shape still standing; every other move, behavior and curve on its last.
    public func restingFrame(for item: UnderlingCompletionItem, count: Int) -> Int {
        item.section == Self.leave ? 0 : count - 1
    }

    /// A duration as the list writes it: `0.45`, `1`.
    static func seconds(_ t: Double) -> String {
        var s = String(format: "%.2f", t)
        while s.hasSuffix("0") { s.removeLast() }
        if s.hasSuffix(".") { s.removeLast() }
        return s
    }
}

/// The little scenes a preview is drawn from: 200 points square in the `liven` style, the dark look they were composed
/// on, the motion starting after a short hold and holding again at its end.
public enum MotionPreview {
    public static let side = 200.0
    /// The hold before the motion and after it.
    public static let hold = 0.3
    /// How many frames a preview loops through.
    public static let frames = 24

    /// A move on a rounded square in the middle, named at the hold's end; a move that draws a stroke, on a curving
    /// line across the middle; and `write-on` and `handwrite`, on two letters.
    public static func scene(for move: Move) -> String {
        let end = hold + move.dur + hold
        let thing = ["write-on", "handwrite"].contains(move.name) ? """
            kind = "text"
            text = "Aa"
            color = "blue"
            size = 110
            """ : move.act == "draw" ? """
            kind = "path"
            d = "M 30 130 C 60 40, 100 40, 100 100 S 140 160, 170 70"
            stroke = "blue"
            stroke_width = 10
            size = [200, 200]
            """ : """
            kind = "rect"
            color = "blue"
            radius = 18
            size = [90, 90]
            """
        return """
            size = [200, 200]
            fps = 24
            end = \(MotionCompletion.seconds(end))

            [style]
            name = "liven"

            [[shape]]
            \(thing)
            at = [100, 100]
            \(move.role.rawValue) = { move = "\(move.name)", at = \(hold) }

            """
    }

    /// A behavior on a rounded square in the middle, three seconds long, with the frame's edges solid for one that
    /// works by physics: a gray mark flies in to the top left, lands at the hold's end and then moves across, and
    /// every thing or place the behavior requires names it, so `orbit` circles it, `follow` trails it and `ripple`
    /// rises as its landing's wave arrives. `flock` is eight small discs instead, and no mark; `ride` is the square riding
    /// a faint ring, facing along it. A behavior of carriage answers its thing's own motion, so its square, soft and at
    /// `jaunt` 1, runs across and back to the middle, dipping on the way; `trail` moves a sprite's parts, so it runs a
    /// person instead.
    public static func scene(for behavior: Behavior) -> String {
        let head = """
            size = [200, 200]
            fps = 24
            end = 3

            [style]
            name = "liven"

            [physics]
            walls = true

            """
        if behavior.name == "flock" {
            return head + """

                [[shape]]
                kind = "disc"
                id = "bird"
                each = 8
                color = "blue"
                size = 16
                at = "= [60 + 20 * i, 80 + 30 * mod(i, 2)]"
                behave = "flock"

                """
        }
        if behavior.name == "ride" {
            return head + """

                [[shape]]
                kind = "disc"
                id = "track"
                color = "#00000000"
                stroke = "gray"
                stroke_width = 3
                size = 130
                at = [100, 100]

                [[shape]]
                kind = "rect"
                color = "blue"
                radius = 8
                size = [40, 28]
                at = [100, 100]
                behave = { use = "ride", thing = "track", turns = 0.5, face = "yes" }

                """
        }
        if behavior.family == "carriage" {
            let moves = """
                move = [
                  { at = 0.2, dur = 1, to = [160, 130], ease = "in-out-cubic" },
                  { at = 1.5, dur = 1, to = [100, 100], ease = "in-out-cubic" },
                ]
                """
            let thing = behavior.parts ? """
                cast-member = "gal"
                size = 150
                at = [40, 160]
                \(moves.replacingOccurrences(of: "[160, 130]", with: "[160, 160]").replacingOccurrences(of: "[100, 100]", with: "[100, 160]"))
                """ : """
                kind = "rect"
                color = "blue"
                radius = 14
                size = [60, 60]
                at = [40, 70]
                material = "jelly"
                \(moves)
                """
            return head + """

                [[shape]]
                \(thing)
                jaunt = 1
                behave = "\(behavior.name)"

                """
        }
        let marked = behavior.params.keys.sorted().filter { name in
            let p = behavior.params[name]!
            return p.default == nil && (p.kind == .thing || p.kind == .place)
        }
        let use = (["use = \"\(behavior.name)\""] + marked.map { "\($0) = \"mark\"" }).joined(separator: ", ")
        return head + """

            [[shape]]
            kind = "disc"
            id = "mark"
            color = "gray"
            size = 24
            at = [60, 60]
            fly = { land = \(hold), flight = \(hold), from = [-80, 0] }
            move = { at = 0.6, dur = 1.8, to = [150, 140] }

            [[shape]]
            kind = "rect"
            color = "blue"
            radius = 14
            size = [60, 60]
            at = [100, 100]
            behave = { \(use) }

            """
    }

    /// A curve as a dot traveling a faint track from left to right over one second.
    public static func scene(curve: String) -> String {
        """
        size = [200, 200]
        fps = 24
        end = \(MotionCompletion.seconds(hold + 1 + hold))

        [style]
        name = "liven"

        [[shape]]
        kind = "rect"
        color = "gray"
        radius = 2
        size = [160, 4]
        at = [100, 100]

        [[shape]]
        kind = "disc"
        color = "blue"
        size = [24, 24]
        at = [30, 100]
        move = { at = \(hold), dur = 1, to = [170, 100], ease = "\(curve)" }

        """
    }

    /// The times a preview is drawn at: evenly from the start to `until`, both ends included.
    public static func times(until: Double) -> [Double] {
        (0..<frames).map { until * Double($0) / Double(frames - 1) }
    }
}

/// What the AI is told of each `!name` a prompt mentions.
public enum MotionMentions {
    /// Each distinct known `!name` in the prompt, in the order it first appears, as one paragraph saying what it is
    /// and how a scene writes it; a name that is a move, a behavior or a curve at once is one entry with each, the
    /// move's first, then the behavior's, then the curve's.
    public static func definitions(in prompt: String, catalog: MotionCatalog, behaviors: BehaviorCatalog = BehaviorCatalog(folders: []),
                                   frame: (w: Double, h: Double)? = nil) -> [String] {
        let curves = Dictionary(MotionCatalog.curves.map { ($0.name, $0.summary) }, uniquingKeysWith: { a, _ in a })
        func move(_ name: String) -> Move? { (try? catalog.move(named: name)) ?? nil }
        func behavior(_ name: String) -> Behavior? { (try? behaviors.behavior(named: name)) ?? nil }
        let ranges = UnderlingCompletion.chips(in: prompt, trigger: "!") { move($0) != nil || behavior($0) != nil || curves[$0] != nil }
        var seen: Set<String> = []
        var out: [String] = []
        for range in ranges {
            let name = String((prompt as NSString).substring(with: range).dropFirst())
            guard seen.insert(name).inserted else { continue }
            var parts: [String] = []
            if let m = move(name) {
                parts.append("`!\(name)` is the move `\(name)` (\(m.role.rawValue), \(MotionCompletion.seconds(m.dur)) s, ease \(m.curveName)): \(m.summary) "
                    + "Write it on the shape or group as `\(m.role.rawValue) = \"\(name)\"`, or `\(m.fullUse)`. It draws as `\(m.drawn(frame: frame))`.")
            }
            if let b = behavior(name) {
                let required = b.params.keys.sorted().filter { b.params[$0]?.default == nil }
                let use = (["use = \"\(name)\""] + required.map { "\($0) = …" }).joined(separator: ", ")
                let params = b.params.keys.sorted().map(b.listed).joined(separator: ", ")
                parts.append("`!\(name)` is the behavior `\(name)`: \(b.summary) Write it on the shape or group as `behave = { \(use) }`"
                    + (params.isEmpty ? "" : ", with params \(params)") + "; several are a list, applied in order.")
            }
            if let summary = curves[name] {
                parts.append("`!\(name)` is the curve `\(name)`: \(summary) Write it as `ease = \"\(name)\"` on a fly, appear, move, tuck or exit, or on a move's use.")
            }
            out.append(parts.joined(separator: " "))
        }
        return out
    }
}
