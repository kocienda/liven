// `!` in the prompt: the named moves and curves a scene may use, offered as the user types, each with a small looping
// picture of itself drawn by the engine, a known name drawn as a chip, and, with a sent prompt, what each name it
// mentions means, so the AI reads `!pop` as the move it is and not as a word.
import CoreGraphics
import Foundation
import LivenKit
import Underling

/// The `!` provider over a scene's catalog of moves and the curves.
public final class MotionCompletion: UnderlingCompletionProvider {
    public static let enter = "Enter", leave = "Leave", emphasis = "Emphasis", curves = "Curves"

    public let catalog: MotionCatalog
    /// The scene file a preview is drawn as if it stood beside, so a move from its `moves/` draws; nil for none.
    public let scene: URL?
    /// The library's `moves/`, for a preview of a move from it.
    public let moves: URL?
    private let all: [UnderlingCompletionItem]
    private let names: Set<String>

    public init(catalog: MotionCatalog, scene: URL? = nil, moves: URL? = nil) {
        self.catalog = catalog
        self.scene = scene
        self.moves = moves
        let entries = catalog.moves.compactMap(\.move)
        var items: [UnderlingCompletionItem] = []
        for (role, section) in [(Move.Role.enter, Self.enter), (.leave, Self.leave), (.accent, Self.emphasis)] {
            for move in entries where move.role == role {
                items.append(UnderlingCompletionItem(name: move.name, detail: "\(Self.seconds(move.dur)) s · \(move.summary)", section: section))
            }
        }
        for curve in MotionCatalog.curves {
            items.append(UnderlingCompletionItem(name: curve.name, detail: curve.summary, section: Self.curves))
        }
        all = items
        names = Set(items.map(\.name))
    }

    public var trigger: Character { "!" }
    public var sections: [String] { [Self.enter, Self.leave, Self.emphasis, Self.curves] }
    public func items() -> [UnderlingCompletionItem] { all }
    public func knows(_ name: String) -> Bool { names.contains(name) }

    /// The preview's scene for a row: its move's, or its curve's.
    public func previewScene(for item: UnderlingCompletionItem) -> String? {
        if item.section == Self.curves { return MotionPreview.scene(curve: item.name) }
        guard let move = (try? catalog.move(named: item.name)) ?? nil else { return nil }
        return MotionPreview.scene(for: move)
    }

    public func previewFrames(for item: UnderlingCompletionItem, side: CGFloat, scale: CGFloat) -> [CGImage] {
        guard let text = previewScene(for: item) else { return [] }
        let at = scene ?? FileManager.default.temporaryDirectory.appendingPathComponent("preview.liven")
        guard let drawing = try? loadDrawing(text: text, at: at, moves: moves) else { return [] }
        let pixels = Double(side * scale) / MotionPreview.side
        return MotionPreview.times(until: drawing.until).compactMap { try? drawing.image(at: $0, scale: pixels, ground: true) }
    }

    /// A leave move rests on its first frame, the shape still standing; every other move and curve on its last.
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

/// The little scenes a preview is drawn from: 200 points square in the `liven` style, the motion starting after a
/// short hold and holding again at its end.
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

    /// A curve as a dot travelling a faint track from left to right over one second.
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
    /// and how a scene writes it; a name that is both a move and a curve is one entry with both, the move's first.
    public static func definitions(in prompt: String, catalog: MotionCatalog, frame: (w: Double, h: Double)? = nil) -> [String] {
        let curves = Dictionary(MotionCatalog.curves.map { ($0.name, $0.summary) }, uniquingKeysWith: { a, _ in a })
        func move(_ name: String) -> Move? { (try? catalog.move(named: name)) ?? nil }
        let ranges = UnderlingCompletion.chips(in: prompt, trigger: "!") { move($0) != nil || curves[$0] != nil }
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
            if let summary = curves[name] {
                parts.append("`!\(name)` is the curve `\(name)`: \(summary) Write it as `ease = \"\(name)\"` on a fly, appear, move, tuck or exit, or on a move's use.")
            }
            out.append(parts.joined(separator: " "))
        }
        return out
    }
}
