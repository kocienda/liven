// Where a movie stands, as one value read with no model: whether it has a treatment, the script and take its narration
// names, the words beside it and how they were made, how the video is shot, its shots with the stage each has reached,
// the sprites that stand outside any shot, and what the script's own cast comments name that the cast lacks. Reading
// it writes nothing and draws nothing, and never throws: a file that does not read gives its field's empty value.
// `lines` is the same value as plain sentences, one fact a line, an absent thing said, which is what a prompt carries.

import Foundation
import LivenKit

public struct Development: Equatable, Sendable {
    /// Whether `<movie>.treatment.md` is beside the movie.
    public var treatment: Bool
    /// `[narration].script` as written, where the file it names is there.
    public var script: String?
    /// `[narration].audio` as written.
    public var take: String?

    /// The words file beside the movie: none, estimated from a script with their count, or heard from a take with
    /// their count and how many runs were rewritten after it.
    public enum Words: Equatable, Sendable {
        case none
        case estimated(Int)
        case heard(Int, rewritten: Int)
    }

    public var words: Words
    /// `breakdown.shoot`, as written.
    public var shoot: String?

    public struct Shot: Equatable, Sendable {
        public var name: String
        public var kind: String
        public var stage: BreakdownList.Stage
        /// Its cue lands on no word.
        public var broken: Bool

        public init(name: String, kind: String, stage: BreakdownList.Stage, broken: Bool = false) {
            self.name = name
            self.kind = kind
            self.stage = stage
            self.broken = broken
        }
    }

    public var shots: [Shot]
    /// The shapes and groups outside any shot.
    public var sprites: Int

    /// What the script's cast comments name against the cast: nothing said, every member there, the members no part
    /// of the cast has, or the comments' problems, each as "line N: text".
    public enum CastWants: Equatable, Sendable {
        case unsaid
        case complete
        case missing([String])
        case problems([String])
    }

    public var cast: CastWants

    public init(treatment: Bool = false, script: String? = nil, take: String? = nil, words: Words = .none, shoot: String? = nil,
                shots: [Shot] = [], sprites: Int = 0, cast: CastWants = .unsaid) {
        self.treatment = treatment
        self.script = script
        self.take = take
        self.words = words
        self.shoot = shoot
        self.shots = shots
        self.sprites = sprites
        self.cast = cast
    }

    /// Nothing of any of it: a movie as New writes it.
    public var isBlank: Bool {
        !treatment && script == nil && take == nil && words == .none && shoot == nil && shots.isEmpty && sprites == 0 && cast == .unsaid
    }

    /// What the prompt carries, one fact a line, in the fields' order, an absent thing said.
    public var lines: [String] {
        var lines: [String] = []
        lines.append(treatment ? "There is a treatment." : "No treatment.")
        lines.append(script.map { "The script is `\($0)`." } ?? "No script.")
        lines.append(take.map { "The take is `\($0)`." } ?? "No take.")
        switch words {
        case .none:
            lines.append("No words.")
        case .estimated(let count):
            lines.append("Words: \(count), estimated from the script.")
        case .heard(let count, let rewritten):
            let runs = rewritten == 0 ? "" : "; \(rewritten) \(rewritten == 1 ? "stretch was" : "stretches were") rewritten after it"
            lines.append("Words: \(count), heard from the take\(runs).")
        }
        lines.append(shoot.map { "The video is shot `\($0)`." } ?? "Nothing says how the video is shot.")
        if shots.isEmpty {
            lines.append("No shots.")
        } else {
            let stages = BreakdownList.Stage.allCases.compactMap { stage -> String? in
                let n = shots.filter { $0.stage == stage }.count
                return n == 0 ? nil : "\(n) \(stage.rawValue)"
            }
            lines.append("\(shots.count) shot\(shots.count == 1 ? "" : "s"): \(stages.joined(separator: ", ")).")
            for shot in shots where shot.broken { lines.append("Shot `\(shot.name)` is broken: its cue lands on no word.") }
        }
        switch sprites {
        case 0: lines.append("No sprites stand outside any shot.")
        case 1: lines.append("1 sprite stands outside any shot.")
        default: lines.append("\(sprites) sprites stand outside any shot.")
        }
        switch cast {
        case .unsaid:
            lines.append("The script's cast comments name no members.")
        case .complete:
            lines.append("The cast has every member the script's cast comments name.")
        case .missing(let names):
            let named = names.map { "`\($0)`" }.joined(separator: ", ")
            lines.append("The script's cast comments name \(names.count) member\(names.count == 1 ? "" : "s") the cast lacks: \(named).")
        case .problems(let problems):
            lines.append("The script's cast comments have \(problems.count == 1 ? "a problem" : "\(problems.count) problems"): \(problems.joined(separator: "; ")).")
        }
        return lines
    }
}

public extension Development {
    /// Whether the movie at `scene`, whose text is `file`, is blank: read without a cast, which only a script's comments
    /// are looked up in, and a movie with a script is not blank.
    static func isBlank(scene: URL, file: SceneFile, breakdown: Breakdown?) -> Bool {
        read(scene: scene, file: file, breakdown: breakdown, cast: CastList()).isBlank
    }

    /// The movie at `scene` as it stands: `file` its text, `breakdown` its shots where it has them, and `cast` the
    /// cast its script's comments are looked up in.
    static func read(scene: URL, file: SceneFile, breakdown: Breakdown?, cast: CastList) -> Development {
        var out = Development()
        out.treatment = FileManager.default.fileExists(atPath: Treatment.file(for: scene).path)

        let narration = (try? NarrationSettings.read(scene: scene)) ?? nil
        if let path = narration?.script,
           FileManager.default.fileExists(atPath: scene.deletingLastPathComponent().appendingPathComponent(path).path) {
            out.script = path
        }
        out.take = narration?.audio

        var wanting: [Range<Int>] = []
        let wordsFile = FolderExport.wordsFile(for: scene)
        if FileManager.default.fileExists(atPath: wordsFile.path), let words = try? NarrationWords.read(wordsFile) {
            wanting = words.wanting
            out.words = words.estimated ? .estimated(words.words.count) : .heard(words.words.count, rewritten: wanting.count)
        }

        out.shoot = file.value(at: "breakdown.shoot") as? String
        if let breakdown {
            out.shots = BreakdownList.rows(of: breakdown, wanting: wanting).map {
                Shot(name: $0.name, kind: $0.kind.rawValue, stage: $0.stage, broken: $0.broken != nil)
            }
        }
        out.sprites = ShapeList.root.count(in: file) + ShapeList.root.groups(in: file).count

        if let script = (try? CastForScript.script(for: scene)) ?? nil {
            do {
                let annotations = try CastForScript.annotations(in: script.text, cast: cast)
                if annotations.members.isEmpty {
                    out.cast = .unsaid
                } else {
                    let missing = annotations.members.filter { $0.part == nil && $0.uses == nil }.map(\.name)
                    out.cast = missing.isEmpty ? .complete : .missing(missing)
                }
            } catch let problems as CastForScript.AnnotationProblems {
                out.cast = .problems(problems.problems.map { "line \($0.line): \($0.text)" })
            } catch {
                out.cast = .unsaid
            }
        }
        return out
    }
}
