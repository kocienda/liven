// The Shots tab's list without a window: a row a shot, read from the engine's `Shots` and never worked out
// again here, each with the stage it has reached, under a head for each scene; the shots selected in it, by name; and
// the frames a shot runs for.
// Nothing here is kept in a file: the rows are read fresh from the drawing every time, so they are true after a week
// away or an edit made in another editor.

import Foundation
import LivenKit

public enum ShotRows {
    /// How far a shot has come: only proposed, drawn, or drawn and set on a take's words.
    public enum Stage: String, CaseIterable, Sendable {
        case proposed, drawn, timed
    }

    /// One shot as the tab shows it.
    public struct Row: Equatable {
        /// Its place among the shots, from 1.
        public var number: Int
        public var name: String
        public var kind: Shots.Kind
        /// What the shot shows; empty where the file writes none.
        public var note: String
        /// A split's side.
        public var side: Shots.Side?
        /// A pip's window: its corner, its inset and its form, its own keys over the video's.
        public var pip: Shots.PiP? = nil
        /// An overlay's scrim's opacity, its own over the video's; 0 for a lower third.
        public var scrim: Double? = nil
        /// The first words spoken in it; empty for a shot with none.
        public var firstWords: String
        /// Where it starts and ends, in the video's seconds.
        public var start: Double
        public var end: Double
        public var length: Double { end - start }
        /// Its written `length`, for a shot that adds time to the video.
        public var given: Double?
        /// Whether it holds any thing.
        public var holds: Bool
        public var stage: Stage
        /// Where the file writes it: `shot.<name>`.
        public var address: SceneFile.Address
        /// Why its cue lands on no word, for a shot whose words are gone; nil for one that times.
        public var broken: String? = nil
        /// Some of its words were rewritten after the take, so the take wants recording again there.
        public var wantsTake = false
        /// Whether it is a silent shot, cued on a word's end with a `length` of its own.
        public var silent = false

        /// What its length field says under the pointer.
        public var lengthHelp: String {
            if silent { return "The seconds this silent shot runs at least: it covers the pause after its word and adds what the pause lacks." }
            return given == nil ? "This shot runs from its words to the next shot's." : "The seconds this shot adds to the video."
        }
    }

    /// What a shot whose words were rewritten after the take says, on its stage and over its words in the Script.
    public static let wantsTakeHelp = "Rewritten after the take: record it again"

    /// A scene as the tab heads its shots: its name, its note, its shots by their places among the rows, and where it
    /// starts and ends.
    public struct SceneRow: Equatable {
        public var name: String
        /// What the scene is; empty where the file writes none.
        public var note: String
        public var shots: Range<Int>
        public var start: Double
        public var end: Double
        /// Where the file writes it: `scene.<name>`.
        public var address: SceneFile.Address

        public init(name: String, note: String, shots: Range<Int>, start: Double, end: Double, address: SceneFile.Address) {
            self.name = name
            self.note = note
            self.shots = shots
            self.start = start
            self.end = end
            self.address = address
        }
    }

    /// A line of the list: a scene's head, or a shot's row by its place among the rows.
    public enum Line: Equatable {
        case scene(SceneRow)
        case shot(Int)
    }

    /// The scenes of a movie with shots, in the shots' order.
    public static func scenes(of shots: Shots) -> [SceneRow] {
        shots.scenes.map { scene in
            let first = shots.shots[scene.shots.lowerBound], last = shots.shots[scene.shots.upperBound - 1]
            return SceneRow(name: scene.name, note: scene.note ?? "", shots: scene.shots, start: first.start, end: last.end, address: scene.address)
        }
    }

    /// The list's lines: each scene's head just before its first shot, and every shot once, in order. Shots before the
    /// first scene stand under no head.
    public static func lines(shots count: Int, scenes: [SceneRow]) -> [Line] {
        var out: [Line] = []
        for i in 0..<count {
            if let scene = scenes.first(where: { $0.shots.lowerBound == i }) { out.append(.scene(scene)) }
            out.append(.shot(i))
        }
        return out
    }

    /// A scene head's second words: its shots by number and its length, as "shots 3–4 · 14.9 s".
    public static func detail(of scene: SceneRow) -> String {
        let numbers = scene.shots.count == 1 ? "shot \(scene.shots.lowerBound + 1)" : "shots \(scene.shots.lowerBound + 1)–\(scene.shots.upperBound)"
        return "\(numbers) · \(lengthText(scene.end - scene.start))"
    }

    /// The rows of a movie with shots, in the shots' order; `wanting` is the narration's runs of words rewritten after the
    /// take, as `NarrationWords.wanting` gives them.
    public static func rows(of shots: Shots, wanting: [Range<Int>] = []) -> [Row] {
        shots.shots.map { shot in
            Row(number: shot.number, name: shot.name, kind: shot.kind, note: shot.note ?? "", side: shot.side,
                pip: shot.pip, scrim: shot.scrim?.opacity,
                firstWords: shot.firstWords, start: shot.start, end: shot.end, given: shot.given, holds: shot.holds,
                stage: stage(of: shot, heard: shots.heard), address: shot.address, broken: shot.broken,
                wantsTake: shot.words.map { words in wanting.contains { $0.overlaps(words) } } ?? false, silent: shot.silent)
        }
    }

    /// A shot's stage, from the shot and whether the words were heard from a take. A camera or footage shot is never
    /// drawn, so it is timed once the words are heard and proposed until then; any other is proposed while it holds
    /// nothing, whatever the words are, then drawn, and timed once the words are heard.
    public static func stage(of shot: Shots.Shot, heard: Bool) -> Stage {
        if !shot.kind.drawn { return heard ? .timed : .proposed }
        guard shot.holds else { return .proposed }
        return heard ? .timed : .drawn
    }

    /// What a stage's tag says under the pointer.
    public static func help(for stage: Stage, kind: Shots.Kind) -> String {
        if kind == .camera { return "A camera shot is never drawn." }
        if kind == .footage { return "A footage shot is never drawn: its picture comes from elsewhere." }
        switch stage {
        case .proposed: return "Proposed: nothing is drawn in this shot yet."
        case .drawn: return "Drawn, on words estimated from the script."
        case .timed: return "Drawn, and timed on the words of a take."
        }
    }

    /// Seconds as a row writes them: `12.4 s`.
    public static func lengthText(_ seconds: Double) -> String {
        String(format: "%.1f s", seconds)
    }

    /// Seconds as minutes and seconds: `0:48`.
    public static func clockText(_ seconds: Double) -> String {
        let whole = Int(max(0, seconds).rounded())
        return String(format: "%d:%02d", whole / 60, whole % 60)
    }

    /// The foot's line: how many shots, how many at each stage any has reached, and the video's length, as
    /// "6 shots · 2 proposed, 3 drawn, 1 timed · 0:48", and the scenes counted after the shots where there are any.
    public static func summary(_ rows: [Row], scenes: Int = 0) -> String {
        let stages = Stage.allCases.compactMap { stage -> String? in
            let n = rows.filter { $0.stage == stage }.count
            return n == 0 ? nil : "\(n) \(stage.rawValue)"
        }
        let count = "\(rows.count) shot\(rows.count == 1 ? "" : "s")"
            + (scenes == 0 ? "" : " in \(scenes) scene\(scenes == 1 ? "" : "s")")
        return ([count] + (stages.isEmpty ? [] : [stages.joined(separator: ", ")]) + [clockText(rows.last?.end ?? 0)])
            .joined(separator: " · ")
    }
}

/// The shots selected in the Shots tab, by name, since a shot's name is its identity: it is what a reload, an
/// edit in another editor and a prompt all know it by.
public struct ShotSelection: Equatable {
    /// The selected shots' names, in the list's order.
    public private(set) var names: [String] = []

    public init() {}

    /// The one selected shot, which the Score opens, Play runs inside and a prompt works in: nil where none or
    /// several are selected.
    public var chosen: String? { names.count == 1 ? names[0] : nil }

    /// Selects the shots named, kept in the list's order, less any the shots does not have.
    public mutating func select(_ picked: [String], in shots: Shots?) {
        let wanted = Set(picked)
        names = (shots?.shots ?? []).map(\.name).filter { wanted.contains($0) }
    }

    /// Drops the names the file no longer has, after a reload.
    public mutating func resolve(in shots: Shots?) {
        select(names, in: shots)
    }

    /// A shot was renamed: the selection follows it.
    public mutating func renamed(_ old: String, to new: String) {
        names = names.map { $0 == old ? new : $0 }
    }

    /// Whether an address is a shot's own table, `shot.<name>`, and nothing under it.
    public static func isShot(_ address: SceneFile.Address) -> Bool {
        address.steps.count == 2 && address.steps.first == .key("shot")
    }
}

/// A shot as frames of the scene.
public enum ShotFrames {
    /// The frames a shot runs for: from the first frame at or after its start to the last before its end, inside the
    /// timeline and never empty.
    public static func range(of shot: Shots.Shot, in timeline: Timeline) -> ClosedRange<Int> {
        range(start: shot.start, end: shot.end, in: timeline)
    }

    /// The frames of the stretch from `start` to `end` seconds.
    public static func range(start: Double, end: Double, in timeline: Timeline) -> ClosedRange<Int> {
        let first = timeline.clamp(Int(((start - 1e-9) * timeline.fps).rounded(.up)))
        let last = timeline.clamp(Int(((end - 1e-9) * timeline.fps).rounded(.up)) - 1)
        return first...max(first, last)
    }

    /// The frame a selected shot puts the playhead on: its first.
    public static func first(of shot: Shots.Shot, in timeline: Timeline) -> Int {
        range(of: shot, in: timeline).lowerBound
    }

    /// The frames shot `index` of a drawing runs for, as the engine draws it: its range of `Drawing.shotFrames`,
    /// every frame of which is drawn as that shot, so the playhead a chosen shot puts down and Play Shot Only stay
    /// inside it. A shot too short for a frame of its own, or a drawing that gives no ranges, falls back to the
    /// frames its stretch spans.
    public static func range(of index: Int, in drawing: Drawing, timeline: Timeline) -> ClosedRange<Int> {
        if let frames = drawing.shotFrames, frames.indices.contains(index), !frames[index].isEmpty {
            let r = frames[index]
            let first = timeline.clamp(r.lowerBound)
            return first...max(first, timeline.clamp(r.upperBound - 1))
        }
        guard let shots = drawing.shots?.shots, shots.indices.contains(index) else { return timeline.clamp(0)...timeline.clamp(0) }
        return range(of: shots[index], in: timeline)
    }
}
