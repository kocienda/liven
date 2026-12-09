// The Anthropic API connection: plain HTTPS to `/v1/messages`, streamed as Server-Sent Events, with the key from the
// keychain. The model changes the scene through two tools the app carries out: `replace_in_scene`, one exact stretch
// of the file's text for another, and `write_scene`, the whole file. Each change is applied to the text, read back
// with the engine, and answered with the checker's summary or the engine's error with its line, so the model mends its
// own mistakes; a change that reads is saved at once through `SceneFile`'s guarded save, so the picture follows the
// work and a file somebody else changed meanwhile is never written over. A third tool, `draw_frame`, changes nothing:
// it draws a moment of the scene as it stands and answers with the picture, so the model can look at its own work.
// A fourth, `take_member`, copies a member of Shared beside the scene, as `liven take` does, so the model can use it
// without reaching the library folder itself. A fifth, `list_fonts`, answers with the fonts a text shape may name, as
// `liven fonts` prints them, so the model can find a face the user has not named.
// Two more read numbers rather than pictures: `evaluate_formula` works one formula out against the scene, as
// `liven bingo --eval` does, and `trace_values` gives a thing's values down the scene's time, as `liven trace` does.
// `read_narration` reads the scene's narration, as `liven words` prints it, whole or where one phrase is spoken.
//
// The request body, the event-stream reader and the tool loop are plain logic, run here over any `MessageStream`;
// the app's is `URLSession`, and the tests' is recorded streams, with no network.

import Underling
import Foundation
import LivenKit

public enum AnthropicAPI {
    public static let endpoint = URL(string: "https://api.anthropic.com/v1/messages")!
    public static let modelsEndpoint = URL(string: "https://api.anthropic.com/v1/models?limit=100")!
    public static let version = "2026-10-21"
    public static let defaultModel = "claude-opus-5-5"
    public static let effort = "high"
    public static let maxTokens = 64000
    /// The server-side fallback on a refusal, which re-runs the request on the model Anthropic recommends for the
    /// category it was declined under, inside the same call.
    public static let fallbackBeta = "server-side-fallback-2026-07-01"
    /// The models that take `fallbacks: "default"`; any other is sent without it.
    public static let fallbackModels: Set<String> = ["claude-opus-5-5", "claude-opus-5", "claude-sonnet-5-5", "claude-fable-5-2", "claude-fable-5-1", "claude-mythos-5-2", "claude-mythos-5-1"]
    /// How many requests one prompt may make before it stops and says so.
    public static let rounds = 16

    /// Where the frame `draw_frame` drew for a call is kept, so its block can show it.
    public static func picture(callID: String, in folder: URL) -> URL {
        let safe = callID.filter { $0.isLetter || $0.isNumber || $0 == "_" || $0 == "-" }
        return folder.appendingPathComponent("frame-\(safe).png")
    }

    public static func takesFallbacks(_ model: String) -> Bool { fallbackModels.contains(model) }

    /// The headers of a request with `key`.
    /// `compaction` adds the compaction beta, which a request asking for a compaction or carrying a compaction block
    /// needs (`carriesCompaction`).
    public static func headers(key: String, model: String?, compaction: Bool = false) -> [String: String] {
        var headers = ["x-api-key": key, "anthropic-version": version, "content-type": "application/json"]
        var betas: [String] = []
        if let model, takesFallbacks(model) { betas.append(fallbackBeta) }
        if compaction { betas.append(compactionBeta) }
        if !betas.isEmpty { headers["anthropic-beta"] = betas.joined(separator: ",") }
        return headers
    }

    // MARK: Compaction

    /// The beta of on-demand compaction, sent with the request that asks for one and with every later request whose
    /// history carries its block.
    public static let compactionBeta = "compact-2026-09-04"
    /// The share of the model's window a turn's last request may reach before the conversation is compacted ahead of
    /// the next prompt.
    public static let compactionShare = 0.6

    /// What the summarizer is told to keep and to leave, with the user's focus from `/compact <focus>` after it.
    public static func compactionInstructions(focus: String? = nil) -> String {
        var text = """
            Summarize this conversation between a user and the assistant of Liven, an app that draws movies from a movie file written in TOML, so the conversation can go on from the summary alone. Keep:
            - the movie file's path;
            - every decision the user made, and what they asked for that is not yet done;
            - the cast members written beside the movie, by file;
            - where the narration and the shots stand: the script, the take, the words file, and the shots made;
            - any proposal or choice still waiting on the user.
            Leave out the old copies of the movie file and the old frames of the Stage: the next turn carries the movie file and the frame as they stand. Write the summary as text only, and call no tool.
            """
        if let focus = focus?.trimmingCharacters(in: .whitespacesAndNewlines), !focus.isEmpty {
            text += "\n\nThe user asks the summary to keep in particular: \(focus)"
        }
        return text
    }

    /// The body that asks for the conversation's summary: the history as it was last sent, with the same system,
    /// tools and settings, and the compaction asked for.
    public static func compactionBody(model: String, system: [[String: Any]], messages: [[String: Any]], tools: [[String: Any]]? = AnthropicAPI.tools, effort: String? = AnthropicAPI.effort, focus: String? = nil) -> [String: Any] {
        var request = body(model: model, system: system, messages: messages, tools: tools, effort: effort)
        request["compaction"] = ["type": "summarize", "instructions": compactionInstructions(focus: focus)]
        return request
    }

    /// Whether a body needs the compaction beta: it asks for a compaction, or one of its messages carries a block.
    public static func carriesCompaction(_ body: [String: Any]) -> Bool {
        if body["compaction"] != nil { return true }
        let messages = body["messages"] as? [[String: Any]] ?? []
        return messages.contains { message in
            (message["content"] as? [[String: Any]])?.contains { $0["type"] as? String == "compaction" } == true
        }
    }

    /// Whether a turn whose last request took `usage` has filled enough of `model`'s window to be compacted before
    /// the next prompt; never for a model whose window is not known.
    public static func wantsCompaction(_ usage: Usage?, model: String) -> Bool {
        guard let usage, let window = ModelWindows.window(for: model) else { return false }
        return Double(usage.total) >= Double(window) * compactionShare
    }

    /// Why a compaction's response held no summary, from its stop reason.
    public static func noSummary(stopReason: String?) -> String {
        switch stopReason {
        case "max_tokens": return "the summary ran past its length"
        case "model_context_window_exceeded": return "the conversation is too long for the model to summarize"
        case "tool_use": return "the summarizer called a tool instead of writing the summary"
        case "refusal": return "the AI declined to summarize it"
        default: return "the API sent back no summary"
        }
    }

    /// The scene's tools, streamed as the model writes them; their input is checked here before it is used.
    public static let tools: [[String: Any]] = [
        [
            "name": "replace_in_scene",
            "description": "Replace one exact stretch of the movie file's text with new text. `old` must appear in the file exactly once, character for character, including indentation; include enough of the surrounding lines to make it unique. The app applies the change, reads the movie with the Liven engine and answers with the checker's summary, or with the engine's error and its line, in which case nothing was saved.",
            "input_schema": [
                "type": "object",
                "properties": [
                    "old": ["type": "string", "description": "The text to replace, exactly as it appears in the file."],
                    "new": ["type": "string", "description": "The text to put in its place."],
                ],
                "required": ["old", "new"],
                "additionalProperties": false,
            ] as [String: Any],
            "eager_input_streaming": true,
        ],
        [
            "name": "write_scene",
            "description": "Write the whole movie file, in place of what it holds. Use it for a new movie or a change to most of the file; for a change to part of it, use replace_in_scene. The app reads the movie with the Liven engine and answers with the checker's summary, or with the engine's error and its line, in which case nothing was saved.",
            "input_schema": [
                "type": "object",
                "properties": ["text": ["type": "string", "description": "The whole file."]],
                "required": ["text"],
                "additionalProperties": false,
            ] as [String: Any],
            "eager_input_streaming": true,
        ],
        [
            "name": "draw_frame",
            "description": "Draw one moment of the movie as it stands, its last change that read, and see it as an image; with `through`, draw `count` moments from `at` to `through` in one picture, each over its time, to see motion; with `state` in place of `at`, draw the movie as it stands in one of its [state.*] pictures. Changes nothing. Use it to look at your work whenever a change is something to be seen, such as a pose, a direction, a color or a motion.",
            "input_schema": [
                "type": "object",
                "properties": [
                    "at": ["type": ["number", "string"], "description": "The moment: a time in seconds, or the name of one of the movie's markers, the keys of its `[beats]`."],
                    "through": ["type": ["number", "string"], "description": "For a strip of moments: the last, a time in seconds or a marker's name, later than `at`."],
                    "count": ["type": "integer", "minimum": 2, "maximum": 24, "description": "For a strip: how many moments, evenly from `at` to `through`; 8 when not given."],
                    "guides": ["type": "boolean", "description": "Draw each path's anchors as dots and its control points as smaller dots on hairlines to their anchors, each move's `along` as a hairline, and the path a thing a `frame` formula or a simulation moves takes over the movie, ticked at each frame, over the frame or each frame of a strip, in a color no style has. False when not given."],
                    "state": ["type": "string", "description": "Draw the movie as it stands in this state, with no timing: every thing at rest with the state's values. `rest` is the movie as written. Give it in place of `at`; not beside `through`."],
                ],
                "additionalProperties": false,
            ] as [String: Any],
            "eager_input_streaming": true,
        ],
        [
            "name": "take_member",
            "description": "Take a member of the External Cast, a cast member, a picture or a font of the library's, beside the movie, so the movie can use it: it is copied with the files it carries. Where the movie already has a member of that name, that one is used and nothing is copied. Changes nothing in the movie file; the answer says how to use the member.",
            "input_schema": [
                "type": "object",
                "properties": ["name": ["type": "string", "description": "The member's name, as the cast lists it."]],
                "required": ["name"],
                "additionalProperties": false,
            ] as [String: Any],
            "eager_input_streaming": true,
        ],
        [
            "name": "list_fonts",
            "description": "List the fonts a `text` shape's `font` can name: those beside the movie first, then the library's, then the Mac's, each by the name `font` takes and the name a person reads. The whole list is long, so give `matching` whenever you know part of the name. Changes nothing.",
            "input_schema": [
                "type": "object",
                "properties": ["matching": ["type": "string", "description": "Part of a face's name or its family's, in any case, such as `garamond` or `script`: only the faces that hold it are listed."]],
                "additionalProperties": false,
            ] as [String: Any],
            "eager_input_streaming": true,
        ],
        [
            "name": "evaluate_formula",
            "description": "Work one Bingo formula out against the movie as it stands, its last change that read, and answer with its value, a number, a point or a word in quotes, as `liven bingo --eval` prints it; a formula that breaks is answered with where and why, as the checker says it. The movie's `bingo` block, markers and things are in scope. Changes nothing.",
            "input_schema": [
                "type": "object",
                "properties": [
                    "formula": ["type": "string", "description": "The formula, as a movie writes it after `=`, such as `at('ball', 2)` or `hit('ball', 0, 'floor')`."],
                    "at": ["type": "number", "description": "The movie's time, in seconds, that `t` and the readers read; 0 when not given."],
                    "thing": ["type": "string", "description": "A shape's `id` or a group's name: the formula is worked out as one of that thing's own, with `pose` its acts' value of `key`."],
                    "key": ["type": "string", "enum": Scene.frameKeys, "description": "Which of the thing's values `pose` is, a `frame` key its kind takes; `at` when not given."],
                ],
                "required": ["formula"],
                "additionalProperties": false,
            ] as [String: Any],
            "eager_input_streaming": true,
        ],
        [
            "name": "trace_values",
            "description": "A thing's values down the movie's time, as `liven trace` prints them: one line a moment, each of its `frame` formulas' keys and, for a simulated thing, its `place`, `velocity` and `state` values, or the one `key` asked for; then each thing it hit and when. Changes nothing.",
            "input_schema": [
                "type": "object",
                "properties": [
                    "thing": ["type": "string", "description": "A shape's `id`, a group's name, or where the file writes it, as `shape[3]`."],
                    "key": ["type": "string", "description": "One value to trace: a `frame` key (`at`, `size`, `tilt`, `opacity`, `scale`, `skew`, `color`, `stroke`, `stroke_width`, `radius`, `draw`, `text`), `place`, `velocity` or a state's name. Every value the thing has when not given."],
                    "every": ["type": "number", "exclusiveMinimum": 0, "description": "Seconds between lines; 0.25 when not given."],
                ],
                "required": ["thing"],
                "additionalProperties": false,
            ] as [String: Any],
            "eager_input_streaming": true,
        ],
        [
            "name": "read_narration",
            "description": "Read the movie's narration, the words spoken over it, as `liven words` prints them: each line with the time it starts, under a header saying how many words and lines it has, where it ends and whether its times are estimated. With `phrase`, each place that phrase is spoken instead, with its time and its line, as `liven words --find` prints them. Changes nothing.",
            "input_schema": [
                "type": "object",
                "properties": ["phrase": ["type": "string", "description": "Words of the narration, in any case and without punctuation, such as `comes back as a picture`: where each place they are spoken is."]],
                "additionalProperties": false,
            ] as [String: Any],
            "eager_input_streaming": true,
        ],
        [
            "name": "write_member",
            "description": "Write a member of the cast as a whole file, `props/<name>.toml` beside the movie, in place of any cast member's file of that name there. Use it to make a member no part of the cast has, before the movie uses it. The app reads the cast member with the Liven engine, standing alone in the day look of the movie's manner, and answers with the checker's summary, or with the engine's error and its line, in which case nothing was saved. The movie file is not changed.",
            "input_schema": [
                "type": "object",
                "properties": [
                    "name": ["type": "string", "description": "The member's name, its file's name without `.toml`: lowercase words joined by hyphens, with no dot and no slash."],
                    "text": ["type": "string", "description": "The cast member's whole file."],
                ],
                "required": ["name", "text"],
                "additionalProperties": false,
            ] as [String: Any],
            "eager_input_streaming": true,
        ],
        [
            "name": "draw_cast_member",
            "description": "Draw a cast member beside the movie, `props/<name>.toml`, standing alone on a ground of the movie's manner, and see it as an image. Changes nothing. Draw a member you make on each of the manner's grounds after every change to it, and look before you use it.",
            "input_schema": [
                "type": "object",
                "properties": [
                    "name": ["type": "string", "description": "The cast member's name, its file's name in `props/` beside the movie without `.toml`."],
                    "ground": ["type": "string", "enum": ["day", "night"], "description": "The ground: `day` draws it in the day look of the movie's manner, and `night` in its night look; a manner with one look, as Neomod has, draws both on its one ground. `day` when not given."],
                    "size": ["type": "number", "exclusiveMinimum": 0, "description": "The height in pixels to draw it at, which chooses the form a sprite of that height takes. The cast member's own `height` when not given."],
                    "form": ["type": "string", "description": "A form to draw at its own size: `full`, or the name of one of the cast member's `[form.<name>]` tables, such as `small` or `mark`. Not beside `size`."],
                    "expression": ["type": "string", "description": "An expression to draw its face in, one of its face set's, such as `worried`; for a member whose file holds `[face]`. Its resting face when not given."],
                    "guides": ["type": "boolean", "description": "Draw each path's anchors as dots and its control points as smaller dots on hairlines to their anchors, in a color no style has. False when not given."],
                ],
                "required": ["name"],
                "additionalProperties": false,
            ] as [String: Any],
            "eager_input_streaming": true,
        ],
        [
            "name": "write_treatment",
            "description": "Write the movie's treatment, `<scene>.treatment.md` beside the movie, as a whole file in place of any there: the story of a reference the user gave, shot by shot, in markdown. The engine never reads it. The movie file is not changed.",
            "input_schema": [
                "type": "object",
                "properties": ["text": ["type": "string", "description": "The whole treatment, in markdown."]],
                "required": ["text"],
                "additionalProperties": false,
            ] as [String: Any],
            "eager_input_streaming": true,
        ],
        [
            "name": "write_script",
            "description": "Write the movie's script, `<scene>.script.md` beside the movie, as a whole file in place of any there: the narration's spoken words. Name it in the movie's `[narration]` as `script`, with its `rate`; the app makes the words file from it, estimated at that rate, whenever the movie names it and no take. The movie file is not changed by this tool. \(ClaudeCode.annotatingScript)",
            "input_schema": [
                "type": "object",
                "properties": ["text": ["type": "string", "description": "The whole script: the words to be spoken, as prose, with the cast annotations in HTML comments."]],
                "required": ["text"],
                "additionalProperties": false,
            ] as [String: Any],
            "eager_input_streaming": true,
        ],
        [
            "name": Proposal.tool,
            "description": "Show the user two to four choices of what to do next as buttons under your reply, each with what it would write. Calling it ends your turn: write nothing after it, and change nothing before the user chooses. Their choice, or what they type instead, arrives as their next message.",
            "input_schema": Proposal.schema,
            "eager_input_streaming": true,
        ],
    ]

    /// An audition's tools: the movie's own member tools, `write_member` and `draw_cast_member`, which reach the
    /// roster's files by name wherever they are, and `list_fonts`. None changes the movie file.
    public static var auditionTools: [[String: Any]] {
        tools.filter { ["write_member", "draw_cast_member", "list_fonts"].contains($0["name"] as? String ?? "") }
    }

    /// A cast member's tools: the two that change the cast member file, the one that draws it standing alone on a ground at a size
    /// or a form, and `list_fonts`. None reads a scene's time, beats, narration or cast.
    public static let castMemberTools: [[String: Any]] = [
        [
            "name": "replace_in_cast_member",
            "description": "Replace one exact stretch of the member's file's text with new text. `old` must appear in the file exactly once, character for character, including indentation; include enough of the surrounding lines to make it unique. The app applies the change, reads the cast member with the Liven engine, drawn standing alone, and answers with the checker's summary, or with the engine's error and its line, in which case nothing was saved.",
            "input_schema": [
                "type": "object",
                "properties": [
                    "old": ["type": "string", "description": "The text to replace, exactly as it appears in the file."],
                    "new": ["type": "string", "description": "The text to put in its place."],
                ],
                "required": ["old", "new"],
                "additionalProperties": false,
            ] as [String: Any],
            "eager_input_streaming": true,
        ],
        [
            "name": "write_cast_member",
            "description": "Write the cast member's whole file, in place of what it holds. Use it for a new member or a change to most of the file; for a change to part of it, use replace_in_cast_member. The app reads the cast member with the Liven engine, drawn standing alone, and answers with the checker's summary, or with the engine's error and its line, in which case nothing was saved.",
            "input_schema": [
                "type": "object",
                "properties": ["text": ["type": "string", "description": "The whole file."]],
                "required": ["text"],
                "additionalProperties": false,
            ] as [String: Any],
            "eager_input_streaming": true,
        ],
        [
            "name": "draw_cast_member",
            "description": "Draw the cast member as it stands, its last change that read, standing alone on a ground of the movie's manner, and see it as an image. Changes nothing. Draw it on each of the manner's grounds after every change, and look before you report.",
            "input_schema": [
                "type": "object",
                "properties": [
                    "ground": ["type": "string", "enum": ["day", "night"], "description": "The ground: `day` draws it in the day look of the movie's manner, and `night` in its night look; a manner with one look, as Neomod has, draws both on its one ground. `day` when not given."],
                    "size": ["type": "number", "exclusiveMinimum": 0, "description": "The height in pixels to draw it at, which chooses the form a sprite of that height takes. The cast member's own `height` when not given."],
                    "form": ["type": "string", "description": "A form to draw at its own size: `full`, or the name of one of the cast member's `[form.<name>]` tables, such as `small` or `mark`. Not beside `size`."],
                    "expression": ["type": "string", "description": "An expression to draw its face in, one of its face set's, such as `worried`; for a member whose file holds `[face]`. Its resting face when not given."],
                    "guides": ["type": "boolean", "description": "Draw each path's anchors as dots and its control points as smaller dots on hairlines to their anchors, in a color no style has. False when not given."],
                ],
                "additionalProperties": false,
            ] as [String: Any],
            "eager_input_streaming": true,
        ],
        tools.first { $0["name"] as? String == "list_fonts" }!,
    ]

    /// What the model is told, the reference first, with the scene's manner's rules for drawing a thing (`manner`, its
    /// text cut as `Reference.manner` cuts it; `own` whether it is the scene's own style's or the one the cast falls
    /// back to) after it, then the curves and moves `catalog` holds, the behaviors
    /// `behaviors` holds and Bingo, the very text `liven curves`, `liven moves`, `liven behaviors` and `liven bingo` print: all are the same on every request, so they are cached.
    /// `withheld` is the kinds of shape the app does not offer (`Offering.withheld`), which it is told not to use, and
    /// `choreographies` the choreographies (`Offering.withheldChoreographies`).
    public static func system(reference: String?, manner: Manner? = nil, own: Bool = true, catalog: MotionCatalog = MotionCatalog(folders: []),
                              behaviors: BehaviorCatalog = BehaviorCatalog(folders: []), withheld: [String] = [],
                              choreographies: [String] = []) -> [[String: Any]] {
        var blocks: [[String: Any]] = []
        if let reference {
            var text = "The reference for Liven's movie and style files:\n\n" + reference
            if let manner {
                text += "\n\n\(manner.name), " + (own ? "the drawing manner of the movie's style" : "the drawing manner the cast falls back to") + ":\n\n" + Reference.manner(manner.text)
            }
            blocks.append(["type": "text", "text": text])
        }
        let motion = ["The curves an act's `ease` can name:"] + MotionCatalog.text() + ["", "The named moves a shape or group can `enter`, `leave` or `accent` with:"] + MotionCatalog.text(moves: catalog.moves)
            + ["", "The behaviors a shape, sprite or group can `behave` by:"] + BehaviorCatalog.text(behaviors: behaviors.entries)
            + ["", ClaudeCode.bingo]
        blocks.append(["type": "text", "text": motion.joined(separator: "\n")])
        blocks.append(["type": "text", "text": """
            You are working inside Liven, a macOS app that draws full-frame graphics, moving or still, from a movie file written in TOML. The user is looking at the movie in the app, which redraws it each time the file is saved.

            Each message from the user gives the movie file's path and its text as it stands, then what they want. Change the movie to do it, only with the two tools that change it: replace_in_scene for part of the file, write_scene for the whole of it. The movie may be empty, and then you write it. Keep the file's comments, and keep it a movie the engine reads.

            \(ClaudeCode.naming)

            \(ClaudeCode.lettering)

            \(ClaudeCode.drawing(manner, own: own))

            To find a face the user has not named, call list_fonts, with `matching` a part of its name where you know one: it lists the fonts `font` can name, those beside the movie first, then the library's, then the Mac's.

            To read the movie's narration, call read_narration: it gives each line with the time it starts, and with `phrase`, each place a phrase is spoken.

            \(ClaudeCode.scripting)

            \(ClaudeCode.behaving)

            \(ClaudeCode.treating(treatment: "call write_treatment with the whole treatment", script: "call write_script with the movie's script"))

            \(ClaudeCode.proposing(tool: Proposal.tool))

            \(ClaudeCode.casting(manner))
            \(ClaudeCode.materials)
            To take a member of the External Cast, call take_member with its name.
            To make a member, call write_member with its name and the cast member's whole file, which writes `props/<name>.toml` beside the movie; to draw it standing alone, \(manner?.twoGrounds == true ? "call draw_cast_member with its name and `ground` `day`, then `night`, and look at both" : "call draw_cast_member with its name, which draws it on its manner's one ground, and look at it").

            \(ClaudeCode.facing(manner, listing: "To see a member beside the movie in an expression, call draw_cast_member with its name and `expression`."))

            \(ClaudeCode.referring)

            \(ClaudeCode.breakingDown)

            \(ClaudeCode.shotWorking(listing: ClaudeCode.shotsListed, cards: ClaudeCode.cardsDrawn))

            \(ClaudeCode.arrangingStates)
            \(ClaudeCode.withholding(withheld, choreographies: choreographies).map { "\n\($0)\n" } ?? "")
            After each change the app reads the movie with the engine and answers with the checker's summary, or with the engine's error and its line; a change that does not read is not saved, so mend it and try again.

            To see a moment of the movie, call draw_frame with a time in seconds or a marker's name, and look at the image it answers with. Whenever your change is something to be seen, such as a pose, a direction or a color, draw a frame of it and look before you finish. To see motion, give draw_frame `through` as well, and it draws eight moments (or `count`) from `at` to `through` in one picture; whenever your change is motion, draw a strip of it and look before you finish. To see one of the movie's [state.*] pictures, give draw_frame `state` with its name in place of `at`; draw each state's picture and look at it before you look at the motion between them.

            \(ClaudeCode.guiding("give draw_frame `guides: true`"))

            \(ClaudeCode.reading(formula: "call evaluate_formula with the formula, `at` and, to read as a thing's own, `thing`", trace: "call trace_values with the thing's name"))

            \(ClaudeCode.moving)

            \(ClaudeCode.pacing(words: "call read_narration", find: "call read_narration with the phrase", check: "read the checker's summary each change answers with, its markers among it", trace: "call trace_values with the thing's name"))

            When the movie does what was asked, finish with one or two sentences saying what you changed.
            """])
        blocks[blocks.count - 1]["cache_control"] = ["type": "ephemeral"]
        return blocks
    }

    /// What the model is told when the document is a cast member, a member of the cast drawn standing alone: the part of
    /// the reference a cast member is drawn from (`Reference.castMember`), the manner's rules (`manner`), the kinds of shape and three
    /// built-in members whole, then that the job is to draw the member and nothing else, by the loop of write, draw
    /// alone on its manner's grounds, look and fix. Nothing of acts, beats, narration, moves, behaviors, curves, Bingo's
    /// motion or pacing, and no cast to use or take. The cast member's tools are `replace_in_cast_member`, `write_cast_member`,
    /// `draw_cast_member` and `list_fonts`. `withheld` is the kinds of shape the app does not offer.
    public static func castMemberSystem(reference: String?, manner: Manner? = nil, withheld: [String] = []) -> [[String: Any]] {
        var blocks: [[String: Any]] = []
        if let reference {
            var text = "The part of the reference for Liven's files that a cast member is drawn from:\n\n" + Reference.castMember(reference)
            if let manner { text += "\n\n\(manner.name), the drawing manner this member is drawn in:\n\n" + Reference.manner(manner.text) }
            blocks.append(["type": "text", "text": text])
        }
        blocks.append(["type": "text", "text": "The kinds of shape:\n\n" + ShapeKinds.listing + "\n\n" + ClaudeCode.members(manner)])
        blocks.append(["type": "text", "text": """
            You are working inside Liven, a macOS app that draws full-frame graphics from files written in TOML. The user is looking at a cast member in the app: a member of the cast, drawn standing alone, which the app redraws each time the file is saved. Your job is to draw this member and nothing else.

            Each message from the user gives the member's file's path and its text as it stands, then what they want. Change the cast member to do it, only with the two tools that change it: replace_in_cast_member for part of the file, write_cast_member for the whole of it. \(ClaudeCode.overStarter), and keep it a cast member the engine reads.

            \(ClaudeCode.stillness)

            \(ClaudeCode.olderMemberWords)

            \(ClaudeCode.castMemberNaming)

            \(ClaudeCode.castMemberDrawing(manner))

            \(ClaudeCode.memberFaces(check: "draw it in one by calling draw_cast_member with `expression` `worried`"))

            \(ClaudeCode.stillLettering)

            To find a face the user has not named, call list_fonts, with `matching` a part of its name where you know one.

            \(ClaudeCode.stillScripting)
            \(ClaudeCode.withholding(withheld).map { "\n\($0)\n" } ?? "")
            After each change the app reads the cast member with the engine, drawn standing alone, and answers with the checker's summary, or with the engine's error and its line; a change that does not read is not saved, so mend it and try again.

            \(ClaudeCode.drawingLoop(day: "call draw_cast_member with `ground` `day`", night: manner?.twoGrounds == true ? "call it again with `ground` `night`" : nil, form: "call draw_cast_member with `form` `small` or `mark`, which draws that form at its own height", manner: manner))

            \(ClaudeCode.castMemberGuiding("give draw_cast_member `guides: true`"))

            When the member is drawn as asked, finish with one or two sentences saying what you drew or changed.
            """])
        blocks[blocks.count - 1]["cache_control"] = ["type": "ephemeral"]
        return blocks
    }

    /// What the model is told while the Audition is up: the cast member branch's words widened to the members on
    /// audition, each named with its file and its part, in the movie's manner, with the movie file left alone. Its tools
    /// are `auditionTools`.
    public static func auditionSystem(reference: String?, roster: [Auditioned], manner: Manner? = nil, withheld: [String] = []) -> [[String: Any]] {
        var blocks: [[String: Any]] = []
        if let reference {
            var text = "The part of the reference for Liven's files that a cast member is drawn from:\n\n" + Reference.castMember(reference)
            if let manner { text += "\n\n\(manner.name), the drawing manner these members are drawn in:\n\n" + Reference.manner(manner.text) }
            blocks.append(["type": "text", "text": text])
        }
        blocks.append(["type": "text", "text": "The kinds of shape:\n\n" + ShapeKinds.listing + "\n\n" + ClaudeCode.members(manner)])
        let members = roster.map { "- \($0.line)" }.joined(separator: "\n")
        blocks.append(["type": "text", "text": """
            You are working inside Liven, a macOS app that draws full-frame graphics from files written in TOML. The user has the Audition up for the movie: members of its cast on audition, each drawn standing alone as it was when it came on beside how it is now, which the app redraws each time a member's file is saved. Your job is to refine these members and nothing else. The members on audition:

            \(members)

            Each message from the user gives the movie's file and its text, then what they want. Change the members to do it, only with write_member, which writes a member's whole file: name a member on audition by its name and it is written to its file above, wherever that is. Keep each a cast member the engine reads, and change no other file.

            \(ClaudeCode.auditionStillness)

            \(ClaudeCode.olderMemberWords)

            \(ClaudeCode.castMemberNaming)

            \(ClaudeCode.castMemberDrawing(manner, members: true))

            \(ClaudeCode.memberFaces(check: "draw it in one by calling draw_cast_member with its `name` and `expression` `worried`"))

            \(ClaudeCode.stillLettering)

            To find a face the user has not named, call list_fonts, with `matching` a part of its name where you know one.

            \(ClaudeCode.stillScripting)
            \(ClaudeCode.withholding(withheld).map { "\n\($0)\n" } ?? "")
            After each write the app reads the member with the engine, drawn standing alone, and answers with the checker's summary, or with the engine's error and its line; a member that does not read is not saved, so mend it and try again.

            \(ClaudeCode.drawingLoop(day: "call draw_cast_member with its `name` and `ground` `day`", night: manner?.twoGrounds == true ? "call it again with `ground` `night`" : nil, form: "call draw_cast_member with `form` `small` or `mark`, which draws that form at its own height", manner: manner, members: true))

            \(ClaudeCode.castMemberGuiding("give draw_cast_member `guides: true`"))

            When the members are drawn as asked, finish with one or two sentences saying what you drew or changed, member by member.
            """])
        blocks[blocks.count - 1]["cache_control"] = ["type": "ephemeral"]
        return blocks
    }

    /// The body of one request.
    /// `effort` is sent as `output_config.effort`; none sends no `output_config`, for a model that takes no effort.
    public static func body(model: String, system: [[String: Any]], messages: [[String: Any]], stream: Bool = true, tools: [[String: Any]]? = AnthropicAPI.tools, maxTokens: Int = AnthropicAPI.maxTokens, effort: String? = AnthropicAPI.effort) -> [String: Any] {
        var body: [String: Any] = [
            "model": model,
            "max_tokens": maxTokens,
            "stream": stream,
            "system": system,
            "messages": messages,
        ]
        if let effort { body["output_config"] = ["effort": effort] }
        if let tools { body["tools"] = tools }
        if takesFallbacks(model) { body["fallbacks"] = "default" }
        return body
    }

    /// The user's turn: the frame at the playhead when there is one, then where the scene is, its text as it stands,
    /// what the user is looking at, and what they asked.
    /// `cast-member` says the file is a cast member rather than a scene.
    /// `history` is the conversation as last sent: where its latest copy of the file is this text, and its latest
    /// picture of the Stage these bytes, the turn says each is unchanged in a line in place of sending it again. Turns
    /// already sent are never edited, so the history stays a prefix of every later request. After a compaction the
    /// history holds no copy, and both go in full.
    public static func userTurn(prompt: String, scene: URL, text: String, context: PromptContext = PromptContext(), castMember: Bool = false,
                                history: [[String: Any]] = []) -> [String: Any] {
        let header = fileHeader(scene: scene, castMember: castMember)
        let held = "It holds:\n\n" + (text.isEmpty ? "(The file is empty.)" : "```toml\n\(text)\(text.hasSuffix("\n") ? "" : "\n")```") + "\n\n"
        let same = unchanged(in: history, header: header, held: held, frame: context.frame)
        var content: [[String: Any]] = []
        func image(_ data: Data, mediaType: String = "image/png") -> Int {
            content.append(["type": "image", "source": ["type": "base64", "media_type": mediaType, "data": data.base64EncodedString()]])
            return content.count
        }
        // The canvas first, then each member the sentence names, then the reference's pictures, then the boards of
        // the shots it names, then each linked picture, numbered as the request holds them.
        if let frame = context.frame, !same.frame { _ = image(frame) }
        let members = context.named.map { $0.picture.map { PromptContext.MemberPicture.image(image($0)) } }
        let references = context.references.map { PromptContext.MemberPicture.image(image($0.picture)) }
        let boards = context.boards.map { PromptContext.MemberPicture.image(image($0.picture)) }
        let links = context.links.map { link -> PromptContext.MemberPicture? in
            guard case .picture(let data, let mediaType) = link.kind else { return nil }
            return .image(image(data, mediaType: mediaType))
        }
        let picture: PromptContext.Picture? = context.frame == nil ? nil : same.frame ? .unchanged : .attached
        let asked = context.text(before: prompt, picture: picture, members: members, references: references,
                                 boards: boards, links: links)
        content.append(["type": "text", "text": header + (same.file ? unchangedFile : held) + asked])
        return ["role": "user", "content": content]
    }

    /// How a turn names the file it carries.
    static func fileHeader(scene: URL, castMember: Bool) -> String {
        "The \(castMember ? "member's" : "movie") file is `\(scene.path)`. "
    }

    /// What a turn says in place of a file it sent before unchanged.
    public static let unchangedFile = "It is unchanged since its last copy above.\n\n"

    /// The calls that change the file a turn carries.
    static let fileChangingTools: Set<String> = ["replace_in_scene", "write_scene", "replace_in_cast_member", "write_cast_member"]
    /// The calls that answer with a picture of their own.
    static let drawingTools: Set<String> = ["draw_frame", "draw_cast_member"]

    /// Whether the history's latest copy of the file under this header is `held`, and whether its latest picture of
    /// the Stage is `frame`, reading back from the last turn the user sent: a turn that said either was unchanged
    /// points further back, and a turn that sent a different one, or a history with no turn that sent one, answers no.
    /// A call that changed the file after a copy answers no for both, since what the model last knew is its own edit,
    /// which an undo may since have taken back to that copy; a call that drew a picture answers no for the picture, so
    /// "the last one above" is never one the model drew.
    static func unchanged(in history: [[String: Any]], header: String, held: String, frame: Data?) -> (file: Bool, frame: Bool) {
        var file: Bool?
        var picture: Bool? = frame == nil ? false : nil
        for message in history.reversed() {
            let content = message["content"] as? [[String: Any]] ?? []
            if message["role"] as? String == "assistant" {
                let called = Set(content.filter { $0["type"] as? String == "tool_use" }.compactMap { $0["name"] as? String })
                if !called.isDisjoint(with: fileChangingTools) { return (file ?? false, picture ?? false) }
                if picture == nil, !called.isDisjoint(with: drawingTools) { picture = false }
                continue
            }
            guard message["role"] as? String == "user", let last = content.last, last["type"] as? String == "text",
                  let text = last["text"] as? String, text.hasPrefix(header) else { continue }
            let rest = text.dropFirst(header.count)
            if file == nil, !rest.hasPrefix(unchangedFile) { file = rest.hasPrefix(held) }
            if picture == nil, !text.contains(PromptContext.unchangedPicture), let frame {
                let first = content.first
                let data = first?["type"] as? String == "image" ? (first?["source"] as? [String: Any])?["data"] as? String : nil
                picture = data == frame.base64EncodedString()
            }
            if let file, let picture { return (file, picture) }
        }
        return (file ?? false, picture ?? false)
    }

    /// An error body's message, in the API's words; nil when the body is not one.
    public static func errorMessage(_ data: Data) -> String? {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let error = object["error"] as? [String: Any], let message = error["message"] as? String else { return nil }
        return message
    }

    /// The models a key may use, from `/v1/models`, newest first as the API lists them, with the effort levels each takes, read from its `capabilities.effort`: a level is
    /// taken when the leaf under its name says `supported`, and none when effort itself is not supported. A model the
    /// list says nothing about effort for takes none.
    public static func models(_ data: Data) -> [ModelChoice] {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any], let list = object["data"] as? [[String: Any]] else { return [] }
        return list.compactMap { model in
            guard let id = model["id"] as? String else { return nil }
            let effort = (model["capabilities"] as? [String: Any])?["effort"] as? [String: Any]
            func supported(_ node: Any?) -> Bool { (node as? [String: Any])?["supported"] as? Bool == true }
            let levels = supported(effort) ? Effort.allCases.filter { supported(effort?[$0.rawValue]) } : []
            return ModelChoice(value: id, displayName: model["display_name"] as? String ?? id, effortLevels: levels)
        }
    }
}

// MARK: - The stream

/// One response, put together from its events, and reported as the reply's events as it arrives. Every block is kept
/// as the API sent it, thinking with its signature included, since the next request must send the turn back unchanged.
public struct MessageReader {
    public private(set) var blocks: [[String: Any]] = []
    public private(set) var stopReason: String?
    public private(set) var stopCategory: String?
    /// The stream's own error event, in the API's words.
    public private(set) var error: String?
    /// The scene file's name, which the two tools that change it act on.
    public let scene: String
    /// The tool input as it streams, by block index.
    private var partial: [Int: String] = [:]
    private var indices: [Int: Int] = [:]
    /// The request's tokens: those `message_start` gives, with what `message_delta` gives over them.
    private var usage: [String: Int] = [:]
    /// Whether the last thing reported was text, so a second text block is set apart from the first.
    private var lastWasText = false

    public init(scene: String = "") { self.scene = scene }

    /// Reads one line of the event stream; a `data:` line is an event, and what it adds to the reply comes back.
    public mutating func read(_ line: String) -> [TurnEvent] {
        guard line.hasPrefix("data:") else { return [] }
        let json = line.dropFirst(5).trimmingCharacters(in: .whitespaces)
        guard let data = json.data(using: .utf8), let event = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [] }
        switch event["type"] as? String {
        case "message_start":
            let message = event["message"] as? [String: Any] ?? [:]
            take(message["usage"])
            return (message["model"] as? String).map { [.model($0)] } ?? []
        case "content_block_start":
            guard let index = event["index"] as? Int, var block = event["content_block"] as? [String: Any] else { return [] }
            if block["type"] as? String == "tool_use" { block["input"] = [String: Any]() }
            indices[index] = blocks.count
            blocks.append(block)
            switch block["type"] as? String {
            case "thinking", "redacted_thinking":
                lastWasText = false
                return [.thinking("")]
            case "text":
                var events: [TurnEvent] = lastWasText ? [.text("\n\n")] : []
                if let text = block["text"] as? String, !text.isEmpty {
                    events.append(.text(text))
                    lastWasText = true
                }
                return events
            case "tool_use":
                guard let id = block["id"] as? String else { return [] }
                lastWasText = false
                return [.toolStarted(id: id, name: block["name"] as? String ?? "")]
            default:
                return []
            }
        case "content_block_delta":
            guard let index = event["index"] as? Int, let at = indices[index], let delta = event["delta"] as? [String: Any] else { return [] }
            switch delta["type"] as? String {
            case "text_delta":
                let text = delta["text"] as? String ?? ""
                blocks[at]["text"] = (blocks[at]["text"] as? String ?? "") + text
                guard !text.isEmpty else { return [] }
                lastWasText = true
                return [.text(text)]
            case "thinking_delta":
                let text = delta["thinking"] as? String ?? ""
                blocks[at]["thinking"] = (blocks[at]["thinking"] as? String ?? "") + text
                return text.isEmpty ? [] : [.thinking(text)]
            case "signature_delta":
                blocks[at]["signature"] = (blocks[at]["signature"] as? String ?? "") + (delta["signature"] as? String ?? "")
                return []
            case "compaction_delta":
                // A threshold compaction's summary comes whole in one delta; an on-demand one has none, its block
                // arriving whole in its start.
                if let content = delta["content"] { blocks[at]["content"] = content }
                return []
            case "input_json_delta":
                partial[index, default: ""] += delta["partial_json"] as? String ?? ""
                return []
            default:
                return []
            }
        case "content_block_stop":
            guard let index = event["index"] as? Int, let at = indices[index], blocks[at]["type"] as? String == "tool_use" else { return [] }
            let text = partial[index] ?? ""
            let input = (text.isEmpty ? Data("{}".utf8) : text.data(using: .utf8)).flatMap({ try? JSONSerialization.jsonObject(with: $0) as? [String: Any] })
            if let input {
                blocks[at]["input"] = input
            } else {
                blocks[at]["input"] = [String: Any]()
                blocks[at]["invalid"] = true
            }
            guard let id = blocks[at]["id"] as? String else { return [] }
            let name = blocks[at]["name"] as? String ?? ""
            return [.toolInput(id: id, input: input.map(ClaudeCode.json) ?? text, target: target(name, input ?? [:]))]
        case "message_delta":
            if let delta = event["delta"] as? [String: Any] {
                if let reason = delta["stop_reason"] as? String { stopReason = reason }
                if let details = delta["stop_details"] as? [String: Any] { stopCategory = details["category"] as? String }
            }
            take(event["usage"])
            guard !usage.isEmpty else { return [] }
            return [.usage(Usage(input: usage["input_tokens"] ?? 0, cacheWrite: usage["cache_creation_input_tokens"] ?? 0,
                                 cacheRead: usage["cache_read_input_tokens"] ?? 0, output: usage["output_tokens"] ?? 0))]
        case "error":
            error = (event["error"] as? [String: Any])?["message"] as? String ?? "The API stopped the stream."
            return []
        default:
            return []
        }
    }

    /// A `usage` object's counts, over those already taken.
    private mutating func take(_ object: Any?) {
        guard let object = object as? [String: Any] else { return }
        for (key, value) in object { if let count = value as? Int { usage[key] = count } }
        if let iterations = object["iterations"] as? [[String: Any]],
           let summarizing = iterations.last(where: { $0["type"] as? String == "compaction" }) {
            summaryTokens = summarizing["output_tokens"] as? Int
        }
    }

    /// How many tokens the summary took, from the compaction's entry under `usage.iterations`; the response's own
    /// usage is zero for a compaction.
    public private(set) var summaryTokens: Int?

    /// What a tool acts on: the scene for the two that change it, the moment for `draw_frame`, or the stretch of a
    /// strip (`1 s to 2 s`).
    private func target(_ name: String, _ input: [String: Any]) -> String {
        switch name {
        case "replace_in_scene", "write_scene": return scene
        case "take_member", "write_member": return input["name"] as? String ?? ""
        case "list_fonts": return input["matching"] as? String ?? ""
        case "evaluate_formula": return input["formula"] as? String ?? ""
        case "trace_values": return input["thing"] as? String ?? ""
        case "read_narration": return input["phrase"] as? String ?? ""
        case Proposal.tool: return input["question"] as? String ?? ""
        case "draw_frame":
            func said(_ key: String) -> String {
                if let number = input[key] as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() { return "\(PromptContext.seconds(number.doubleValue)) s" }
                return input[key] as? String ?? ""
            }
            if let state = input["state"] as? String { return "state `\(state)`" }
            return input["through"] == nil ? said("at") : "\(said("at")) to \(said("through"))"
        default: return ""
        }
    }

    /// What the response said, its text blocks joined.
    public var text: String {
        blocks.filter { $0["type"] as? String == "text" }.compactMap { $0["text"] as? String }.joined(separator: "\n\n")
    }

    /// The calls the model made, in order, each with its input or, where the input did not read, none.
    public var calls: [(id: String, name: String, input: [String: Any]?)] {
        blocks.compactMap { block in
            guard block["type"] as? String == "tool_use", let id = block["id"] as? String else { return nil }
            return (id, block["name"] as? String ?? "", block["invalid"] as? Bool == true ? nil : block["input"] as? [String: Any])
        }
    }

    /// The compaction block the response holds, exactly as the API sent it, signature included, so it can be sent
    /// back unchanged; none where the response holds none, or one whose summary was not written (`content` empty, as
    /// an on-demand compaction sends it, or null, as a threshold compaction leaves it when its summarizer calls a tool).
    public var compaction: [String: Any]? {
        blocks.first { $0["type"] as? String == "compaction" && ($0["content"] as? String)?.isEmpty == false }
    }

    /// The assistant turn to send back. After a fallback in the middle of the turn, the thinking and the tool calls
    /// before its last switch point are left out, as the API asks; everything else goes back as it came.
    public var turn: [String: Any] {
        var content = blocks.map { block -> [String: Any] in
            var block = block
            block["invalid"] = nil
            return block
        }
        if let last = content.lastIndex(where: { $0["type"] as? String == "fallback" }) {
            content = content.enumerated().filter { index, block in
                index >= last || !["thinking", "redacted_thinking", "tool_use"].contains(block["type"] as? String ?? "")
            }.map(\.element)
        }
        return ["role": "assistant", "content": content]
    }
}

// MARK: - The tools

/// The scene as the tool loop holds it, and what each tool does to it.
public struct SceneTools {
    public private(set) var file: SceneFile
    let options: OpenOptions
    /// The library whose members `take_member` copies; none where no library is chosen.
    let library: Library?
    /// Whether the file is a cast member, which takes the cast member's tools (`AnthropicAPI.castMemberTools`) and no other.
    public let castMember: Bool
    /// The members on audition, whose names `write_member` and `draw_cast_member` resolve to their files wherever they
    /// are; empty for any other request.
    public var roster: [Auditioned] = []
    /// The looks a member is drawn and checked on alone, by day and by night: the manner's (`Manner.day`, `night`),
    /// the one look for both where the manner has one (`twoGrounds`).
    public var day = Manner.fallback?.day ?? "tug", night = Manner.fallback?.night ?? "tug"
    public var twoGrounds = Manner.fallback?.twoGrounds ?? false

    public init(file: SceneFile, options: OpenOptions, library: Library? = nil, castMember: Bool = false) {
        self.file = file
        self.options = options
        self.library = library
        self.castMember = castMember
    }

    /// The tools the model is offered for this file.
    public var offered: [[String: Any]] { castMember ? AnthropicAPI.castMemberTools : roster.isEmpty ? AnthropicAPI.tools : AnthropicAPI.auditionTools }

    /// One call carried out: the answer for the model, whether it is an error, and for `draw_frame` the frame it
    /// drew as a PNG. A change that reads is saved.
    public mutating func run(_ name: String, _ input: [String: Any]?) -> (answer: String, isError: Bool, picture: Data?) {
        guard let input else { return ("INVALID_JSON: the tool's input did not read as JSON; send the call again.", true, nil) }
        guard offered.contains(where: { $0["name"] as? String == name }) else { return ("There is no tool `\(name)`.", true, nil) }
        if name == "draw_cast_member" { return castMember ? drawCastMember(input) : drawMember(input) }
        if name == "write_member" { return writeMember(input) }
        if name == "write_treatment" || name == "write_script" { return writeBeside(name, input) }
        if name == "draw_frame" { return drawFrame(input) }
        if name == "take_member" { return takeMember(input) }
        if name == "list_fonts" { return listFonts(input) }
        if name == "evaluate_formula" || name == "trace_values" { return readValues(name, input) }
        if name == "read_narration" { return readNarration(input) }
        if name == Proposal.tool {
            return Proposal.read(tool: input, files: []) == nil ? (Proposal.unreadable, true, nil) : (Proposal.shown, false, nil)
        }
        let (answer, isError) = change(name, input)
        return (answer, isError, nil)
    }

    /// A formula worked out, or a thing's values traced, over the scene as the loop holds it, as `liven bingo --eval`
    /// and `liven trace` print them; nothing is changed.
    func readValues(_ name: String, _ input: [String: Any]) -> (answer: String, isError: Bool, picture: Data?) {
        func number(_ key: String) -> Double?? {
            guard let v = input[key] else { return .some(nil) }
            guard let n = v as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID() else { return nil }
            return .some(n.doubleValue)
        }
        let drawing: Drawing
        switch SceneLoad.draw(file, with: options) {
        case .success(let loaded): drawing = loaded.drawing
        case .failure(let refused): return ("Not read: \(refused.description)", true, nil)
        }
        do {
            if name == "evaluate_formula" {
                guard let formula = input["formula"] as? String else { return ("evaluate_formula takes `formula`, a string.", true, nil) }
                guard let at = number("at") else { return ("evaluate_formula takes `at`, a number of seconds.", true, nil) }
                if let thing = input["thing"], !(thing is String) { return ("evaluate_formula takes `thing`, a name.", true, nil) }
                return (try ValueText.eval(formula, scene: drawing, at: at, thing: input["thing"] as? String, key: input["key"] as? String ?? "at"), false, nil)
            }
            guard let thing = input["thing"] as? String else { return ("trace_values takes `thing`, a name.", true, nil) }
            guard let every = number("every") else { return ("trace_values takes `every`, a number of seconds.", true, nil) }
            if let key = input["key"], !(key is String) { return ("trace_values takes `key`, a value's name.", true, nil) }
            return (try ValueText.trace(drawing, thing: thing, key: input["key"] as? String, every: every ?? 0.25).joined(separator: "\n"), false, nil)
        } catch {
            return ("\(error)", true, nil)
        }
    }

    /// The scene's narration, read from the words file beside it as `liven words` prints it; with `phrase`, where it
    /// is spoken, as `liven words --find` prints that, and an error where it is not. The words are never written.
    func readNarration(_ input: [String: Any]) -> (answer: String, isError: Bool, picture: Data?) {
        if let other = input["phrase"], !(other is String) { return ("read_narration takes `phrase`, a string, or nothing.", true, nil) }
        guard let scene = file.url else { return ("The movie has not been saved to a file, so it has no narration beside it.", true, nil) }
        let words = FolderExport.wordsFile(for: scene)
        guard FileManager.default.fileExists(atPath: words.path) else {
            return ("The movie has no narration: there is no \(words.lastPathComponent) beside it. The user makes one by attaching a script or a take to a prompt.", true, nil)
        }
        do {
            let narration = try NarrationWords.read(words)
            if let phrase = input["phrase"] as? String {
                let found = narration.found(phrase, name: words.lastPathComponent)
                return (found.lines.joined(separator: "\n"), !found.spoken, nil)
            }
            return (narration.listing(name: words.lastPathComponent).joined(separator: "\n"), false, nil)
        } catch {
            return ("\(error)", true, nil)
        }
    }

    /// The fonts the scene may name, as `liven fonts` prints them for it: its own `fonts/`, the library's, then the
    /// Mac's; with `matching`, the faces whose name, readable name or family holds it.
    func listFonts(_ input: [String: Any]) -> (answer: String, isError: Bool, picture: Data?) {
        if let other = input["matching"], !(other is String) { return ("list_fonts takes `matching`, a string, or nothing.", true, nil) }
        let catalog = FontCatalog(beside: file.url.map { Cast.fontsFolder(of: $0) }, library: options.fonts)
        var faces = catalog.faces
        let word = (input["matching"] as? String ?? "").trimmingCharacters(in: .whitespaces).lowercased()
        if !word.isEmpty {
            faces = faces.filter { face in [face.name, face.display, face.family].contains { $0.lowercased().contains(word) } }
            if faces.isEmpty { return ("No font's name holds `\(word)`. Call list_fonts with another word, or with none for every font.", false, nil) }
        }
        return (FontCatalog.text(fonts: faces).joined(separator: "\n"), false, nil)
    }

    /// A member of Shared taken beside the scene, as `liven take` takes it; the scene file is not changed.
    func takeMember(_ input: [String: Any]) -> (answer: String, isError: Bool, picture: Data?) {
        guard let name = input["name"] as? String else { return ("take_member takes `name`, a string.", true, nil) }
        guard let scene = file.url else { return ("Not taken: the movie has not been saved to a file, so nothing can stand beside it.", true, nil) }
        do {
            return (try Cast.take(name, into: scene, library: library), false, nil)
        } catch {
            return ("Not taken: \(error)", true, nil)
        }
    }

    /// A frame of the scene as the loop holds it, at a time in seconds or a beat's name, as a modest PNG; with
    /// `through`, a strip of `count` frames (8 unless given) from `at` to `through`.
    func drawFrame(_ input: [String: Any]) -> (answer: String, isError: Bool, picture: Data?) {
        if input["state"] != nil {
            guard let state = input["state"] as? String else { return ("draw_frame takes `state`, the name of one of the movie's [state.*] pictures, or `rest`.", true, nil) }
            guard input["through"] == nil else { return ("`state` draws one picture with no timing; a strip of moments is `at` and `through`, not `state`.", true, nil) }
            let drawing: Drawing
            switch SceneLoad.draw(file, with: options, picture: state) {
            case .success(let loaded): drawing = loaded.drawing
            case .failure(let refused): return ("Not drawn: \(refused.description)", true, nil)
            }
            let guides = input["guides"] as? Bool ?? false
            guard let image = try? (guides ? drawing.image(at: 0, scale: 1, ground: true, guides: true) : drawing.image(at: 0, panels: [])), let png = PromptFrame.png(image) else {
                return ("Not drawn: the state `\(state)` could not be drawn.", true, nil)
            }
            return ("The movie in the state `\(state)`:", false, png)
        }
        let drawing: Drawing
        switch SceneLoad.draw(file, with: options, cards: true) {
        case .success(let loaded): drawing = loaded.drawing
        case .failure(let refused): return ("Not drawn: the engine refuses the movie: \(refused.description)", true, nil)
        }
        let beats = (drawing as? Scene)?.schedule.beats ?? []
        struct Refused: Error {
            let answer: String
            init(_ answer: String) { self.answer = answer }
        }
        /// A moment the call names, with how the answer says it; or the answer that refuses it.
        func when(_ key: String) -> Result<(t: Double, said: String), Refused> {
            let t: Double
            let said: String
            if let number = input[key] as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID() {
                t = number.doubleValue
                said = "\(PromptContext.seconds(t)) s"
            } else if let name = input[key] as? String {
                // Only digits and a point read as seconds: `Double` would also read `inf` and `nan`, which are not times.
                let trimmed = name.trimmingCharacters(in: .whitespaces)
                if let seconds = Double(trimmed), trimmed.allSatisfy({ $0.isASCII && ($0.isNumber || $0 == ".") }) {
                    t = seconds
                    said = "\(PromptContext.seconds(t)) s"
                } else if let beat = beats.first(where: { $0.name == name }) {
                    t = beat.time
                    said = "the marker `\(name)`, \(PromptContext.seconds(t)) s"
                } else {
                    let names = beats.map { "`\($0.name)`" }.joined(separator: ", ")
                    return .failure(Refused("There is no marker `\(name)`; " + (names.isEmpty ? "the movie has no `[beats]`. Give a time in seconds." : "its markers are \(names).")))
                }
            } else {
                return .failure(Refused("draw_frame takes `\(key)`, a time in seconds or the name of a marker."))
            }
            guard t.isFinite, t >= 0, t <= drawing.until else {
                return .failure(Refused("\(PromptContext.seconds(t)) s is outside the movie, which runs from 0 to \(PromptContext.seconds(drawing.until)) s."))
            }
            return .success((t, said))
        }
        let t: Double, moment: String
        switch when("at") {
        case .success(let m): (t, moment) = m
        case .failure(let refused): return (refused.answer, true, nil)
        }
        let guides = input["guides"] as? Bool ?? false
        if input["through"] != nil {
            let last: (t: Double, said: String)
            switch when("through") {
            case .success(let m): last = m
            case .failure(let refused): return (refused.answer, true, nil)
            }
            let count = (input["count"] as? NSNumber)?.intValue ?? 8
            guard (2...24).contains(count) else { return ("A strip is 2 to 24 moments, not \(count).", true, nil) }
            guard last.t > t else { return ("`through` is later than `at`: a strip runs forward in time.", true, nil) }
            // A strip is sent at its own size: its frames are already small, and shrinking it would blur their times.
            guard let image = try? drawing.strip(from: t, to: last.t, count: count, guides: guides), let png = PromptFrame.png(image, longest: max(image.width, image.height)) else {
                return ("Not drawn: the strip could not be drawn.", true, nil)
            }
            return ("Frames from \(moment) to \(last.said):", false, png)
        }
        guard let image = try? (guides ? drawing.image(at: t, scale: 1, ground: true, guides: true) : drawing.image(at: t, panels: [])), let png = PromptFrame.png(image) else {
            return ("Not drawn: the frame at \(PromptContext.seconds(t)) s could not be drawn.", true, nil)
        }
        return ("The frame at \(moment):", false, png)
    }

    /// The cast member standing alone, as the loop holds it, on the day or the night ground, at a height or in a form, as a
    /// modest PNG; as `liven still <member> --style <day>|<night> --size <px>` draws it, the manner's two looks, or
    /// its one look for both where it has one.
    func drawCastMember(_ input: [String: Any]) -> (answer: String, isError: Bool, picture: Data?) {
        guard let url = file.url else { return ("Not drawn: the cast member has not been saved to a file.", true, nil) }
        return drawCastMember(input, url: url, text: file.text, called: "The cast member")
    }

    /// The cast member `props/<name>.toml` beside the scene, drawn standing alone as `drawCastMember` draws the cast member document's.
    func drawMember(_ input: [String: Any]) -> (answer: String, isError: Bool, picture: Data?) {
        let url: URL
        switch memberFile(input["name"], tool: "draw_cast_member") {
        case .success(let found): url = found
        case .failure(let refused): return (refused.message, true, nil)
        }
        guard let text = try? String(contentsOf: url, encoding: .utf8) else {
            if let auditioned = auditioned(at: url), let text = auditioned.text {
                return drawCastMember(input, url: url, text: text, called: "The cast member `\(auditioned.name)`")
            }
            return ("Not drawn: there is no cast member `\(url.deletingPathExtension().lastPathComponent)` beside the movie; write it with write_member first.", true, nil)
        }
        return drawCastMember(input, url: url, text: text, called: "The cast member `\(url.deletingPathExtension().lastPathComponent)`")
    }

    /// The file a member named by a tool's `name` is beside the scene, `props/<name>.toml`, or why there is none: a
    /// scene not yet saved, or a name with a dot or a slash, which would reach outside that folder.
    func memberFile(_ name: Any?, tool: String) -> Result<URL, CastMemberSaving.Refusal> {
        guard let scene = file.url else { return .failure(CastMemberSaving.Refusal(message: "The movie has not been saved to a file, so there is no `props/` beside it.")) }
        guard let typed = name as? String else { return .failure(CastMemberSaving.Refusal(message: "\(tool) takes `name`, the cast member's name.")) }
        // A member on audition is its file, wherever it is: the movie's own, the library's or a built-in's copy.
        if let member = roster.first(where: { $0.name == typed }) { return .success(member.file) }
        do {
            let name = try CastMemberSaving.name(typed)
            return .success(Library.propsFolder(of: scene).appendingPathComponent(name).appendingPathExtension("toml"))
        } catch let refused as CastMemberSaving.Refusal {
            return .failure(CastMemberSaving.Refusal(message: "Not written: \(refused.message) It is written into `props/` beside the movie and nowhere else."))
        } catch {
            return .failure(CastMemberSaving.Refusal(message: "\(error)"))
        }
    }

    /// A member written whole as `props/<name>.toml` beside the scene, once it reads standing alone in the manner's
    /// day look; the scene file is not changed.
    func writeMember(_ input: [String: Any]) -> (answer: String, isError: Bool, picture: Data?) {
        let url: URL
        switch memberFile(input["name"], tool: "write_member") {
        case .success(let found): url = found
        case .failure(let refused): return (refused.message, true, nil)
        }
        guard let text = input["text"] as? String else { return ("write_member takes `text`, the cast member's whole file.", true, nil) }
        let summary: [String]
        do {
            let drawing = try loadDrawing(castMember: url, text: text, style: day, styles: options.styles, moves: options.moves, fonts: options.fonts,
                                          behaviors: options.behaviors, bingo: options.bingo)
            summary = drawing.summary + [drawing.report]
        } catch {
            return ("Not saved: the engine refuses it: \(error)", true, nil)
        }
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(text.utf8).write(to: url, options: .atomic)
        } catch {
            return ("Not saved: \(error)", true, nil)
        }
        return ("\(saved(url)) The checker reads it as:\n" + summary.joined(separator: "\n"), false, nil)
    }

    /// The member on audition edited in `url`; nil for any other file.
    func auditioned(at url: URL) -> Auditioned? {
        roster.first { $0.file.standardizedFileURL == url.standardizedFileURL }
    }

    /// Where `write_member` says it saved `url`: beside the movie, or for a member on audition elsewhere, its path and
    /// what a change there reaches.
    func saved(_ url: URL) -> String {
        if let member = auditioned(at: url), member.part == .shared {
            return "Saved `\(url.path)`, the \(Cast.externalPart)'s `\(member.name)` in the library: the change reaches every movie that uses it."
        }
        if let member = auditioned(at: url), member.part == .builtIn {
            return "Saved `props/\(url.lastPathComponent)` beside the movie, the copy that stands in for the built-in `\(member.name)`."
        }
        guard let scene = file.url, url.deletingLastPathComponent().standardizedFileURL == Library.propsFolder(of: scene).standardizedFileURL else {
            return "Saved `\(url.path)`."
        }
        return "Saved `props/\(url.lastPathComponent)` beside the movie."
    }

    /// A cast member at `url` with `text`, standing alone on the ground `input` names, at its height or form.
    func drawCastMember(_ input: [String: Any], url: URL, text: String, called: String) -> (answer: String, isError: Bool, picture: Data?) {
        let ground = input["ground"] ?? "day"
        guard let groundName = ground as? String, ["day", "night"].contains(groundName) else { return ("draw_cast_member takes `ground`, `day` or `night`.", true, nil) }
        let member: CastMemberFile
        do { member = try CastMemberFile(name: url.deletingPathExtension().lastPathComponent, text: text) } catch { return ("Not drawn: \(error)", true, nil) }
        var size: Double?
        var said = "at its own height"
        if let form = input["form"] {
            guard input["size"] == nil else { return ("Give draw_cast_member `form` or `size`, not both.", true, nil) }
            guard let name = form as? String else { return ("draw_cast_member takes `form`, a form's name.", true, nil) }
            if name != "full" {
                guard let found = member.forms.first(where: { $0.name == name }) else {
                    let names = (["full"] + member.forms.map(\.name)).map { "`\($0)`" }.joined(separator: ", ")
                    return ("The cast member has no form `\(name)`; its forms are \(names).", true, nil)
                }
                size = found.shown
                said = "in its `\(name)` form, \(PromptContext.seconds(found.shown)) px tall"
            } else if let height = member.height {
                size = height
                said = "in its full form, \(PromptContext.seconds(height)) px tall"
            }
        } else if let given = input["size"] {
            guard let n = given as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID(), n.doubleValue > 0, n.doubleValue.isFinite else {
                return ("draw_cast_member takes `size`, a height in pixels above 0.", true, nil)
            }
            size = n.doubleValue
            said = "\(PromptContext.seconds(n.doubleValue)) px tall"
        }
        var expression: String?
        if let given = input["expression"] {
            guard let name = given as? String, !name.isEmpty else { return ("draw_cast_member takes `expression`, an expression's name.", true, nil) }
            expression = name
            said += ", in the expression `\(name)`"
        }
        let style = groundName == "night" ? night : day
        let drawing: Scene
        do {
            drawing = try loadDrawing(castMember: url, text: text, style: style, styles: options.styles, moves: options.moves, fonts: options.fonts,
                                      behaviors: options.behaviors, bingo: options.bingo, size: size, expression: expression)
        } catch {
            return ("Not drawn: the engine refuses the cast member: \(error)", true, nil)
        }
        let guides = input["guides"] as? Bool ?? false
        guard let image = try? (guides ? drawing.image(at: 0, scale: 1, ground: true, guides: true) : drawing.image(at: 0, panels: [])), let png = PromptFrame.png(image) else {
            return ("Not drawn: the cast member could not be drawn.", true, nil)
        }
        return ("\(called) \(twoGrounds ? "on the \(groundName) ground" : "on its manner's one ground"), \(said):", false, png)
    }

    /// A call that changes the scene, carried out.
    mutating func change(_ name: String, _ input: [String: Any]) -> (answer: String, isError: Bool) {
        let text: String
        switch name {
        case "replace_in_scene", "replace_in_cast_member":
            let whole = name == "replace_in_cast_member" ? "write_cast_member" : "write_scene"
            guard let old = input["old"] as? String, let new = input["new"] as? String else { return ("\(name) takes `old` and `new`, both strings.", true) }
            guard !old.isEmpty else { return ("`old` is empty; use \(whole) to write the whole file.", true) }
            let found = file.text.components(separatedBy: old).count - 1
            guard found == 1 else {
                return (found == 0 ? "`old` is not in the file; nothing was changed. Copy it exactly from the file as it stands." : "`old` is in the file \(found) times; nothing was changed. Include more of the lines around it.", true)
            }
            text = file.text.replacingOccurrences(of: old, with: new)
        case "write_scene", "write_cast_member":
            guard let whole = input["text"] as? String else { return ("\(name) takes `text`, a string.", true) }
            text = whole
        default:
            return ("There is no tool `\(name)`.", true)
        }
        var next = file
        do { try next.setText(text) } catch { return ("Not saved: \(error)", true) }
        let summary: [String]
        if castMember, let url = next.url {
            // A cast member is checked as `liven check <member> --style <day>` checks it: standing alone, in the day look of
            // the manner it is drawn in.
            do {
                let drawing = try loadDrawing(castMember: url, text: next.text, style: day, styles: options.styles, moves: options.moves, fonts: options.fonts,
                                              behaviors: options.behaviors, bingo: options.bingo)
                summary = drawing.summary + [drawing.report]
            } catch {
                return ("Not saved: the engine refuses it: \(error)", true)
            }
        } else {
            switch SceneLoad.draw(next, with: options) {
            case .success(let loaded): summary = loaded.drawing.summary + [loaded.drawing.report]
            case .failure(let refused): return ("Not saved: the engine refuses it: \(refused.description)", true)
            }
        }
        do {
            try next.save()
        } catch let changed as SceneFile.ChangedOnDisk {
            if let fresh = try? SceneFile(contentsOf: changed.url) { file = fresh }
            return ("Not saved: the \(castMember ? "cast member" : "movie") file was changed by somebody else while you worked. It now holds:\n\n\(file.text)", true)
        } catch {
            return ("Not saved: \(error)", true)
        }
        file = next
        return ("Saved. The checker reads it as:\n" + summary.joined(separator: "\n") + estimated(), false)
    }

    /// The treatment or the script written whole beside the scene; for the script, the words the scene's narration
    /// then makes. The scene file is not changed.
    func writeBeside(_ name: String, _ input: [String: Any]) -> (answer: String, isError: Bool, picture: Data?) {
        guard let scene = file.url else { return ("\(name) needs a movie saved as a file.", true, nil) }
        guard let text = input["text"] as? String else { return ("\(name) takes `text`, the whole file.", true, nil) }
        let url = name == "write_treatment" ? Treatment.file(for: scene) : Narrating.scriptFile(for: scene)
        do { try Data(text.utf8).write(to: url, options: .atomic) } catch { return ("Not saved: \(error)", true, nil) }
        return ("Saved `\(url.lastPathComponent)` beside the movie." + (name == "write_script" ? estimated() : ""), false, nil)
    }

    /// The words a scene's script alone makes, written where the words file is missing or out of step
    /// (`Narrating.estimate`), and the line that says so; nothing for a cast member, or where nothing was written.
    func estimated() -> String {
        guard !castMember, let scene = file.url else { return "" }
        do {
            guard let write = try Narrating.estimate(scene: scene) else { return "" }
            try write.apply()
            return "\nThe app wrote `\(write.file.lastPathComponent)`, the narration's words estimated from its script."
        } catch {
            return "\nThe narration's words were not made: \(error)"
        }
    }
}

// MARK: - The loop

/// Where the requests go: each body sent comes back as the lines of its event stream. The app's is `URLSession`.
public protocol MessageStream {
    func lines(_ body: [String: Any]) async throws -> AsyncThrowingStream<String, Error>
}

/// One prompt through the API: requests, each answered by carrying out the model's calls, until it stops calling
/// tools, declines, or uses up its rounds.
public struct ToolLoop {
    public var history: [[String: Any]]
    public let model: String
    public let effort: String?
    public let system: [[String: Any]]
    /// What the last request sent took in and gave out, which the automatic compaction is read from; none before the
    /// first, and none again once the conversation is compacted.
    public var lastUsage: Usage?

    public init(history: [[String: Any]] = [], model: String, effort: String? = AnthropicAPI.effort, system: [[String: Any]], lastUsage: Usage? = nil) {
        self.history = history
        self.model = model
        self.effort = effort
        self.system = system
        self.lastUsage = lastUsage
    }

    /// How a compaction came out: the summary in the history's place, with the context before it and the summary's
    /// tokens where the API said them, or the history left as it was and why.
    public enum Compaction: Equatable {
        case compacted(before: Int?, summary: Int?)
        case kept(String)
    }

    /// Whether the last request filled enough of the model's window to compact before the next prompt.
    public var wantsCompaction: Bool { AnthropicAPI.wantsCompaction(lastUsage, model: model) }

    /// Asks the API to summarize the conversation and, where it does, makes its block the whole history, an
    /// assistant message of its own sent back exactly as it came. A response with no summary leaves the history and
    /// says why; a failure throws, the history left as it was. Nothing is asked while the history is empty or ends in
    /// a call with no result, which the API refuses.
    public mutating func compact(focus: String? = nil, tools: [[String: Any]]?, over stream: MessageStream) async throws -> Compaction {
        guard !history.isEmpty else { return .kept("there is no conversation yet") }
        if let last = history.last, last["role"] as? String == "assistant",
           (last["content"] as? [[String: Any]])?.contains(where: { $0["type"] as? String == "tool_use" }) == true {
            return .kept("the last turn has a tool call with no answer yet")
        }
        var reader = MessageReader()
        let body = AnthropicAPI.compactionBody(model: model, system: system, messages: history, tools: tools, effort: effort, focus: focus)
        for try await line in try await stream.lines(body) { _ = reader.read(line) }
        try Task.checkCancellation()
        if let error = reader.error { throw ConnectionFailure(error) }
        guard let block = reader.compaction else { return .kept(AnthropicAPI.noSummary(stopReason: reader.stopReason)) }
        let before = lastUsage?.total
        history = [["role": "assistant", "content": [block]]]
        lastUsage = nil
        return .compacted(before: before, summary: reader.summaryTokens)
    }

    /// Runs the prompt, reporting the reply as it arrives and each tool's answer once it is carried out; a failure
    /// throws. What the loop itself has to say, such as a declined request or the rounds used up, is reported as
    /// text. `history` keeps the conversation, the prompt's turns appended, for the document's next prompt.
    /// Each frame `draw_frame` draws is kept in `pictures` under the call's id, when a folder is given.
    public mutating func run(_ prompt: String, scene: URL, context: PromptContext = PromptContext(), tools: inout SceneTools, over stream: MessageStream, pictures: URL? = nil, report: (TurnEvent) -> Void) async throws {
        // The last turn filled the window past its share: the conversation is summarized before the prompt goes. A
        // compaction that fails leaves the history and the prompt goes all the same.
        if wantsCompaction {
            let outcome: Compaction
            do {
                outcome = try await compact(tools: tools.offered, over: stream)
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                outcome = .kept("\(error)")
            }
            for event in outcome.events { report(event) }
            if case .kept = outcome { report(.text("\n\n")) }
        }
        let start = history.count
        history.append(AnthropicAPI.userTurn(prompt: prompt, scene: scene, text: tools.file.text, context: context, castMember: tools.castMember,
                                             history: history))
        /// Words of the loop's own, set apart from the reply's text when that is what came last.
        func note(_ text: String, after reader: MessageReader?) {
            report(.text(reader?.blocks.last?["type"] as? String == "text" ? "\n\n" + text : text))
        }
        for _ in 0..<AnthropicAPI.rounds {
            var reader = MessageReader(scene: scene.lastPathComponent)
            let body = AnthropicAPI.body(model: model, system: system, messages: history, tools: tools.offered, effort: effort)
            for try await line in try await stream.lines(body) {
                for event in reader.read(line) {
                    if case .usage(let usage) = event { lastUsage = usage }
                    report(event)
                }
            }
            try Task.checkCancellation()
            if let error = reader.error {
                history.removeSubrange(start...)
                throw ConnectionFailure(error)
            }
            history.append(reader.turn)
            switch reader.stopReason {
            case "refusal":
                // The declined turn stays out of the conversation, so the next prompt starts clean.
                history.removeSubrange(start...)
                note("The AI declined this request" + (reader.stopCategory.map { " (\($0))" } ?? "") + ".", after: reader)
                return
            case "tool_use":
                var results: [[String: Any]] = []
                for call in reader.calls {
                    let (answer, isError, picture) = tools.run(call.name, call.input)
                    var result: [String: Any] = ["type": "tool_result", "tool_use_id": call.id, "content": answer]
                    if let picture {
                        result["content"] = [
                            ["type": "text", "text": answer],
                            ["type": "image", "source": ["type": "base64", "media_type": "image/png", "data": picture.base64EncodedString()]],
                        ] as [[String: Any]]
                    }
                    if isError { result["is_error"] = true }
                    results.append(result)
                    if let picture, let pictures {
                        try? FileManager.default.createDirectory(at: pictures, withIntermediateDirectories: true)
                        try? picture.write(to: AnthropicAPI.picture(callID: call.id, in: pictures))
                    }
                    report(.toolFinished(id: call.id, result: answer, failed: isError))
                }
                history.append(["role": "user", "content": results])
                // Choices that read are shown under the reply and the turn ends there: no further request is made,
                // so the model writes nothing after them.
                var proposed = false
                for call in reader.calls where call.name == Proposal.tool {
                    guard let proposal = Proposal.read(tool: call.input ?? [:], files: context.imported) else { continue }
                    report(.toolAsked(id: call.id, proposal.ask))
                    proposed = true
                }
                if proposed { return }
            case "max_tokens":
                // A turn cut off may end in a call it never finished; it is answered, not carried out, so the
                // conversation stays one the API takes on the document's next prompt.
                answerUncarried(reader, report: report)
                note("The AI's answer ran past its length and was cut off; the movie holds its last change that read.", after: reader)
                return
            default:
                answerUncarried(reader, report: report)
                return
            }
        }
        note("Stopped after \(AnthropicAPI.rounds) rounds of changes; the movie holds the last change that read.", after: nil)
    }

    /// Answers each call of a turn the loop ends on without carrying it out, since every call in the conversation
    /// must be answered in the turn after it.
    private mutating func answerUncarried(_ reader: MessageReader, report: (TurnEvent) -> Void) {
        let calls = reader.calls
        guard !calls.isEmpty else { return }
        let answer = "Not carried out: the turn ended before this call ran; nothing was changed."
        history.append(["role": "user", "content": calls.map { call -> [String: Any] in
            ["type": "tool_result", "tool_use_id": call.id, "content": answer, "is_error": true]
        }])
        for call in calls { report(.toolFinished(id: call.id, result: answer, failed: true)) }
    }
}

// MARK: - The connection

/// `URLSession` as the stream: one POST per body, its lines as they arrive; an error status throws the API's message.
public struct URLSessionStream: MessageStream {
    let key: String
    let session: URLSession

    public init(key: String, session: URLSession = .shared) {
        self.key = key
        self.session = session
    }

    public func lines(_ body: [String: Any]) async throws -> AsyncThrowingStream<String, Error> {
        var request = URLRequest(url: AnthropicAPI.endpoint)
        request.httpMethod = "POST"
        for (field, value) in AnthropicAPI.headers(key: key, model: body["model"] as? String, compaction: AnthropicAPI.carriesCompaction(body)) { request.setValue(value, forHTTPHeaderField: field) }
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (bytes, response): (URLSession.AsyncBytes, URLResponse)
        do { (bytes, response) = try await session.bytes(for: request) } catch {
            if Task.isCancelled { throw CancellationError() }
            throw ConnectionFailure("The API could not be reached: \(error.localizedDescription)")
        }
        if let status = (response as? HTTPURLResponse)?.statusCode, status != 200 {
            var data = Data()
            for try await byte in bytes { data.append(byte) }
            throw ConnectionFailure(Self.failure(status: status, data))
        }
        return AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    for try await line in bytes.lines { continuation.yield(line) }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: Task.isCancelled ? CancellationError() : error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    static func failure(status: Int, _ data: Data) -> String {
        let message = AnthropicAPI.errorMessage(data) ?? HTTPURLResponse.localizedString(forStatusCode: status)
        switch status {
        case 401: return "The API key was refused: \(message)"
        case 429: return "The API is limiting requests from this key: \(message)"
        default: return "The API answered \(status): \(message)"
        }
    }
}

/// The API as a connection. A document keeps one, and with it the conversation, so its prompts follow on.
@MainActor
public final class AnthropicAPIConnection: Connection {
    public let kind = AIConnectionKind.anthropicAPI
    /// The connection's own id, which names its pictures folder.
    public let session = UUID()
    private let settings: Settings
    private let reference: URL?
    /// The conversation so far, as the API is sent it; kept with the transcript, so it goes on after the app quits.
    public var history: [[String: Any]] = []
    /// What the conversation's last request took, which says whether the next prompt compacts it first.
    public var lastUsage: Usage?
    /// The scene's own model and effort, kept with its transcript; nil follows the defaults in Settings ▸ AI.
    public var scene: AISettings?

    public init(settings: Settings = Settings(), reference: URL? = Carried.reference()) {
        self.settings = settings
        self.reference = reference
    }

    deinit {
        try? FileManager.default.removeItem(at: ClaudeCode.pictures(session: session))
    }

    public var picturesFolder: URL { ClaudeCode.pictures(session: session) }

    /// Removes the frames it drew; the document calls it when it closes.
    public func discardPictures() {
        try? FileManager.default.removeItem(at: picturesFolder)
    }

    static let noKey = ConnectionFailure("No Anthropic API key is set. Add one in Settings ▸ AI.")

    public func send(_ request: PromptRequest, report: @escaping @Sendable (TurnEvent) -> Void) async throws {
        guard let key = AnthropicKey.read() else { throw Self.noKey }
        let file: SceneFile
        do { file = try SceneFile(contentsOf: request.scene) } catch { throw ConnectionFailure("The \(request.castMember ? "cast member" : "movie") does not read, so the AI cannot change it: \(error)") }
        var tools = SceneTools(file: file, options: settings.options(for: request.scene), library: settings.library, castMember: request.castMember)
        if request.auditioning { tools.roster = request.roster }
        let text = reference.flatMap { try? String(contentsOf: $0, encoding: .utf8) }
        // The manner the scene's style draws in, or for a cast member the manner of the scene it was opened from: its own
        // or the fallback's, read this turn, with the looks a member is drawn on alone.
        let resolved = Manner.resolve(scene: request.castMember ? request.setting : request.scene, styles: settings.stylesFolder)
        if let manner = resolved?.manner { (tools.day, tools.night, tools.twoGrounds) = (manner.day, manner.night, manner.twoGrounds) }
        let ai = scene ?? settings.apiDefaults
        let system = request.castMember
            ? AnthropicAPI.castMemberSystem(reference: text, manner: resolved?.manner, withheld: settings.offering().withheld)
            : request.auditioning ? AnthropicAPI.auditionSystem(reference: text, roster: request.roster, manner: resolved?.manner, withheld: settings.offering().withheld)
            : AnthropicAPI.system(reference: text, manner: resolved?.manner, own: resolved?.own ?? false, catalog: MotionCatalog(folders: [Library.movesFolder(of: request.scene)] + (settings.library.map { [$0.folder(.moves)] } ?? [])),
                                  behaviors: BehaviorCatalog(folders: [Library.behaviorsFolder(of: request.scene)] + (settings.library.map { [$0.folder(.behaviors)] } ?? [])),
                                  withheld: settings.offering().withheld, choreographies: settings.offering().withheldChoreographies)
        var loop = ToolLoop(history: history, model: ai.model, effort: ai.requestEffort(in: settings.apiModels)?.rawValue, system: system, lastUsage: lastUsage)
        // Compact Conversation: the summary asked for now, with the same system and tools, and nothing else sent.
        if let focus = request.compaction {
            let outcome = try await loop.compact(focus: focus, tools: tools.offered, over: URLSessionStream(key: key))
            for event in outcome.events { report(event) }
            history = loop.history
            lastUsage = loop.lastUsage
            return
        }
        try await loop.run(request.prompt, scene: request.scene, context: request.context, tools: &tools, over: URLSessionStream(key: key), pictures: picturesFolder, report: report)
        history = loop.history
        lastUsage = loop.lastUsage
    }

    /// The Test button: one small request with no tools, answered with what came back.
    public static func test(_ settings: Settings = Settings()) async throws -> String {
        guard let key = AnthropicKey.read() else { throw noKey }
        let ai = settings.apiDefaults, model = ai.model
        let body = AnthropicAPI.body(model: model, system: [["type": "text", "text": "Answer in one word."]], messages: [["role": "user", "content": "Reply with the single word: ready"]], tools: nil, maxTokens: 2000,
                                     effort: ai.requestEffort(in: settings.apiModels)?.rawValue)
        var reader = MessageReader()
        for try await line in try await URLSessionStream(key: key).lines(body) { _ = reader.read(line) }
        if let error = reader.error { throw ConnectionFailure(error) }
        if reader.stopReason == "refusal" { return "\(model) declined the test request." }
        return "\(model) answered “\(reader.text.trimmingCharacters(in: .whitespacesAndNewlines))”"
    }

    /// The models the kept key may use, for the pane's list, kept in the defaults for the next.
    public static func models(_ settings: Settings = Settings()) async throws -> [ModelChoice] {
        guard let key = AnthropicKey.read() else { throw noKey }
        var request = URLRequest(url: AnthropicAPI.modelsEndpoint)
        for (field, value) in AnthropicAPI.headers(key: key, model: nil) where field != "content-type" { request.setValue(value, forHTTPHeaderField: field) }
        let (data, response) = try await URLSession.shared.data(for: request)
        if let status = (response as? HTTPURLResponse)?.statusCode, status != 200 { throw ConnectionFailure(URLSessionStream.failure(status: status, data)) }
        let models = AnthropicAPI.models(data)
        if !models.isEmpty { settings.apiModels = models }
        return models
    }
}

extension Settings {
    static let apiModelKey = "AnthropicModel"

    /// The model the API connection asks for; Claude Opus 5.5 unless another is chosen.
    public var apiModel: String {
        get { defaults.string(forKey: Self.apiModelKey).flatMap { $0.isEmpty ? nil : $0 } ?? AnthropicAPI.defaultModel }
        nonmutating set { defaults.set(newValue == AnthropicAPI.defaultModel ? nil : newValue, forKey: Self.apiModelKey) }
    }
}
