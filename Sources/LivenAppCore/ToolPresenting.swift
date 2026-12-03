// How Liven shows the AI's tool calls as Underling's blocks: each call named in Liven's words ("Edit scene", "Check",
// "Draw frame at 3 s"), with its result word and the body it opens to. An edit is a diff of the file before and after
// it; a whole file written is a diff against what was there, or its text when it is new; a read is its header alone,
// or the picture when what it read was one; a check is its output, its word "passed" or its count of problems; and a
// still or a frame drawn is its picture. The same through either connection, which report the calls as they are.

import Underling
import Foundation

public enum ToolPresenting {
    /// What a call is about, as the presenter knows it when the call ends.
    public struct Call {
        public var name: String
        public var input: [String: Any]
        public var result: String?
        public var failed: Bool
        /// The file the call changes, as it was before and after it; nil when it changes none or it could not be read.
        public var before: String?
        public var after: String?

        public init(name: String, input: [String: Any], result: String? = nil, failed: Bool = false, before: String? = nil,
                    after: String? = nil) {
            self.name = name
            self.input = input
            self.result = result
            self.failed = failed
            self.before = before
            self.after = after
        }
    }

    /// Where a call stands: the scene or cast member it is about, the `liven` the app carries, and the folder its pictures are in.
    public struct Place {
        public var scene: URL
        public var checker: URL?
        public var pictures: URL?
        /// Whether `scene` is a cast member opened as a document, which the calls name as the cast member.
        public var castMember: Bool

        public init(scene: URL, checker: URL? = nil, pictures: URL? = nil, castMember: Bool = false) {
            self.scene = scene
            self.checker = checker
            self.pictures = pictures
            self.castMember = castMember
        }
    }

    /// The tools that change a file, by the input key naming it; the API's act on the scene and name none.
    static func changedFile(_ name: String, _ input: [String: Any], place: Place) -> URL? {
        switch name {
        case "Edit", "Write", "MultiEdit": return (input["file_path"] as? String).map { URL(fileURLWithPath: $0) }
        case "replace_in_scene", "write_scene", "replace_in_cast_member", "write_cast_member": return place.scene
        case "write_member":
            // The member's cast member file beside the scene, as the tool writes it; none for a name it refuses.
            guard let name = try? CastMemberSaving.name(input["name"] as? String ?? "") else { return nil }
            return Library.propsFolder(of: place.scene).appendingPathComponent(name).appendingPathExtension("toml")
        case "write_treatment": return Treatment.file(for: place.scene)
        case "write_script": return Narrating.scriptFile(for: place.scene)
        default: return nil
        }
    }

    /// A call as Liven shows it; nil for a tool Liven has no words for, which Underling shows by its own name. A call the
    /// permissions refused is shown whatever its tool, as one line in the caution tone.
    public static func present(_ call: Call, place: Place) -> ToolPresentation? {
        if call.failed, let refusal = Refusal(call.result) { return refused(call, refusal, place: place) }
        let input = call.input
        switch call.name {
        case "Edit", "MultiEdit", "replace_in_scene", "replace_in_cast_member":
            let file = changedFile(call.name, input, place: place) ?? place.scene
            var shown = named("Edit", file, place: place)
            if call.failed { shown.body = .text(call.result ?? ""); return shown }
            if let before = call.before, let after = call.after {
                shown.body = .diff(old: before, new: after)
                shown.result = changes(old: before, new: after)
            } else if let old = (input["old_string"] ?? input["old"]) as? String, let new = (input["new_string"] ?? input["new"]) as? String {
                shown.body = .diff(old: old, new: new)
                shown.result = changes(old: old, new: new)
            }
            return shown
        case "Write", "write_scene", "write_cast_member", "write_member", "write_treatment", "write_script":
            let file = changedFile(call.name, input, place: place) ?? place.scene
            var shown = named("Write", file, place: place)
            if call.failed { shown.body = .text(call.result ?? ""); return shown }
            let after = call.after ?? (input["content"] ?? input["text"]) as? String ?? ""
            if let before = call.before, !before.isEmpty {
                shown.body = .diff(old: before, new: after)
                shown.result = changes(old: before, new: after)
            } else {
                shown.body = .text(after)
                shown.result = lines(after)
            }
            return shown
        case Importing.nextTool:
            // Liven's own next step, its buttons drawn under it.
            return Importing.nextShown
        case Proposal.tool, Proposal.questionTool:
            // The choices are drawn under the call as buttons, so it opens to nothing that repeats them.
            let question = input["question"] as? String ?? ((input["questions"] as? [[String: Any]])?.first?["question"] as? String) ?? ""
            return ToolPresentation(title: "Choices", target: question, result: call.failed ? nil : "",
                                    body: call.failed ? .text(call.result ?? "") : ToolBody.none)
        case "Read":
            guard let path = input["file_path"] as? String else { return ToolPresentation(body: ToolBody.none) }
            let url = URL(fileURLWithPath: path)
            if url.pathExtension.lowercased() == "png" {
                return ToolPresentation(title: "Look at", target: url.lastPathComponent,
                                        result: call.failed ? nil : "", body: call.failed ? .text(call.result ?? "") : .image(path: path))
            }
            var shown = named("Read", url, place: place)
            shown.body = call.failed ? .text(call.result ?? "") : ToolBody.none
            if !call.failed { shown.result = "" }
            return shown
        case "Bash":
            let command = input["command"] as? String ?? ""
            let output = call.result ?? ""
            switch LivenCommand(command, checker: place.checker) {
            case .check(let file):
                let target = file.map { same($0, place.scene) ? "" : $0.lastPathComponent } ?? ""
                return ToolPresentation(title: "Check", target: target, result: call.failed ? problems(output) : "passed",
                                        body: .text(output))
            case .still(let at, let out, let file):
                // A still of a cast member is the cast member drawn, not a frame at a moment: the cast member a document is about, or in
                // a scene's conversation a member beside it, which is named.
                let member = file.flatMap { !same($0, place.scene) && $0.deletingLastPathComponent().lastPathComponent == "props" ? $0.deletingPathExtension().lastPathComponent : nil }
                let title = place.castMember || member != nil ? "Draw cast member" : at.map { "Draw frame at \($0)" } ?? "Draw frame"
                guard !call.failed, let out else { return ToolPresentation(title: title, target: member ?? "", body: .text(output)) }
                return ToolPresentation(title: title, target: member ?? "", result: "", body: .image(path: out))
            case .take(let name):
                return ToolPresentation(title: "Take from External Cast", target: name ?? "", body: .text(output))
            case .eval(let formula):
                return ToolPresentation(title: "Work out", target: formula, body: .text(output))
            case .trace(let thing):
                return ToolPresentation(title: "Trace", target: thing ?? "", body: .text(output))
            case .words(let phrase):
                return ToolPresentation(title: phrase == nil ? "Read narration" : "Find in narration", target: phrase ?? "", body: .text(output))
            case .breakdown:
                return ToolPresentation(title: "Read breakdown", target: "", body: .text(output))
            case nil:
                return ToolPresentation(title: "Run", target: command, body: .text(output.isEmpty ? command : command + "\n\n" + output))
            }
        case "draw_frame":
            let at: String
            if let number = input["at"] as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() {
                at = "\(PromptContext.seconds(number.doubleValue)) s"
            } else {
                at = (input["at"] as? String).map { Double($0) != nil ? "\($0) s" : $0 } ?? ""
            }
            let title = at.isEmpty ? "Draw frame" : "Draw frame at \(at)"
            // The picture is the API connection's, kept by the call's id; the presenter puts it in.
            return ToolPresentation(title: title, target: "", body: .text(call.result ?? ""))
        case "draw_cast_member":
            let ground = input["ground"] as? String ?? "day"
            let form = (input["form"] as? String).map { $0 == "full" ? "" : ", \($0)" } ?? ""
            let size = (input["size"] as? NSNumber).map { ", \(PromptContext.seconds($0.doubleValue)) px" } ?? ""
            // The picture is the API connection's, kept by the call's id; the presenter puts it in.
            // A scene's call names the member it draws beside the scene; a cast member's draws the cast member itself.
            let member = (input["name"] as? String).map { "\($0), " } ?? ""
            return ToolPresentation(title: "Draw cast member", target: "\(member)\(ground == "night" ? "night" : "day")\(form)\(size)", body: .text(call.result ?? ""))
        case "take_member":
            return ToolPresentation(title: "Take from External Cast", target: input["name"] as? String ?? "", body: .text(call.result ?? ""))
        case "list_fonts":
            return ToolPresentation(title: "List fonts", target: input["matching"] as? String ?? "", body: .text(call.result ?? ""))
        case "evaluate_formula":
            return ToolPresentation(title: "Work out", target: input["formula"] as? String ?? "", body: .text(call.result ?? ""))
        case "trace_values":
            return ToolPresentation(title: "Trace", target: input["thing"] as? String ?? "", body: .text(call.result ?? ""))
        case "read_narration":
            let phrase = input["phrase"] as? String
            return ToolPresentation(title: phrase == nil ? "Read narration" : "Find in narration", target: phrase ?? "", body: .text(call.result ?? ""))
        default:
            return nil
        }
    }

    /// Why a call was not run, when it was refused rather than failing: the permissions did not allow it, or the user
    /// answered no.
    public enum Refusal: Equatable {
        case notAllowed
        case deniedByYou

        /// The words Liven answers a request with when the user denies it, which Claude Code hands back as the call's
        /// result, and by which the call is known afterwards as denied by the user.
        public static let deniedMessage = "The user denied this in Liven."

        /// The refusal a call's result says, in Claude Code's words or Liven's; nil for any other failure.
        public init?(_ result: String?) {
            guard let result else { return nil }
            if result.contains(Self.deniedMessage) { self = .deniedByYou; return }
            let said = ["Permission for this", "requires approval", "haven't granted it yet"]
            guard said.contains(where: result.contains) else { return nil }
            self = .notAllowed
        }

        /// The header's word.
        public var word: String { self == .deniedByYou ? "denied by you" : "not allowed" }
    }

    /// A refused call: named as Liven names its tool, with the refusal's word, the caution tone, and a body that holds
    /// what it would have done and the refusal's text, folded until it is opened.
    static func refused(_ call: Call, _ refusal: Refusal, place: Place) -> ToolPresentation {
        var asked = call
        asked.failed = false
        asked.result = nil
        var shown = present(asked, place: place) ?? ToolPresentation()
        shown.result = refusal.word
        shown.tone = .caution
        let reason = call.result ?? ""
        if call.name == "Bash", let command = call.input["command"] as? String {
            shown.body = .text(command + "\n\n" + reason)
        } else {
            // Underling's own body for the call: its input, then the refusal.
            shown.body = nil
        }
        return shown
    }

    /// A call that changes a file, named for it: "Edit movie" for the movie itself, "Edit cast member" for a cast member opened as
    /// a document, else the tool and the file's name.
    static func named(_ verb: String, _ file: URL, place: Place) -> ToolPresentation {
        same(file, place.scene) ? ToolPresentation(title: "\(verb) \(place.castMember ? "cast member" : "movie")", target: "") : ToolPresentation(title: verb, target: file.lastPathComponent)
    }

    static func same(_ a: URL, _ b: URL) -> Bool {
        a.standardizedFileURL.resolvingSymlinksInPath().path == b.standardizedFileURL.resolvingSymlinksInPath().path
    }

    /// The result of a change: the lines it added and removed ("+3 −1"), or "no change".
    static func changes(old: String, new: String) -> String {
        let (removed, added) = UnderlingDiff.counts(UnderlingDiff.lines(old: old, new: new))
        if removed == 0, added == 0 { return "no change" }
        return "+\(added) \u{2212}\(removed)"
    }

    static func lines(_ text: String) -> String {
        let count = text.split(separator: "\n", omittingEmptySubsequences: false).count - (text.hasSuffix("\n") ? 1 : 0)
        return count == 1 ? "1 line" : "\(max(0, count)) lines"
    }

    /// A failed check's word: how many problems it reports, one for each line that names an error, and at least one.
    static func problems(_ output: String) -> String {
        let count = max(1, output.split(whereSeparator: \.isNewline).filter { $0.lowercased().contains("error") }.count)
        return count == 1 ? "1 problem" : "\(count) problems"
    }
}

/// A command the AI ran, read as the `liven` it is when it is one: a check of a file, or a still at a moment into a
/// picture.
enum LivenCommand: Equatable {
    case check(URL?)
    case still(at: String?, out: String?, file: URL? = nil)
    case take(String?)
    /// `bingo --eval`, with its formula.
    case eval(String)
    /// `trace`, with the thing it traces.
    case trace(String?)
    /// `words`, with the phrase `--find` looks for, where it is given.
    case words(String?)
    /// `breakdown`, which prints the shots.
    case breakdown

    init?(_ command: String, checker: URL?) {
        // The checker's path may have spaces in it, so it is matched whole before the rest is split into words.
        var rest: String
        if let checker, command.hasPrefix(checker.path + " ") {
            rest = String(command.dropFirst(checker.path.count + 1))
        } else {
            let words = command.split(separator: " ", maxSplits: 1).map(String.init)
            guard words.count == 2, (words[0] as NSString).lastPathComponent == "liven" else { return nil }
            rest = words[1]
        }
        rest = rest.trimmingCharacters(in: .whitespaces)
        let words = Self.words(rest)
        guard let verb = words.first else { return nil }
        let arguments = Array(words.dropFirst())
        func value(_ option: String) -> String? {
            guard let index = arguments.firstIndex(of: option), index + 1 < arguments.count else { return nil }
            return arguments[index + 1]
        }
        let file = arguments.first { !$0.hasPrefix("--") && value("--out") != $0 && value("--at") != $0 && value("--still") != $0 }
        switch verb {
        case "check": self = .check(file.map { URL(fileURLWithPath: $0) })
        case "still":
            let at = value("--at").flatMap { Double($0) }.map { "\(PromptContext.seconds($0)) s" } ?? value("--still")
            self = .still(at: at ?? (value("--at") == nil && value("--still") == nil ? "0 s" : nil), out: value("--out"), file: file.map { URL(fileURLWithPath: $0) })
        case "take":
            // The scene, then the member: the words that are no option's value.
            let plain = arguments.filter { !$0.hasPrefix("--") && value("--library") != $0 }
            self = .take(plain.count > 1 ? plain[1] : nil)
        case "bingo":
            guard let formula = value("--eval") else { return nil }
            self = .eval(formula)
        case "trace":
            // The scene, then the thing: the words that are no option's value.
            let plain = arguments.filter { !$0.hasPrefix("--") && ![value("--key"), value("--every"), value("--style"), value("--styles"), value("--library"), value("--props"), value("--moves"), value("--fonts"), value("--bind")].contains($0) }
            self = .trace(plain.count > 1 ? plain[1] : nil)
        case "words":
            self = .words(value("--find"))
        case "breakdown":
            self = .breakdown
        default: return nil
        }
    }

    /// A command's words, with quoted words kept whole and their quotes dropped.
    static func words(_ text: String) -> [String] {
        var words: [String] = []
        var word = ""
        var quote: Character?
        var any = false
        for character in text {
            if let open = quote {
                if character == open { quote = nil } else { word.append(character) }
            } else if character == "'" || character == "\"" {
                quote = character
                any = true
            } else if character == " " {
                if any || !word.isEmpty { words.append(word) }
                word = ""
                any = false
            } else {
                word.append(character)
            }
        }
        if any || !word.isEmpty { words.append(word) }
        return words
    }
}

/// Watches a prompt's turn events and adds Liven's presentation of each tool call: a first one as the call's input
/// arrives, so its header is in Liven's words while it runs, and the whole one when it ends. It keeps what each file
/// the AI changes held before, the scene's from the prompt's start, so an edit is shown as the change it made.
@MainActor
public final class ToolPresenter {
    public let place: Place
    private var names: [String: String] = [:]
    private var inputs: [String: [String: Any]] = [:]
    private var befores: [String: String] = [:]
    /// What each file held after the last change seen to it, by standardized path.
    private var known: [String: String] = [:]
    private let read: (URL) -> String?

    public typealias Place = ToolPresenting.Place

    public init(place: Place, read: @escaping (URL) -> String? = { try? String(contentsOf: $0, encoding: .utf8) }) {
        self.place = place
        self.read = read
        if let text = read(place.scene) { known[Self.key(place.scene)] = text }
    }

    private static func key(_ url: URL) -> String { url.standardizedFileURL.path }

    /// The event, and after it the presentation it calls for.
    public func take(_ event: TurnEvent) -> [TurnEvent] {
        switch event {
        case .toolStarted(let id, let name):
            names[id] = name
            return [event]
        case .toolInput(let id, let input, _):
            guard let name = names[id] else { return [event] }
            let parsed = (try? JSONSerialization.jsonObject(with: Data(input.utf8))) as? [String: Any] ?? [:]
            inputs[id] = parsed
            if let file = ToolPresenting.changedFile(name, parsed, place: place) {
                befores[id] = known[Self.key(file)] ?? read(file) ?? ""
            }
            guard var shown = ToolPresenting.present(ToolPresenting.Call(name: name, input: parsed), place: place) else { return [event] }
            // While it runs, the header is named; the body it opens to is the input until the call ends.
            shown.body = shown.body == ToolBody.none ? ToolBody.none : nil
            shown.result = nil
            return [event, .toolPresented(id: id, shown)]
        case .toolFinished(let id, let result, let failed):
            guard let name = names[id] else { return [event] }
            let input = inputs[id] ?? [:]
            var call = ToolPresenting.Call(name: name, input: input, result: result, failed: failed)
            if let file = ToolPresenting.changedFile(name, input, place: place) {
                call.before = befores[id]
                if !failed, let after = read(file) {
                    call.after = after
                    known[Self.key(file)] = after
                }
            }
            guard var shown = ToolPresenting.present(call, place: place) else { return [event] }
            if name == "draw_frame" || name == "draw_cast_member", !failed, let folder = place.pictures {
                let picture = AnthropicAPI.picture(callID: id, in: folder)
                if FileManager.default.fileExists(atPath: picture.path) {
                    shown.body = .image(path: picture.path)
                    shown.result = ""
                }
            }
            return [event, .toolPresented(id: id, shown)]
        default:
            return [event]
        }
    }
}
