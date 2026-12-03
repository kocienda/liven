// What the assistant proposes: a question and two to four choices, each a label and what it would write, shown as
// buttons under its reply. It is read from either connection's tool, Claude Code's `AskUserQuestion` or the API's
// `propose_choices`, by one parser, and answered at once, so the turn ends with the choices standing; a press sends
// the choice as the next prompt.
//
// A choice whose first act is the app's ends its words with a marker, `[liven: narration <file name>]` for a script
// or take made the narration, or `[liven: cast <file name>]` for a picture copied into the Internal Cast. The marker
// is stripped from what is drawn, and the landing is carried out when the choice is pressed, before anything is sent.
// A marker naming a file the request did not hold is dropped, and the choice is the assistant's alone.

import Foundation
import Underling

public struct Proposal: Equatable, Codable, Sendable {
    /// What the app does first when a choice is pressed.
    public enum Landing: String, Codable, Sendable { case narration, cast }

    public struct Choice: Equatable, Codable, Sendable {
        /// The button's title.
        public var label: String
        /// What it would write, the marker stripped.
        public var does: String
        public var landing: Landing?
        /// The landing's file, a whole path.
        public var file: String?

        public init(label: String, does: String, landing: Landing? = nil, file: String? = nil) {
            self.label = label
            self.does = does
            self.landing = landing
            self.file = file
        }
    }

    public var question: String
    public var choices: [Choice]

    public init(question: String, choices: [Choice]) {
        self.question = question
        self.choices = choices
    }

    /// Claude Code's tool, asked over the control channel.
    public static let questionTool = "AskUserQuestion"
    /// The API's tool.
    public static let tool = "propose_choices"
    /// What the model is answered once the choices are drawn.
    public static let shown = "The choices are shown to the user as buttons. End your turn now and write nothing more: their choice, or what they type instead, arrives as their next message."
    /// What a second question of one call is answered.
    public static let oneAtATime = "Not shown: ask one question at a time."
    public static let unreadable = "The choices did not read: a question and two to four choices, each with a label and what it would write."
    /// The bar, on a press while a request runs.
    public static let busy = "A choice waits until the request running now has ended."
    /// The bar, on a press of a choice whose landing's file is no longer held.
    public static let lost = "This choice was for a file Liven no longer holds; import it again."
    /// The words the call's header ends on while its turn runs.
    public static let word = "asks what to do"

    /// The fewest and the most choices a proposal holds.
    public static let fewest = 2, most = 4

    /// `AskUserQuestion`'s input read as a proposal: its first question, with each option's `label` and
    /// `description`. `files` are the files the request holds, which a marker may name.
    public static func read(question input: [String: Any], files: [URL]) -> Proposal? {
        guard let first = (input["questions"] as? [[String: Any]])?.first else { return nil }
        return read(first["question"], first["options"], does: "description", files: files)
    }

    /// `propose_choices`' input read as a proposal.
    public static func read(tool input: [String: Any], files: [URL]) -> Proposal? {
        read(input["question"], input["choices"], does: "does", files: files)
    }

    private static func read(_ question: Any?, _ list: Any?, does key: String, files: [URL]) -> Proposal? {
        guard let question = (question as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !question.isEmpty,
              let list = list as? [[String: Any]] else { return nil }
        let choices = list.compactMap { item -> Choice? in
            guard let label = (item["label"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !label.isEmpty else { return nil }
            let (does, landing, file) = marked(item[key] as? String ?? "", files: files)
            return Choice(label: label, does: does, landing: landing, file: file)
        }
        guard choices.count >= fewest else { return nil }
        return Proposal(question: question, choices: Array(choices.prefix(most)))
    }

    /// A choice's words with their marker taken off, and the landing the marker names where its file is one of `files`
    /// by its last path component. A full stop written after the marker, as a sentence's end, is read past.
    static func marked(_ words: String, files: [URL]) -> (does: String, landing: Landing?, file: String?) {
        let whole = words.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmed = whole.hasSuffix("].") ? String(whole.dropLast()) : whole
        guard trimmed.hasSuffix("]"), let open = trimmed.range(of: "[liven:", options: .backwards) else { return (whole, nil, nil) }
        let does = trimmed[..<open.lowerBound].trimmingCharacters(in: .whitespacesAndNewlines)
        let inside = trimmed[open.upperBound...].dropLast().trimmingCharacters(in: .whitespaces)
        let parts = inside.split(separator: " ", maxSplits: 1).map(String.init)
        guard parts.count == 2, let landing = Landing(rawValue: parts[0]) else { return (does, nil, nil) }
        let name = parts[1].trimmingCharacters(in: .whitespaces)
        guard let file = files.first(where: { $0.lastPathComponent == name }) else { return (does, nil, nil) }
        return (does, landing, file.path)
    }

    /// The id the choice at `index` goes by: `choice-<n>`, with its landing after it where it has one, so a kept ask
    /// says by its ids alone which of its choices had one.
    public func id(_ index: Int) -> String {
        "choice-\(index)" + (choices[index].landing.map { "-" + $0.rawValue } ?? "")
    }

    /// The proposal as the ask under its reply: the question, then a button a choice with what it does, the first the
    /// default and none a cancel.
    public var ask: ToolAsk {
        ToolAsk(word: Self.word, detail: question,
                choices: choices.indices.map { ToolChoice(id: id($0), title: choices[$0].label, role: $0 == 0 ? .default : .other, detail: choices[$0].does) },
                kind: .choices)
    }

    /// A kept ask read back as the proposal it showed, its landings' files gone: its titles and details are enough
    /// to send.
    public init?(ask: ToolAsk) {
        guard ask.kind == .choices else { return nil }
        self.init(question: ask.detail, choices: ask.choices.map { choice in
            Choice(label: choice.title, does: choice.detail ?? "",
                   landing: choice.id.split(separator: "-").last.flatMap { Landing(rawValue: String($0)) })
        })
    }

    /// Whether the choice an id names had a landing, read from the id alone.
    public static func hadLanding(_ id: String) -> Bool {
        id.split(separator: "-").last.flatMap { Landing(rawValue: String($0)) } != nil
    }

    /// The choice an id names, in any of its three forms.
    public func choice(_ id: String) -> Choice? {
        let parts = id.split(separator: "-")
        guard parts.count >= 2, parts[0] == "choice", let index = Int(parts[1]), choices.indices.contains(index) else { return nil }
        return choices[index]
    }

    /// What pressing a choice sends.
    public func sent(_ choice: Choice) -> String {
        choice.does.isEmpty ? choice.label : "\(choice.label): \(choice.does)"
    }

    /// What each question of an `AskUserQuestion` call is answered: the first that its choices are shown, any other
    /// that it was not.
    public static func answers(question input: [String: Any]) -> [String: String] {
        var answers: [String: String] = [:]
        for (index, each) in ((input["questions"] as? [[String: Any]]) ?? []).enumerated() {
            guard let text = each["question"] as? String else { continue }
            answers[text] = index == 0 ? shown : oneAtATime
        }
        return answers
    }

    /// `propose_choices`' input schema.
    public static let schema: [String: Any] = [
        "type": "object",
        "properties": [
            "question": ["type": "string", "description": "The one question the choices answer."],
            "choices": [
                "type": "array",
                "minItems": fewest,
                "maxItems": most,
                "items": [
                    "type": "object",
                    "properties": [
                        "label": ["type": "string", "description": "The button's title, a few words."],
                        "does": ["type": "string", "description": "What choosing it would write, in one short sentence of fifteen words at most, in plain words that name no key or table of the file."],
                    ] as [String: Any],
                    "required": ["label", "does"],
                    "additionalProperties": false,
                ] as [String: Any],
            ] as [String: Any],
        ] as [String: Any],
        "required": ["question", "choices"],
        "additionalProperties": false,
    ]
}
