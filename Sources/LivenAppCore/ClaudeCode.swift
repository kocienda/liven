// The Claude Code connection: the `claude` command on this machine, signed in as the user, run once per prompt in
// Liven's own working folder with the scene's folder added, and with none of the user's or a project's settings,
// CLAUDE.md, hooks or memory, so a scene's assistant starts blank wherever the scene is. It edits the scene file
// itself and the app's watcher redraws each change as it lands; what it says
// as it goes arrives as stream-json lines, read here into progress, a closing message or a failure. Liven speaks to it
// over Claude Code's control channel, as Tug does: standard input carries framed messages, the `initialize` request,
// then the prompt as a user message, then Liven's answer to each `can_use_tool` request, and closes once the result
// has come, which ends the run. Finding `claude`, the environment it runs in, its arguments, its login state, its
// stream and the control channel's frames are plain logic, tested over recorded output; running it is a `Process`.

import Underling
import LivenKit
import Foundation

public enum ClaudeCode {
    /// The Anthropic auth variables taken out of `claude`'s environment, so it uses the user's own login rather than a
    /// key some other tool left in the app's environment.
    public static let authVariables = ["ANTHROPIC_API_KEY", "ANTHROPIC_AUTH_TOKEN", "CLAUDE_CODE_OAUTH_TOKEN"]

    /// Where to get Claude Code, for the pane's "Not installed".
    public static let homepage = URL(string: "https://claude.com/claude-code")!

    /// The `claude` to run: the one the AI pane names, when it names one that runs; else the first on the `PATH`;
    /// else `~/.local/bin/claude`, where its installer puts it, since an app opened from the Finder may not have the
    /// user's shell `PATH`. None when there is no `claude` at any of them.
    public static func find(named: String?, path: String?, home: URL, isExecutable: (String) -> Bool = { FileManager.default.isExecutableFile(atPath: $0) }) -> URL? {
        var candidates: [String] = []
        if let named { candidates.append((named as NSString).expandingTildeInPath) }
        for directory in (path ?? "").split(separator: ":") where !directory.isEmpty {
            candidates.append(String(directory) + "/claude")
        }
        candidates.append(home.appendingPathComponent(".local/bin/claude").path)
        return candidates.first(where: isExecutable).map { URL(fileURLWithPath: $0) }
    }

    /// The `claude` this app would run now, with its settings and this process's environment.
    public static func find(_ settings: Settings) -> URL? {
        find(named: settings.claudePath, path: ProcessInfo.processInfo.environment["PATH"], home: FileManager.default.homeDirectoryForCurrentUser)
    }

    /// `environment` without the Anthropic auth variables.
    public static func environment(_ environment: [String: String]) -> [String: String] {
        environment.filter { !authVariables.contains($0.key) }
    }

    /// What keeps a run blank: no settings files loaded, the user's, a project's or a local one, so none of their
    /// hooks, plugins' hooks or rules run; and no auto-memory. With the working folder Liven's own, no CLAUDE.md or
    /// git status is read either. The login is not a setting, so it still holds.
    public static let isolation = ["--setting-sources", "", "--settings", "{\"autoMemoryEnabled\":false}"]

    /// The folder every run works in: the running app's own, under its Application Support folder (`Product`),
    /// holding nothing, so nothing is discovered from it; the scene's folder is added beside it with `--add-dir`.
    /// Its sessions are kept by Claude Code under this folder, apart from the user's own projects.
    public static var workFolder: URL {
        let folder = workFolder()
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    /// Where the app named `product` has its runs work, whether or not the folder is there yet.
    public static func workFolder(product: String = Product.name) -> URL {
        Product.support(product: product).appendingPathComponent("Claude", isDirectory: true)
    }

    /// The arguments of one prompt: print mode with stream-json progress in and out, the model, effort and permission
    /// mode `ai` chooses (`AISettings.arguments`, effort only where `catalog` says the model takes it), anything that
    /// would ask put to Liven as a `can_use_tool` request on the control channel, never denied unasked, and the tools
    /// limited to reading and editing files and, when the checker is given,
    /// running its read-only verbs: `check`, `still` and `sheet` with any arguments, `shapes`, `bingo` with or without arguments,
    /// `trace` with any, `moves` and `behaviors` with or without arguments,
    /// `curves`, `style` with or without one, and `words` with any arguments, which reads the scene's narration and
    /// never `transcribe`, which makes it. Each rule matches a command run alone, which is why the instructions say
    /// to run `liven` that way. The first prompt of a document starts its session; every later one resumes it, so a
    /// document is one conversation.
    /// The prompt itself goes on standard input, framed (`message`).
    /// `pictures` is the session's folder for frames, the ones sent with its prompts and the stills it draws, outside
    /// the scene's folder; reading in it is allowed by name. `still` and `sheet` are allowed with any arguments, as `check` is:
    /// an allow rule cannot hold `--out` to a folder, each writes only a PNG, and the instructions name where.
    /// `forking` names a session kept for another scene: the run begins `session` as a fork of it, so the two scenes'
    /// conversations share what came before and nothing after.
    /// `allowed` is the scene's own rules, which Always Allow for This Scene has added, passed after Liven's.
    /// `room` is the scene's folder, added as a working folder, since the run itself works in `workFolder`.
    /// `take` is the library folder, where one is chosen, and the scene: `take` is allowed with both filled in, so the
    /// run can copy a member of Shared beside this scene and can reach the library no other way.
    /// `editable` is the members on audition: each one's file is allowed for the turn's edits by its path, wherever it
    /// is, the library's among them, while the rest of the library is not; and the scene, `room`'s movie, is refused
    /// for the turn as a left or a referred file is, given in `former` or `referred` by the caller.
    public static func arguments(session: UUID, resuming: Bool, forking: UUID? = nil, systemPrompt: String,
                                 ai: AISettings = .standard, catalog: [ModelChoice] = [], allowed scene: [String] = [],
                                 checker: URL?, pictures: URL? = nil, room: URL? = nil, former: [URL] = [], referred: [URL] = [],
                                 take: (library: URL, scene: URL)? = nil, questions: Bool = false, editable: [URL] = []) -> [String] {
        var tools = ["Read", "Edit", "Write"]
        var allowed = tools
        for file in editable {
            for path in [file.standardizedFileURL.path, file.resolvingSymlinksInPath().path] where !allowed.contains("Edit(/\(path))") {
                allowed.append("Edit(/\(path))")
            }
        }
        // The question tool is offered and never allowed outright, so each use of it asks over the control channel,
        // where its choices are read.
        if questions { tools.append(Proposal.questionTool) }
        if let pictures { allowed.append("Read(/\(pictures.path)/**)") }
        if let checker {
            tools.append("Bash")
            allowed.append("Bash(\(checker.path) check *)")
            allowed.append("Bash(\(checker.path) still *)")
            allowed.append("Bash(\(checker.path) sheet *)")
            allowed.append("Bash(\(checker.path) shapes)")
            allowed.append("Bash(\(checker.path) bingo)")
            allowed.append("Bash(\(checker.path) bingo *)")
            allowed.append("Bash(\(checker.path) trace *)")
            allowed.append("Bash(\(checker.path) moves)")
            allowed.append("Bash(\(checker.path) moves *)")
            allowed.append("Bash(\(checker.path) behaviors)")
            allowed.append("Bash(\(checker.path) behaviors *)")
            allowed.append("Bash(\(checker.path) curves)")
            allowed.append("Bash(\(checker.path) materials)")
            allowed.append("Bash(\(checker.path) materials *)")
            allowed.append("Bash(\(checker.path) fonts)")
            allowed.append("Bash(\(checker.path) fonts *)")
            allowed.append("Bash(\(checker.path) style)")
            allowed.append("Bash(\(checker.path) style *)")
            allowed.append("Bash(\(checker.path) words *)")
            allowed.append("Bash(\(checker.path) shots *)")
            if let take { allowed.append(takeRule(checker: checker, library: take.library, scene: take.scene)) }
        }
        for rule in scene where !allowed.contains(rule) { allowed.append(rule) }
        var arguments = [
            "-p",
            "--input-format", "stream-json", "--output-format", "stream-json", "--verbose", "--include-partial-messages",
            "--permission-prompt-tool", "stdio",
            "--strict-mcp-config",
            // The model's thinking streamed as short prose summaries while it thinks; without this a print-mode run
            // streams none, and a long think shows nothing.
            "--thinking-display", "summarized",
        ] + isolation + (room.map { ["--add-dir", $0.path] } ?? []) + [
            "--tools", tools.joined(separator: ","),
            "--allowedTools", allowed.joined(separator: ","),
        ] + denied(former + referred, shell: checker != nil) + [
            "--append-system-prompt", systemPrompt,
        ]
        if resuming {
            arguments += ["--resume", session.uuidString.lowercased()]
        } else if let forking {
            arguments += ["--resume", forking.uuidString.lowercased(), "--fork-session", "--session-id", session.uuidString.lowercased()]
        } else {
            arguments += ["--session-id", session.uuidString.lowercased()]
        }
        return arguments + ai.arguments(in: catalog)
    }

    /// The commands a run with `Bash` could write a file through without naming it as an edit: the interpreters and
    /// the stream editors. A scene is changed with `Edit` and `Write` alone (`editing`); these are refused outright,
    /// so a permission mode that approves calls by itself (Auto, Bypass) cannot let one through.
    public static let shellEditors = ["python", "python3", "perl", "ruby", "node", "bun", "sed", "awk", "tee"]

    /// The line that heads every prompt of a conversation that has left a scene by Save As…: the file the prompt is
    /// about, and the file it left. The system prompt says the same, but the conversation before the move names the
    /// left file at every turn and the new one never, and a model goes by the conversation: it reaches for the left
    /// file and is refused (`denied`). Said in the prompt itself, the new path is the latest thing the conversation
    /// says. Nil where it has left none.
    public static func moved(to scene: URL, from former: [URL], castMember: Bool = false) -> String? {
        guard !former.isEmpty else { return nil }
        let thing = castMember ? "cast member" : "movie"
        let names = former.map { "`\($0.path)`" }.joined(separator: ", ")
        return "This window's \(thing) is `\(scene.path)`: read, change and check that file. "
            + "\(names) \(former.count == 1 ? "is the file" : "are the files") it was saved from with Save As…; "
            + "every write to \(former.count == 1 ? "it" : "them") is refused, so do any work that names \(former.count == 1 ? "it" : "them") on `\(scene.path)`."
    }

    /// `--disallowedTools` for the scene files a conversation has left (`Conversation.formerScenes`) and those the scene
    /// refers to: every edit of each refused outright (an `Edit` rule covers Write too), by its path as written and as
    /// resolved, since one file
    /// has several paths here (`/u` is a link). A deny rule holds over the allow rules, so a conversation that goes on
    /// after Save As… cannot change the scene it was saved from, however much of what came before names it. The files
    /// the scene refers to (`referred` in `arguments`) are refused the same way, since other scenes read them too.
    /// With `shell`, when the run has `Bash`, each of `shellEditors` is refused too, run bare or with arguments.
    /// Nothing for none.
    static func denied(_ former: [URL], shell: Bool = false) -> [String] {
        var paths: [String] = []
        for url in former {
            for path in [url.standardizedFileURL.path, url.resolvingSymlinksInPath().path] where !paths.contains(path) { paths.append(path) }
        }
        var rules = paths.map { "Edit(/\($0))" }
        if shell { rules += shellEditors.flatMap { ["Bash(\($0))", "Bash(\($0) *)"] } }
        guard !rules.isEmpty else { return [] }
        return ["--disallowedTools", rules.joined(separator: ",")]
    }

    /// The files a request's turn refuses to edit: those the scene refers to, and while the Audition is up the movie
    /// file itself.
    public static func refused(_ request: PromptRequest) -> [URL] {
        (request.context.referred?.files ?? []) + (request.auditioning ? [request.scene] : [])
    }

    /// The files a request's turn may edit wherever they are: the members on audition; none for any other request.
    public static func editable(_ request: PromptRequest) -> [URL] {
        request.auditioning ? request.roster.map(\.file) : []
    }

    /// The allow rule for `take`: the checker's verb with the library folder and the scene filled in, whatever member
    /// follows them. The command refuses a second `--library`, so nothing appended to it reaches another folder.
    public static func takeRule(checker: URL, library: URL, scene: URL) -> String {
        "Bash(\(take(checker: checker, library: library, scene: scene)) *)"
    }

    /// The `take` command for a scene, up to the member's name.
    static func take(checker: URL, library: URL, scene: URL) -> String {
        "\(checker.path) take --library \(library.path) \(scene.path)"
    }

    /// What Claude Code is told beside its own system prompt: what Liven is, which file is the scene, how to name what
    /// it makes, and, once the app carries them, where the reference and the checker are and how to draw a still into
    /// the session's pictures folder and look at it. `styles` is the folder the app looks styles up in, which the
    /// checker's commands are told to name so they find the styles the app does, and `moves` the library's moves
    /// folder, named the same way so they find the moves the app does; `behaviors` and `bingo` are the library's
    /// behaviors and shared programs, named the same way.
    /// `former` is the scene files the conversation was about before Save As… moved it to `scene`, which it is told
    /// it has left.
    /// `withheld` is the kinds of shape the app does not offer (`Offering.withheld`), which it is told not to use, and
    /// `choreographies` the choreographies (`Offering.withheldChoreographies`).
    /// `library` is the library folder, where one is chosen, which the `take` command it is told to run names.
    /// `text` is the reference's text (`Carried.reference`), whose part on writing a scene (`Reference.writing`) is
    /// given whole at the end with the kinds of shape, the curves, `catalog`'s moves and `behaviorCatalog`'s behaviors,
    /// the very text `liven shapes`, `curves`, `moves` and `behaviors` print: the reference is far past what one read of a file holds, so a run told only where
    /// it is spends its first calls finding out what a scene is, and one that holds it writes the scene at once.
    /// `manner` is the scene's manner (`Manner.resolve(scene:styles:)`), its style folder's or the fallback's, whose
    /// text's rules for drawing a thing (`Reference.manner`) follow the reference, so a run draws in the manner without
    /// first reading how; `own` says whether it is the scene's own style's. With none, nothing names a manner.
    public static func systemPrompt(scene: URL, reference: URL?, checker: URL?, pictures: URL? = nil, styles: URL? = nil, moves: URL? = nil,
                                    behaviors: URL? = nil, bingo: URL? = nil,
                                    former: [URL] = [], withheld: [String] = [], choreographies: [String] = [],
                                    library: URL? = nil, text: String? = nil, manner: Manner? = nil, own: Bool = true, catalog: MotionCatalog = MotionCatalog(folders: []),
                                    behaviorCatalog: BehaviorCatalog = BehaviorCatalog(folders: [])) -> String {
        let lookup = (styles.map { " --styles \($0.path)" } ?? "") + (moves.map { " --moves \($0.path)" } ?? "")
            + (behaviors.map { " --behaviors \($0.path)" } ?? "") + (bingo.map { " --bingo \($0.path)" } ?? "")
        // The library's fonts, for the commands that draw the scene or list its fonts: a face of Shared's is found
        // there, and a scene that names one is refused without it.
        let fonts = library.map { " --fonts \($0.appendingPathComponent("fonts").path)" } ?? ""
        var lines = [
            "You are working inside Liven, a macOS app that draws full-frame graphics, moving or still, from a movie file written in TOML.",
            "The user is looking at the movie `\(scene.path)` in the app, which redraws it each time the file changes. Change that file to do what the user asks; it may be empty, and then you write the movie. Keep its comments, keep it a movie the engine reads, and do not edit other files unless the user asks.",
            naming,
        ]
        lines.append(casting(manner))
        lines.append(materials)
        // A member's face is listed by the checker, and drawn in an expression only where a picture can be written.
        let faces = facing(manner, listing: checker.map {
            "`\($0.path) check <member>`, given a member's file or a built-in member's name, lists the face it wears in its `face:` line"
                + (pictures == nil ? "." : ", and `\($0.path) still <member> --expression <name>` draws it in one.")
        })
        if !faces.isEmpty { lines.append(faces) }
        lines.append(referring)
        lines.append(arrangingStates)
        lines.append(lettering)
        lines.append(drawing(manner, own: own))
        lines.append(scripting)
        lines.append(behaving)
        lines.append(treating(treatment: "write that file and nothing else", script: "write the movie's script"))
        lines.append(proposing(tool: Proposal.questionTool))
        lines.append(breakingDown)
        // A still is drawn only where there is a folder to draw it into, so only there is its `--cards` told.
        lines.append(checker.map { shotWorking(listing: "`\($0.path) shots \(scene.path)` prints the shots",
                                               cards: pictures == nil ? nil : "add `--cards` to `\($0.path) still` to draw the camera's cards as the Stage does") }
                     ?? shotWorking(listing: shotsListed, cards: cardsDrawn))
        if checker != nil { lines.append(editing) }
        if let withheld = withholding(withheld, choreographies: choreographies) { lines.append(withheld) }
        if !former.isEmpty {
            let names = former.map { "`\($0.path)`" }.joined(separator: ", ")
            lines.append("The user has saved the movie under a new name since this conversation began. The movie is now `\(scene.path)`, and only that file. \(former.count == 1 ? "The file" : "The files") \(names), which earlier messages and tool calls name, \(former.count == 1 ? "is" : "are") no longer the movie: the app does not show \(former.count == 1 ? "it" : "them"), and you must never read, change, check or draw \(former.count == 1 ? "it" : "them") again. Whenever earlier work names \(former.count == 1 ? "that path" : "those paths"), do that work on `\(scene.path)` instead, and read it first, since it may differ from what you last saw.")
        }
        if text != nil {
            let app = reference.map { " The file `\($0.path)` holds the same reference and goes on to say how the app itself is used, under \"The app\"; read that part, and only that part, when the user asks about the app." } ?? ""
            lines.append("You already hold everything a movie and a style can say: the reference is given whole at the end of these instructions, and after it the kinds of shape, the curves, the named moves and the behaviors. Write and change the movie from them at once. Never read the reference from a file, and never run a command to learn what is given here.\(app)")
        } else if let reference {
            lines.append("The reference for a movie and a style is `\(reference.path)`. Read it before you write or change the movie.")
        }
        if let checker {
            lines.append(commands(checker: checker, scene: scene, lookup: lookup, fonts: fonts))
            lines.append("Before you finish, run `\(checker.path) check \(scene.path)\(lookup)\(fonts)` and fix whatever it reports.")
            if let library {
                lines.append("To take a member of the External Cast, run `\(take(checker: checker, library: library, scene: scene)) <name>`. It copies the member beside the movie with the files it carries, or says the movie already has one of that name, and either way answers with how to use it.")
            }
        }
        if let checker, let pictures {
            lines.append("To see a moment of the movie, draw it with `\(checker.path) still \(scene.path) --at <seconds> --out \(pictures.path)/<name>.png\(lookup)\(fonts)` and read the PNG. Draw stills only into `\(pictures.path)`, never beside the movie. Whenever your change is something to be seen, such as a pose, a direction or a color, draw a still of it and read it before you finish. To see motion, `\(checker.path) still \(scene.path) --strip <from>,<to>,8 --out \(pictures.path)/<name>.png\(lookup)\(fonts)` draws eight moments of a stretch of time in one picture, each over its time; whenever your change is motion, draw a strip of it and read it before you finish. To see one of the movie's `[state.*]` pictures, `\(checker.path) still \(scene.path) --out \(pictures.path)/<name>.png --state <name>\(lookup)\(fonts)` draws the movie as it stands in that state, with no timing; draw each state's picture and read it before you look at the motion between them.")
            lines.append(guiding("add `--guides` to the still or the strip"))
            lines.append(sheeting(checker: checker, pictures: pictures, styles: styles.map { " --styles \($0.path)" } ?? ""))
            let props = scene.deletingLastPathComponent().appendingPathComponent("props").path
            let (day, night) = grounds(manner)
            if twoGrounds(manner) {
                lines.append("To draw a member you are making standing alone, run `\(checker.path) still \(props)/<name>.toml --style \(day) --size <px> --out \(pictures.path)/<name>-day.png\(lookup)\(fonts)` for the day ground and the same with `--style \(night)` and `<name>-night.png` for the night, `--size` the cast member's own `height`, and read both PNGs. Check it with `\(checker.path) check \(props)/<name>.toml --style \(day) --size <px>\(lookup)\(fonts)`.")
            } else {
                lines.append("To draw a member you are making standing alone, run `\(checker.path) still \(props)/<name>.toml --style \(day) --size <px> --out \(pictures.path)/<name>.png\(lookup)\(fonts)`, on its manner's one ground, `--size` the cast member's own `height`, and read the PNG. Check it with `\(checker.path) check \(props)/<name>.toml --style \(day) --size <px>\(lookup)\(fonts)`.")
            }
        }
        if let checker {
            lines.append(reading(formula: "`\(checker.path) bingo --eval '<formula>' --scene \(scene.path) --at <seconds> [--thing <name>]\(lookup)\(fonts)`",
                                 trace: "`\(checker.path) trace \(scene.path) <name> [--key <key>] [--every <seconds>]\(lookup)\(fonts)`"))
            lines.append(moving)
            lines.append(pacing(words: "run `\(checker.path) words \(scene.path)`", find: "run `\(checker.path) words \(scene.path) --find \"<phrase>\"`",
                                check: "run `\(checker.path) check \(scene.path)\(lookup)\(fonts)`",
                                trace: "run `\(checker.path) trace \(scene.path) <name>\(lookup)\(fonts)`"))
        }
        lines.append("Finish with one or two sentences saying what you changed.")
        if let text {
            lines.append("# The reference for a movie and a style\n\n" + Reference.writing(text))
            if let manner { lines.append("# \(manner.name), the drawing manner\n\n" + Reference.manner(manner.text)) }
            lines.append("# The kinds of shape\n\nWhat `liven shapes` prints:\n\n" + ShapeKinds.listing)
            lines.append(ClaudeCode.bingo)
            lines.append("# The curves\n\nThe curves an act's `ease` can name, as `liven curves` prints them:\n\n" + MotionCatalog.text().joined(separator: "\n"))
            lines.append("# The named moves\n\nThe moves a shape or group can `enter`, `leave` or `accent` with, as `liven moves` prints them for this movie as this turn began; run it again only after a move file changes:\n\n" + MotionCatalog.text(moves: catalog.moves).joined(separator: "\n"))
            lines.append("# The behaviors\n\nThe behaviors a shape, sprite or group can `behave` by, as `liven behaviors` prints them for this movie as this turn began; run it again only after a behavior file changes:\n\n" + BehaviorCatalog.text(behaviors: behaviorCatalog.entries).joined(separator: "\n"))
        }
        return lines.joined(separator: "\n\n")
    }

    /// What Claude Code is told when the document is a cast member, a member of the cast drawn standing alone: that the job
    /// is to draw it and nothing else, by the loop of write, draw alone on its manner's grounds, look and fix. It carries the
    /// naming, drawing, lettering and scripting a cast member needs and nothing of motion: no acts, beats, narration, moves,
    /// behaviors, curves or pacing, no cast to use and no `take`. `cast-member` is the cast member file; `styles` and `library` are
    /// named in the commands as `systemPrompt` names them, so a command finds the styles and fonts the app does.
    /// `text` is the reference's text, whose part a cast member is drawn from (`Reference.castMember`) is given whole at the end,
    /// with the manner's rules (`manner`, the manner of the scene the cast member was opened from, else the fallback's), the
    /// kinds of shape and three of the manner's members as examples (`members`).
    public static func castMemberPrompt(castMember: URL, reference: URL?, checker: URL?, pictures: URL? = nil, styles: URL? = nil,
                                  former: [URL] = [], withheld: [String] = [], library: URL? = nil,
                                  text: String? = nil, manner: Manner? = nil) -> String {
        let lookup = styles.map { " --styles \($0.path)" } ?? ""
        let fonts = library.map { " --fonts \($0.appendingPathComponent("fonts").path)" } ?? ""
        let (day, night) = grounds(manner)
        var lines = [
            "You are working inside Liven, a macOS app that draws full-frame graphics from files written in TOML.",
            "The user is looking at the cast member `\(castMember.path)` in the app: a member of the cast, drawn standing alone, which the app redraws each time the file changes. Your job is to draw this member and nothing else. Change that file to do what the user asks. \(overStarter), keep it a cast member the engine reads, and do not edit other files unless the user asks.",
            stillness,
            olderMemberWords,
            castMemberNaming,
            castMemberDrawing(manner),
            memberFaces(check: stillFaced(checker: checker, member: castMember.path)),
            stillLettering,
            stillScripting,
        ]
        if checker != nil { lines.append(editing("the cast member")) }
        if let withheld = withholding(withheld) { lines.append(withheld) }
        if !former.isEmpty {
            let names = former.map { "`\($0.path)`" }.joined(separator: ", ")
            lines.append("The user has saved the cast member under a new name since this conversation began. The cast member is now `\(castMember.path)`, and only that file. \(former.count == 1 ? "The file" : "The files") \(names), which earlier messages and tool calls name, \(former.count == 1 ? "is" : "are") no longer the cast member: never read, change, check or draw \(former.count == 1 ? "it" : "them") again, and do earlier work that names \(former.count == 1 ? "that path" : "those paths") on `\(castMember.path)` instead, reading it first.")
        }
        if text != nil {
            let app = reference.map { " The file `\($0.path)` holds the whole reference and goes on to say how the app itself is used, under \"The app\"; read that part, and only that part, when the user asks about the app." } ?? ""
            lines.append("You already hold everything a cast member can say: the part of the reference a cast member is drawn from is given at the end of these instructions, and after it \(manner.map { "\($0.name)'s rules, " } ?? "")the kinds of shape and three of the built-in members whole. Draw from them at once. Never read the reference from a file, and never run a command to learn what is given here.\(app)")
        } else if let reference {
            lines.append("The reference for Liven's files is `\(reference.path)`. Read its parts on cast members and on the shapes before you change the cast member.")
        }
        if let checker {
            let looks = twoGrounds(manner)
                ? "`\(checker.path) style \(day)\(lookup)` prints \(manner.map { "\($0.name)'s" } ?? "the") day look, its palette's colors among them, and `\(checker.path) style \(night)\(lookup)` its night look."
                : "`\(checker.path) style \(day)\(lookup)` prints \(manner.map { "\($0.name)'s" } ?? "the") look, its palette's colors among them."
            lines.append("Run `\(checker.path)` by its full path, one command per call: never after `cd`, never piped into another command and never chained with `;`, `&&` or `|`, because a chained command is refused even when each part of it is allowed. `\(checker.path) shapes` lists the kinds of shape and the keys each takes. \(looks) `\(checker.path) fonts \(castMember.path)\(fonts)` lists the fonts a `text` shape's `font` can name; it is long, so run it only when you need a face the user has not named. Read the reference and these commands' output for what a cast member can say, never the engine's source.")
            lines.append("Before you finish, run `\(checker.path) check \(castMember.path) --style \(day) --size <px>\(lookup)\(fonts)`, `--size` the cast member's own `height`, and fix whatever it reports.")
        }
        if let checker, let pictures {
            let still = "\(checker.path) still \(castMember.path)"
            let two = twoGrounds(manner)
            lines.append(drawingLoop(day: "`\(still) --style \(day) --size <px> --out \(pictures.path)/<name>\(two ? "-day" : "").png\(lookup)\(fonts)`",
                                     night: two ? "`\(still) --style \(night) --size <px> --out \(pictures.path)/<name>-night.png\(lookup)\(fonts)`" : nil,
                                     form: "with `--size` that form's own `height`, which is under the height its `under` names, so the use takes that form",
                                     manner: manner))
            lines.append("`--size` is the height in pixels the cast member is drawn at: its own `height` for the full form. Read each PNG you draw. Draw stills only into `\(pictures.path)`, never beside the cast member.")
            lines.append(castMemberGuiding("add `--guides` to the still"))
            lines.append(sheeting(checker: checker, pictures: pictures, styles: lookup))
        }
        lines.append("Finish with one or two sentences saying what you drew or changed.")
        if let text {
            lines.append("# The reference for a cast member\n\n" + Reference.castMember(text))
            if let manner { lines.append("# \(manner.name), the drawing manner\n\n" + Reference.manner(manner.text)) }
            lines.append("# The kinds of shape\n\nWhat `liven shapes` prints:\n\n" + ShapeKinds.listing)
            lines.append(members(manner))
        }
        return lines.joined(separator: "\n\n")
    }

    /// What Claude Code is told while the Audition is up: the movie's conversation, working on the members on audition
    /// under the cast member branch's own words widened to these members. Each member is named with its file and the
    /// part of the cast it is in; the movie file `scene` is left alone and refused for the turn (`arguments`' `editable`).
    /// The rest is the cast member branch's: naming, drawing in the manner, lettering, the loop of write, draw alone,
    /// look and fix for each member changed, and the reference a cast member is drawn from at the end.
    public static func auditionPrompt(scene: URL, roster: [Auditioned], reference: URL?, checker: URL?, pictures: URL? = nil, styles: URL? = nil,
                                      withheld: [String] = [], library: URL? = nil, text: String? = nil, manner: Manner? = nil) -> String {
        let lookup = styles.map { " --styles \($0.path)" } ?? ""
        let fonts = library.map { " --fonts \($0.appendingPathComponent("fonts").path)" } ?? ""
        let (day, night) = grounds(manner)
        let members = roster.map { "- \($0.line)" }.joined(separator: "\n")
        var lines = [
            "You are working inside Liven, a macOS app that draws full-frame graphics from files written in TOML.",
            "The user has the Audition up for the movie `\(scene.path)`: members of its cast on audition, each drawn standing alone as it was when it came on beside how it is now, which the app redraws each time a member's file changes. Your job is to refine these members and nothing else. Change their files to do what the user asks, each kept a cast member the engine reads, and change no other file. The members on audition:\n\n\(members)",
            auditionStillness,
            olderMemberWords,
            castMemberNaming,
            castMemberDrawing(manner, members: true),
            memberFaces(check: stillFaced(checker: checker, member: "<the member's file>")),
            stillLettering,
            stillScripting,
        ]
        if checker != nil { lines.append(editing("these members")) }
        if let withheld = withholding(withheld) { lines.append(withheld) }
        if text != nil {
            lines.append("You already hold everything a cast member can say: the part of the reference a cast member is drawn from is given at the end of these instructions, and after it \(manner.map { "\($0.name)'s rules, " } ?? "")the kinds of shape and three of the built-in members whole. Draw from them at once. Never read the reference from a file, and never run a command to learn what is given here.")
        } else if let reference {
            lines.append("The reference for Liven's files is `\(reference.path)`. Read its parts on cast members and on the shapes before you change a member.")
        }
        if let checker {
            lines.append("Run `\(checker.path)` by its full path, one command per call: never after `cd`, never piped into another command and never chained with `;`, `&&` or `|`, because a chained command is refused even when each part of it is allowed. `\(checker.path) shapes` lists the kinds of shape and the keys each takes.")
            lines.append("Before you finish, run `\(checker.path) check <member's file> --style \(day) --size <px>\(lookup)\(fonts)` for each member you changed, `--size` its own `height`, and fix whatever it reports.")
        }
        if let checker, let pictures {
            let still = "\(checker.path) still <member's file>"
            let two = twoGrounds(manner)
            lines.append(drawingLoop(day: "`\(still) --style \(day) --size <px> --out \(pictures.path)/<name>\(two ? "-day" : "").png\(lookup)\(fonts)`",
                                     night: two ? "`\(still) --style \(night) --size <px> --out \(pictures.path)/<name>-night.png\(lookup)\(fonts)`" : nil,
                                     form: "with `--size` that form's own `height`, which is under the height its `under` names, so the use takes that form",
                                     manner: manner, members: true))
            lines.append("Read each PNG you draw. Draw stills only into `\(pictures.path)`, never beside a member or the movie.")
            lines.append(castMemberGuiding("add `--guides` to the still"))
        }
        lines.append("Finish with one or two sentences saying what you drew or changed, member by member.")
        if let text {
            lines.append("# The reference for a cast member\n\n" + Reference.castMember(text))
            if let manner { lines.append("# \(manner.name), the drawing manner\n\n" + Reference.manner(manner.text)) }
            lines.append("# The kinds of shape\n\nWhat `liven shapes` prints:\n\n" + ShapeKinds.listing)
            lines.append(ClaudeCode.members(manner))
        }
        return lines.joined(separator: "\n\n")
    }

    /// What a cast member's assistant does with a starter New Cast Member… wrote: draws over it, and says in the comments that
    /// described the starter what the member is, so no member is left calling itself a tag on a cord.
    public static let overStarter = "The cast member may be a starter, a tag on a cord written to be drawn over, and then you draw the member over it and rewrite the comments that describe the starter, the opening one and those beside its shapes, to say what the member is. Keep every other comment"

    /// That a cast member's assistant draws and never animates, and how it answers a request to.
    public static let stillness = "Draw the member and nothing else. A cast member is drawn at rest; it is given motion only in a movie that uses it. Write nothing in the cast member that moves it: no act, no `frame` formula, no `physics` and no `clock`. When the user asks for the member to move, say that a movie is where a member moves, and draw it as it stands at rest."

    /// `stillness` widened to the members on audition, with the movie file left alone.
    public static let auditionStillness = "Draw these members and nothing else, and leave the movie file alone: an audition changes the members' files and never the movie. A cast member is drawn at rest; it is given motion only in a movie that uses it. Write nothing in these members that moves them: no act, no `frame` formula, no `physics` and no `clock`. When the user asks for a member to move, say that a movie is where a member moves, and draw it as it stands at rest."

    /// How a cast member's assistant is told to name the cast member's parts, which a scene reaches by them.
    public static let castMemberNaming = "Give every shape you make in the cast member an `id` that says what the part is, such as `beak`, `left-wing` or `tail-feathers`: lowercase words joined by hyphens, never a letter or a number alone. A movie that uses the cast member knows each part as `<use>/<id>`, so a part's name is how a movie reaches it. A part you find unnamed or badly named may be left as it is unless the user asks."

    /// How a cast member's assistant is told to draw: in the manner, from a member near it, in the members' shape, the full
    /// form first and the small forms only when they are wanted. With no manner, in the scene's manner, unnamed.
    /// `members` widens it to the members on audition.
    public static func castMemberDrawing(_ manner: Manner?, members: Bool = false) -> String {
        let thing = members ? "each member" : "the cast member"
        let start = "Where a built-in or cast member is the thing or near it, start from its shape rather than anew. Write \(thing) as the built-in members are, three of which are given whole at the end of these instructions"
        let settle = members
            ? "Draw and settle each full form first, at its own `height`; draw a `[form.small]` or a `[form.mark]` only when the user asks for one or says a member is meant to be used small."
            : "Draw and settle the full form first, at its own `height`; draw a `[form.small]` or a `[form.mark]` only when the user asks for one or says the member is meant to be used small."
        let opening = members ? "Draw these members" : "Draw the cast member"
        guard let manner else { return "\(opening) in the movie's manner. " + start + ". " + settle + " " + holding }
        return "\(opening) in \(manner.name), Liven's drawing manner, whose rules are given after the reference: follow them, " + manner.rules + ". " + start + ": " + manner.shape + ". " + settle + " " + holding
    }

    /// The sentence that tells a member's assistant to hold a member the cast has rather than draw it again.
    public static let holding = "Where a member is built from another the cast has, such as a hand or a head, hold it with a `[[shape]]` that names it rather than drawing it again."

    /// The day and night looks a member is drawn on alone: the manner's, or `tug` for both with none.
    static func grounds(_ manner: Manner?) -> (day: String, night: String) { (manner?.day ?? "tug", manner?.night ?? "tug") }

    /// Whether a member is drawn alone on two grounds, a day and a night: where the manner's style folder has two
    /// looks. Neomod has one, and with no manner there is `tug` alone.
    static func twoGrounds(_ manner: Manner?) -> Bool { manner?.twoGrounds ?? false }

    /// The loop a cast member's assistant works by, the same through either connection but for how it draws: `day` and
    /// `night` draw the cast member alone on each ground, or `day` alone on the manner's one ground where `night` is nil,
    /// and `form` says how a small form is drawn at its own size. Each drawing is checked against `manner`'s rules.
    /// `members` widens it to the members on audition, each drawn alone.
    public static func drawingLoop(day: String, night: String?, form: String, manner: Manner?, members: Bool = false) -> String {
        let thing = members ? "each member you changed" : "the cast member"
        let against = manner.map { "Check each drawing against \($0.name)'s rules and its list of what \($0.name) does not do, and check every face" } ?? "Check every face"
        let drawing = night.map { "draw \(thing) standing alone on the day ground, \(day), and on the night ground, \($0), and look at both before you report; fix what fails, and draw both again." }
            ?? "draw \(thing) standing alone on its ground, \(day), and look at it before you report; fix what fails, and draw it again."
        return "Work by a loop of write, draw alone, look and fix. After every change, \(drawing) \(against) by eye at the size it is used. Where \(members ? "a member" : "the cast member") has a small or a mark form, draw each form at its own size as well, \(form), and look at it as you look at the full form. Report only when every drawing passes."
    }

    /// How a cast member's assistant is told to look at a path it wrote: `guiding` without what moves.
    public static func castMemberGuiding(_ how: String) -> String {
        "Whenever you write or change a `path`'s `d`, draw it with its guides and look before you finish: \(how), and each anchor is drawn as a dot, each control point as a smaller dot on a hairline to its anchor. Beziers written without looking are usually wrong; the handles show what the numbers did."
    }

    /// The members a cast member is written from: three whole, an object, a person and an animal, then the names of the
    /// rest.
    public static let examples = ["folder", "boy", "cat"]

    /// `examples` as a cast member's assistant is given them, each member's text whole, from the cast of `manner`'s folder
    /// (the fallback cast with none), skipping one the cast lacks, then the rest of that cast by name.
    public static func members(_ manner: Manner?) -> String {
        let cast = manner.map { StyleCast(folders: [$0.folder]) } ?? StyleCast.fallback
        let held = examples.filter { cast.file(named: $0) != nil }
        let names = cast.names.filter { !held.contains($0) }
        let rest = names.map { "`\($0)`" }.joined(separator: ", ")
        // A style with a manner of its own may carry no cast yet: then there is no member to write a cast member from.
        guard !cast.names.isEmpty else {
            return "# The built-in members\n\n" + (manner.map { "The \($0.name) style carries no members yet: write a cast member from the reference and \($0.name)'s rules alone." }
                ?? "No built-in members are carried: write a cast member from the reference alone.")
        }
        let lead: String
        if held == examples {
            lead = "Three of the built-in members, whole: an object, `folder`; a person, `boy`; and an animal, `cat`. Write a cast member as they are written." + (names.isEmpty ? "" : " The rest are drawn the same way: \(rest).")
        } else if held.isEmpty {
            lead = "The built-in members, each written as a cast member is written: \(rest)."
        } else {
            lead = "Of the built-in members, whole: " + held.map { "`\($0)`" }.joined(separator: ", ") + ". Write a cast member as they are written." + (names.isEmpty ? "" : " The rest are drawn the same way: \(rest).")
        }
        var text = "# The built-in members\n\n\(lead)"
        for name in held {
            guard let file = cast.file(named: name), let member = try? String(contentsOf: file, encoding: .utf8) else { continue }
            text += "\n\n## `\(name)`\n\n```toml\n\(member.trimmingCharacters(in: .whitespacesAndNewlines))\n```"
        }
        return text
    }

    /// How the AI is told to look at a path it wrote, the same through either connection but for how it asks for the
    /// guides: `how` is that, as a clause.
    public static func guiding(_ how: String) -> String {
        "Whenever you write or change a `path`'s `d`, or a move's `d` or `along`, draw it with its guides and look before you finish: \(how), and each anchor is drawn as a dot, each control point as a smaller dot on a hairline to its anchor, and each move's `along` as a hairline. Beziers written without looking are usually wrong; the handles show what the numbers did. The guides also draw the path a thing a `frame` formula or a simulation moves takes over the whole movie, a hairline with a tick at each frame, so the ticks spread where it is fast and bunch where it is slow."
    }

    /// How the AI is told to read a value as a number rather than judge it from a picture, the same through either
    /// connection but for how it asks: `formula` works one formula out, `trace` prints a thing's values over time.
    public static func reading(formula: String, trace: String) -> String {
        "A value worked out by a formula or a simulation is read as a number, not judged from a picture. To work one formula out, \(formula): it prints the value at that time, with the movie's names and things in scope, and with a thing named, as one of that thing's own formulas with `pose` its acts' value. To see a thing's values over the movie, \(trace): one line a moment, its formulas' keys and a simulated thing's `place`, `velocity` and states, then each thing it hit and when. Whenever a change is about where or when something lands, stops or touches, such as a ball meeting the floor at a marker, check it by reading the number before you finish."
    }

    /// How the AI is told to time a scene to its narration, the same through either connection but for how it asks:
    /// `words` reads the narration whole, `find` where a phrase is spoken, `check` reads the scene as the engine
    /// does, and `trace` a thing's values over time. A landing on a word is a beat that quotes it, never the word's
    /// time typed in; the pacing is the Shorts' and a default the user may overrule; and a request to pace a scene is
    /// one pass, then a check by number, and a reply that says which beat stands on which word.
    public static func pacing(words: String, find: String, check: String, trace: String) -> String {
        """
        A movie with a narration is timed to its words, which each request lists with the time each line starts; to read them again, \(words). A phrase the user quotes means those words of the narration, and words selected in it come with the request as the Stage's selection does. To put something on a word, give the movie a marker in `[beats]` that quotes the narration, such as `picture = { cue = "comes back as a picture", on = "picture" }`, and time the act to that marker by name, with an offset where it should come a little after: `at = "picture"` or `at = "picture+0.2"`. Never write a word's time as digits: a new take moves the words, and a marker that quotes them moves with them, while a typed number is left behind. Where a phrase is spoken more than once, \(find), and say which place you took. A cue the movie refuses is mended by quoting more of its line, or by `nth` where the quote is spoken more than once. The words file is the user's, corrected by them in the app: never write or change it, and never change a cue to match a word you think was misheard; say so instead.

        Unless the user asks otherwise, pace to the voice by these defaults. The first act starts at 0 s, whatever the first word's time. One thing arrives at a time, never several together. A thing lands on its word or just after it, never before. A thing that must be read stays on screen at least as long as its line takes to speak. The movie's `end` is a marker cued to the last word's end, plus 0.5 s: `end = "last+0.5"`, with `last = { cue = "<the last words>", on = "<the last word>", edge = "end" }`.

        Asked to pace a movie to its narration, work in one pass, then check. Read the lines; give each idea a marker cued to its key word; time the things already in the movie to those markers; then \(check), and read each landing back as a number, never by eye: where each marker's word is spoken, \(find), and when each thing arrives, \(trace). Finish by saying which marker stands on which word, such as "`picture` on 'picture', 7.90 s", so the user can answer by selecting either.
        """
    }

    /// How the AI is told to animate, the same words through either connection, given just before the pacing: restraint
    /// first, then the three tests, how a move is chosen, that the material and the dial do the rest, when a behavior
    /// is reached for, the laws that are the author's own, and that `docs/motion.md` is the whole of it.
    public static let moving = """
        How a thing moves. A little goes a long way. Leave the dial where the style sets it: the style's `[motion] jaunt` is chosen for its manner, and most things in a scene move plainly. Give a thing its own `jaunt` only to make the one thing the eye should follow a little livelier, and then by a little. Never raise a movie's `jaunt` to make it feel more alive, and put no behavior on a thing for life's sake alone. Keep `stretch`, `trail` and the life behaviors for a thing whose whole point is that motion. When in doubt, less.

        A thing moves well when it passes three tests. Intent: you can see what the thing is about to do before it does it. Weight: it takes the time and force its size and material ask for. Settle: it comes to rest as what it is made of.

        Choose a move by what the thing is doing, arriving, going somewhere, leaving or calling attention, and by how that kind of thing moves: in place, on a track, under its own power, thrown or dropped, or built or drawn. The listing of moves is grouped the same way. Then name the thing's `material` and stop: the move, the material and the dial give the wind, the arc, the landing and the settle. Never imitate a wind-up, an overshoot, a squash or a settle by hand with extra acts or accents.

        Reach for a behavior only where a move cannot say it: a carriage behavior where a thing moved by hand-written acts should answer its own motion, and a relation or force behavior where a thing's motion follows another thing or a force.

        Two laws are yours, not the engine's. Staging: one thing moves where the eye should be, and the rest hold still. Pose to pose against straight ahead: what must land on a word is written as poses, states and gos, and what follows from it as `physics` or `frame` formulas.

        `docs/motion.md` is the whole of it: the laws, the dial, which move and which behavior serves each law, and which move to choose by what a thing is.
        """

    /// How the AI is told what a treatment is, the same through either connection but for how it writes the two files
    /// beside the scene: `treatment` writes `<scene>.treatment.md`, `script` the scene's script. A treatment is a
    /// reference's story, never its art, written and then stopped on until the user confirms it; a confirmed one's words
    /// become the scene's script, whose words file Liven makes; and the reference's sound never reaches the scene.
    public static func treating(treatment: String, script: String) -> String {
        "A treatment is the story of a reference, an image, a video or a markdown document the user gave, told shot by shot so the movie can tell it in its own style and with its own cast: `<scene>.treatment.md` beside the movie, `<scene>` the movie file's name without its extension. It names roles and what they do, never how anything looks: no color, palette, layout or likeness is taken from the reference, and nothing of its pictures is traced, placed or sampled in the movie. Asked for a treatment, \(treatment) and stop: draw nothing and change nothing else until the user confirms it. Making a movie from a confirmed treatment, \(script), `<scene>.script.md`, from its spoken words, and name it in `[narration]` as `script` with the `rate` the import gave; Liven makes the words file from them, so name the script before any marker quotes it. \(annotatingScript) A document has no shots or spoken words, so its treatment proposes shots that follow its argument, its script is its prose rewritten to be spoken, and each figure its prompt handed over as a `[[diagram]]` table is pasted unchanged into the shot that shows it. The reference's own sound is never copied beside the movie or named as its `audio`."
    }

    /// How a rung of the line ends, through either connection: proposing what comes next with `tool`, the
    /// connection's own tool for choices, and nothing written after it.
    public static func proposing(tool: String) -> String {
        "A movie is made along a line: a reference, a treatment, a script, the shots, the cast, and the movie. When a rung of it is done and stopped on, such as a treatment written, the shots proposed or a cast made, end by proposing what comes next for the movie as it then stands with `\(tool)`: two to four choices, the likely one first, each with a label of a few words and one short sentence, fifteen words at most, saying what choosing it would write, in plain words that name no key or table of the file. Write nothing after it: the user's choice, or what they type instead, is their next message. Propose with `\(tool)` only at a rung's end or when a message asks for choices, never in place of doing what the user asked."
    }

    /// How a script made from a confirmed treatment records its casting, in the same words in the instructions, the
    /// API's `write_script` tool and the treatment's prompt: `cast:` annotations, which Make Cast for Script… reads.
    public static let annotatingScript = "Write the script with the treatment's casting in `cast:` annotations, HTML comments the narration never speaks, each role and member named as a member of the cast is named (lowercase words joined by hyphens, such as `delivery-van`): beside the line that first speaks of each role, `<!-- cast: <role> as <member> -->` for a role cast as a member the cast already has, and `<!-- cast: <member> = <note> -->` for one made for the movie, the note saying what it is in the story and never how the reference drew it; end the script with `<!-- cast only -->` where the casting covers every role."

    /// How the AI is told to make what repeats or is worked out, the same through either connection: in the file, as
    /// Bingo, never by a program that writes the answers.
    public static let scripting = stillScripting + " " + scriptingInTime

    /// The part of `scripting` that holds for a thing at rest, which a cast member's assistant is told: no program, and what
    /// repeats or is worked out written in the file.
    public static let stillScripting = "Never produce a movie or a cast member with a script or a program of any kind. What repeats is written once with `each`, and what is worked out is written as an `=` formula in the file, so the file keeps the rule and not its answer."

    /// The part of `scripting` on what repeats in time and what is drawn from data.
    static let scriptingInTime = "What repeats in time is a group on a `loop` clock, never the same acts written out again. Things that differ only by their data are one thing with `each` over that data, and the numbers are never typed into shapes."

    /// How the AI is told to reach for a named behavior before writing its formulas or its physics out, the same through
    /// either connection.
    public static let behaving = "Where a named behavior does what a thing needs, use it with `behave` before writing a `frame` formula or a `physics` table out. A behavior is a file of formulas and physics put on a thing by name with a few params, such as `behave = { use = \"orbit\", around = \"sun\", radius = 80 }`, and a list of them is applied in order; write a `frame` formula or a `physics` table of the thing's own only for what no behavior does, and it then runs after the behaviors' formulas or over their physics."

    /// How a Claude Code run is told to change a file: with its file tools, never through the shell it has for
    /// `liven`. The API connection has no shell, so this is said only here; `shellEditors` makes it binding.
    public static let editing = editing("the movie")

    /// `editing` for the file a conversation is about, `what` naming it: the scene, or the cast member.
    public static func editing(_ what: String) -> String {
        "Change \(what), and any file the user asks you to change, with the Edit and Write tools alone, never through a shell command: no `sed`, `awk`, `tee`, heredoc or redirect, and no `python`, `perl`, `ruby` or `node`, even for a plain find and replace. The shell is for running `liven` and nothing else."
    }

    /// Bingo as `liven bingo` prints it, given whole beside the kinds of shape, the same through either connection.
    public static var bingo: String { "# Bingo\n\nWhat `liven bingo` prints:\n\n" + Bingo.listing.joined(separator: "\n") }

    /// How the AI is told to name what it makes, the same through either connection.
    public static let naming = "Give every shape and group you make an `id` that says what the thing is in the movie, such as `ivory-die`, `crimson-die` or `total`: lowercase words joined by hyphens, never a letter or a number alone. A thing you find unnamed or badly named in a movie you are editing may be left as it is unless the user asks."

    /// What both connections are told of the States section: the user can choose a state and arrange it on the Stage,
    /// and a prompt sent while one is chosen names it.
    public static let arrangingStates = "The user can choose one of the movie's `[state.*]` states in the Property Inspector's States section and arrange it on the Stage: a move, a resize, a turn, a skew or a paint made there is written into `[state.<name>]`, and Rest is the movie as written. When a message says the Stage shows a state, its image is that state's picture and \"this\" means the things as the state has them; a change the user means for that state goes in its table, and a thing a state names is named by its `id`."

    /// How a script is broken down into shots: what a movie with shots writes and the house rules for choosing each shot's
    /// kind and where it cuts. The format itself is in the reference; this is what to choose.
    public static let breakingDown = "A movie with shots holds a whole video in the movie file: `[shots]` and one `[shot.<name>]` a shot, in the script's order. Each shot has a `kind`, a `note` saying what it shows and, after the first, a `cue` quoting the words it starts on, never a time typed in; a title before the first word or an end card after the last gives a `length` instead. A picture in a pause between two spoken words is a silent shot: a `cue` on the word before the pause (with `on` naming it where the cue quotes several words, since a cue lands on its first), `edge = \"end\"` and a `length` beside them, the least seconds it runs; it covers the pause the take holds and adds only what the pause lacks, and the shot after it is cued on the word after the pause. Never put a plain `length` shot in such a pause, which counts the pause twice. A shot's name is a short lowercase word, or a few joined by hyphens. Where the script has headings, each heading opens a scene: one `[scene.<name>]` a heading, named as a shot is and never a shot's name, with `from`, the name of the first shot under the heading, and a `note`, the heading's words; a scene runs to the shot before the next scene's `from`, and a shot before the first heading is in no scene. A script may ask for a shot in an HTML comment, `<!-- shot <name>: <note> -->` with an optional kind before the name and, for a silent shot, its length after it, as `<!-- shot graphic delphi-card +3s: The oracle at Delphi -->`: one that names a shot the movie has is an ordinary comment, and any other is a shot the user asked for, which the app makes over the paragraph after the comment when the user says so and takes out of the script. Where a message carries the shots' `about`, that is this video's own line, and it comes before the house rules. The house rules for breaking a script down: \(shotRules.joined(separator: " "))"

    /// The house rules of a movie with shots, one sentence each.
    public static let shotRules = [
        "A named thing, number or process gets a `graphic` shot.",
        "Opinion, story and transitions stay on `camera`.",
        "A list or comparison talked through gets a `split`.",
        "A title or a name over the speaker gets an `overlay`.",
        "A drawing the speaker stays beside, still talking it through, gets a `pip`: the drawing on the full frame and the speaker in a window at its `corner`.",
        "B-roll, a screen recording or anything filmed elsewhere gets `footage`, which Liven draws nothing for.",
        "On a vertical frame a `split` takes the `top` or `bottom` half; on a wide one, `left` or `right`.",
        "A lower third is an `overlay` with `scrim = { opacity = 0 }`, the name or title low in the frame and the speaker clear above it; it needs no kind of its own.",
        "No cut inside a sentence, and no shot under about three seconds.",
    ]

    /// How a thing is drawn in a shot, with each connection's own words for how the shots are listed and how the
    /// camera's cards are seen, where it has a way to see them.
    public static func shotWorking(listing: String, cards: String?) -> String {
        "In a movie with shots every thing is drawn inside a shot's own table, as `[[shot.<name>.shape]]` and `[shot.<name>.group.<g>]`, never as a `[[shape]]` of the movie. A shot runs on its own time: 0 is its marker, where it starts, and `cut` is its end, so time a thing from 0 and nothing past `cut`; a silent shot's `cut` is at least its `length`. A `split` shot's things are placed in its half's own space, whose corner is the half's top left: half the frame's width for a `left` or `right` split, half its height for a `top` or `bottom` one. A `pip` shot's things are drawn on the full frame, kept clear of the speaker's window in its `corner`, whose height is its `inset` of the frame's. A name is bare inside its shot and `<shot>/<name>` from outside it. A `camera` shot draws nothing, and a `footage` shot holds nothing: its picture comes from elsewhere. To see the shots, \(listing)\(cards.map { "; to see a shot as it will sit with the speaker, \($0)" } ?? "")."
    }

    /// How the shots are listed and the cards seen where there is no command to run.
    public static let shotsListed = "the shots are listed with each message"
    public static let cardsDrawn = "`draw_frame` draws the camera's cards as the Stage does"

    /// How the AI is told of a scene's `refer`, the same through either connection: the files a series shares, the
    /// castings they give, `take`, and that a referred file is read and never changed.
    public static let referring = "A movie's top-level `refer` names other movie files it shares with the rest of its series; they give it their size, rate, style, physics, templates, data, cells and `bingo` block below its own values. A `[template.<name>]` holding `cast-member` is a casting: a person or thing of the series. To put one a casting names on the Stage, write a `[[shape]]` with `like = \"<name>\"` and its own `at`, and a `with` of only what this movie changes, before casting anyone anew. To use a group or a shape a referred file draws, write a `[[shape]]` with `take = \"<name>\"` and its `at`. Never change a file the movie refers to, since other movies read it too: to change what it gives, write the movie's own value over it in the movie."

    /// How the AI is told to use the cast the prompt lists, the same through either connection: a member that fits is
    /// used, and one that no part of the cast has is made first as a cast member beside the scene, by the loop a cast member's own
    /// assistant works by, and only then used and animated, the two kept apart.
    public static func casting(_ manner: Manner?) -> String {
        "Each message lists the cast: the cast members, pictures and fonts the movie can use by name. Where a member fits what the user asks for, use it rather than drawing the thing anew. A cast member is put on the Stage as a sprite, a `[[shape]]` entry naming it in `cast-member`, with `at` and any params in `with`; a picture with a `picture` shape whose `path` names its file; a font with a `text` shape whose `font` is one of the faces its line names. A member of the External Cast stands in the library, not beside the movie: take it before you use it, and use it as the answer says; a font of the External Cast's draws from the library as it is, and is taken for the movie to carry it. A member of the Built-In Cast is a cast member Liven carries: never take it or write a file for it, but use it by name in `cast-member` as it is, in any style, since it brings the colors it needs; give its sprite `label = true` to draw its name under it, which shows at 96 px and up. A cast member beside the movie of the same name is used in its place. " + olderWords + " " + makingMembers(manner)
    }

    /// How the AI is told what a thing is made of, the same through either connection: what a material is, that a
    /// thing made in the cast names one, and the names a thing may write in any look, those laid under every style.
    public static var materials: String {
        "What a thing is made of is its `material`, one of the names its style knows: a shape, a group, a part, a cast member or a sprite may write `material = \"<name>\"`, and a thing that writes none is made of the nearest group's above it. A material gives a simulated thing its `bounce`, `friction` and weight where its `physics` writes none, how far a mesh gives on its floor, and what the Bingo readers `material`, `impact` and `squash` read; a number the thing writes itself always wins. A cast member you make names one at the top of its file, and a part of another substance that moves on its own, a tree's crown or a lamp's glow, names its own in its `[group.<name>]`. The materials every look knows are written in families, a member `like` its family and taking every key it leaves out from it: " + Style.underlayMaterialFamilies.map { f in "`\(f.family)`" + (f.members.isEmpty ? "" : " (" + f.members.map { "`\($0)`" }.joined(separator: ", ") + ")") }.joined(separator: ", ") + "."
    }

    /// The words the app used before it spoke Director's, which a user may still type: each named beside the word
    /// the app says now, so the assistant reads either and answers in the new.
    public static let olderWords = "The user may still say the app's older words: a use for a sprite, the canvas for the Stage, the timeline for the Score and a timeline row for a channel, a beat for a marker, the narration lane for the Sound channel, the inspector for the Property Inspector, This Scene, Shared and Built In for the Internal, External and Built-In Cast, and a scene for a movie, the file the user works in. Each means the same thing; read either, and answer in the words the app says now."

    /// The older words a cast member's window can be spoken of in: its own, with nothing of a scene's.
    public static let olderMemberWords = "The user may still say the app's older words: the canvas for the Stage and the inspector for the Property Inspector. Each means the same thing; read either, and answer in the words the app says now."

    /// How a movie's assistant is told to set a person's face, the same through either connection: the three keys a
    /// sprite and a go take, each part's states and the expressions of the face set the movie's people wear (the
    /// manner's style folder's, else the fallback's), that a pose and a face are set apart, and a movie's own
    /// expressions. `listing` says how a member's face is listed, where the connection can list one.
    public static func facing(_ manner: Manner?, listing: String? = nil) -> String {
        guard let set = FaceSet.worn(in: manner?.folder) else { return "" }
        let said: [FaceSet.Family: String] = [.eyes: "the eyes", .lid: "the lids", .brow: "the brows", .mouth: "the mouth"]
        let states = FaceSet.Family.allCases.map { family -> String in
            let names = set.states(of: family).map { "`\($0)`" }.joined(separator: ", ")
            return "\(said[family] ?? family.rawValue) \(names)"
        }.joined(separator: "; ")
        let expressions = set.expressions.map { "`\($0)`" }.joined(separator: ", ")
        let keys = FaceSet.faceKeys.map { "`\($0)`" }.joined(separator: ", ")
        var text = "A person of the cast wears a face, and the movie sets it on the person's sprite with three keys, each optional. `expression = \"<name>\"` puts on a whole named face. `face = { … }` then changes the parts it names over that expression, by the keys \(keys): `gaze` is `[x, y]`, the way the eyes look, `[0, 0]` straight ahead and a length of 1 as far as they go, and every other key takes a state's name, or `{ to = \"<state>\", amount = <0 to 1> }` for part of the way to it; `lids` and `brows` set both sides, and a side's own key wins over them. `head = { tilt = <degrees>, by = [dx, dy] }` tilts and shifts the head. A sprite with none of them wears `rest`, the person's own resting face. The face set `\(set.name)` gives the states of \(states); and the expressions \(expressions). To change a face in time, write a `[[go]]` with `use` naming the sprite and `expression`, `face` or `head` beside its `at` and `dur`: `expression` replaces the whole face, `face` alone changes only the parts it names and leaves the rest as the last go left them, and a go may carry `to`, a pose, and an expression together, and `params`, a table of the sprite's number and point params to ease to their values, beside them or alone; a pose may set params too, as `params = { … }` in its table. A param moves in time only by a `[[go]]`, a pose, or a `with` formula of `t`, and the cast member reads a moving param only under `frame`. A pose never changes a face and an expression never moves a body, so write both where both are meant. A movie may name expressions of its own as `[expression.<name>]` tables at its top, each holding the keys `face` holds, and none named `rest`. Only a member whose file holds `[face]` takes these keys, and a person drawn in a small form rests, its expression not shown."
        if let listing { text += " " + listing }
        return text
    }

    /// How a person's face is written in a cast member's file, the same through either connection but for `check`,
    /// how the member is drawn in an expression.
    public static func memberFaces(check: String) -> String {
        "A person's full form draws no eyes, lids, brows or mouth of its own. It says where its face sits with a `[face]` table: `set`, the manner's face set by its style folder's name; `at`, the point between the eyes in the member's own space; `in`, the part the face is in, its `head`; and `after` or `before`, the `id` of the shape the face is drawn just after or before, or a table of them by part (`eyes`, `lids`, `brows`, `mouth`) where the member draws shapes between its features. The set draws the features there, so the person takes every expression a movie names: \(check), and look at it. A person's small form draws its resting face itself, as shapes. A person whose brows, lids or mouth are its own gives them in `[face.own]`, as `brow-left`, `brow-right`, `lid-left`, `lid-right` or `mouth`, each an outline in the set's space, a box of 240 by 240 with the point between the eyes at its center, written in the same commands as the set's own state of that part; and `lacks` lists the parts a person does not wear."
    }

    /// How a Claude Code run draws a member in an expression; with no checker it has no way to, and is told what
    /// `liven still` takes.
    static func stillFaced(checker: URL?, member: String) -> String {
        guard let checker else { return "`liven still` given the member with `--expression worried` draws it in one" }
        return "draw it in one with `\(checker.path) still \(member) --expression worried`, beside the options you draw it alone with"
    }

    /// What a movie's assistant is told of the face of a person it makes, within `makingMembers`.
    public static let makingFaces = "A person you make draws no eyes, lids, brows or mouth in its full form: it places the manner's face with a `[face]` table as the built-in people do, so it takes an `expression`, and draws its resting face itself only in a small form."

    /// How a scene's assistant makes a member no part of the cast has: as a cast member first, drawn alone, then used.
    static func makingMembers(_ manner: Manner?) -> String {
        let drawn = twoGrounds(manner)
            ? "draw it standing alone on the day and the night ground, look at both, and fix what fails until both pass"
            : "draw it standing alone on its manner's ground, look at it, and fix what fails until it passes"
        let named = manner.map { "the \($0.name) manner" } ?? "the movie's manner"
        return "When what the user asks for needs a member that the Internal, External and Built-In Cast do not have, make it first, as `props/<name>.toml` beside the movie, and never as shapes drawn in the movie: write it in \(named) as the built-in members are written, a `[[shape]]` list with an `about`, a `label`, a `height` and `lines = \"scale\"` and no acts, then \(drawn). Only then use it in the movie by name and animate it there. Keep the two apart: the member's file holds the member at rest, and the movie holds where it stands and how it moves. " + makingFaces
    }

    /// How the AI is told to set type, the same through either connection: what `font`, `case` and a draw's `pen`
    /// take, and that a font's outlines, or a pen path worked out from them, are written out only by Convert to Paths
    /// and Convert to Pen Path, which a restricted font refuses and it never works round.
    public static let lettering = [setting, lettersInMotion, converting, penPaths].joined(separator: " ")

    /// The parts of `lettering` that hold for a thing at rest, which a cast member's assistant is told: what `font` and `case`
    /// take, and that a font's outlines are written out only by Convert to Paths, which it never works round.
    public static let stillLettering = setting + " " + converting

    /// What `font` and `case` take.
    static let setting = "A `text` shape's `font` takes a face's PostScript name, such as `IBMPlexSerif-Bold`, or a family's name for its regular face; with none it is set in the style's face. Liven's type is IBM Plex, built in and the same on every Mac: Plex Sans, Sans Condensed, Serif and Mono, every weight with its italic, the regular faces named `IBMPlexSans`, `IBMPlexMono` and `IBMPlexSerif-Regular` and Sans Condensed's `IBMPlexSansCond-…`; each style sets its type in the face its `[type]` names, which `liven style <name>` prints, and a face found nowhere is drawn in `IBMPlexSans-Bold`. Apple's system face, SF, is never content unless the user asks for it: then, and only then, write `font = \"system\"`. A font the user names with `&` comes with a line saying what it is and where it was found: write that name, exactly. `case` takes `upper`, `lower` or `title` and sets the letters so without changing `text`; with none they read as typed."

    /// How type is written on or by hand, which is motion.
    static let lettersInMotion = "To write type on or reveal it as handwriting, keep it a `text` shape and give it `draw`, `enter = \"write-on\"`, `enter = \"handwrite\"` or `trace`: all of them draw from the font as it is. `pen` takes only `hand`, on a `text`'s `draw` (`draw = { at = 1, dur = 2, pen = \"hand\" }`): the letters are written stroke by stroke as a hand would, with no pen path to write, and `enter = \"handwrite\"` is that as a move."

    /// That a text's glyphs are written out as paths only by Convert to Paths, never by hand.
    static let converting = "Writing a text's glyphs out as `path` shapes is Convert to Paths in the app's Edit menu, or `liven outline`, which is the user's to run, and it is refused for a font whose file restricts what may be done with its outlines. When it is refused, say so and leave the text a `text` shape. Never work round a refusal, or stand in for the conversion, by writing a font's letterforms as `path` data yourself."

    /// That a hand-written text's pen path is written out only by Convert to Pen Path, never by hand.
    static let penPaths = "Writing a hand-written text's pen path out as a hidden `path` it traces is Convert to Pen Path in the Edit menu, or `liven outline --pen`, also the user's to run and refused for the same fonts. When Convert to Pen Path is refused, say so and leave the text written by hand as it is. Never work round that refusal by writing the pen path as `path` data yourself."

    /// How the AI is told to draw a thing, the same through either connection: in the scene's manner, by its rules,
    /// from a member before anew, in the members' shape, and checked by eye. `own` says whether the manner is the
    /// scene's own style's or the one the cast falls back to; with no manner, nothing names one.
    public static func drawing(_ manner: Manner?, own: Bool) -> String {
        let member = "Before drawing a thing anew, use a built-in or cast member that is the thing or near it."
        guard let manner else { return drawingLead(nil, own: own) + member + " " + checkingFaces }
        return drawingLead(manner, own: own) + manner.rules + ". " + member + " A thing drawn anew in \(manner.name) is written as the built-in members are: " + manner.shape + ". " + checkingFaces
    }

    /// The manner a scene draws in, and that a thing drawn in it follows its rules.
    static func drawingLead(_ manner: Manner?, own: Bool) -> String {
        let lead = "Draw in the movie's manner, the look its style gives everything on screen. "
        guard let manner else { return lead }
        return lead + (own ? "This movie is in \(manner.name), whose rules are given after the reference: follow them, "
            : "The cast falls back to \(manner.name), whose rules are given after the reference: a thing drawn in \(manner.name) follows them, ")
    }

    /// That every face is checked by eye at the size it is used.
    static let checkingFaces = "Check every face by eye, drawn at the size it is used, before you finish."

    /// How the AI is told which kinds of shape and which choreographies the app does not offer, the same through
    /// either connection; none when it offers every one.
    public static func withholding(_ kinds: [String], choreographies: [String] = []) -> String? {
        func list(_ names: [String]) -> String {
            let quoted = names.map { "`\($0)`" }
            return quoted.count == 1 ? quoted[0] : quoted.dropLast().joined(separator: ", ") + " and " + quoted[quoted.count - 1]
        }
        var said: [String] = []
        if !kinds.isEmpty {
            said.append("The app does not offer the \(kinds.count == 1 ? "kind" : "kinds") of shape \(list(kinds)), though the engine draws \(kinds.count == 1 ? "it" : "them"). Never use \(kinds.count == 1 ? "it" : "one") unless the movie already has one.")
        }
        if !choreographies.isEmpty {
            let one = choreographies.count == 1
            said.append("Nor does it offer the \(one ? "choreography" : "choreographies") \(list(choreographies)): never write `choreography` as \(one ? "it" : "one of them") unless the movie already does.")
        }
        return said.isEmpty ? nil : said.joined(separator: " ")
    }

    /// The sentence that tells both prompts how to see members of the built-in cast together, as one sheet: before a
    /// member is chosen for a part or one is drawn like another, and to judge its smaller forms.
    public static func sheeting(checker: URL, pictures: URL, styles: String) -> String {
        "To see members of the built-in cast together, `\(checker.path) sheet --style <style> <name> <name>… --out \(pictures.path)/<name>.png\(styles)` draws each member named on the style's ground with its name under it, `--category <word>` in the place of the names draws a category's, `--style <style>,<style>` draws each member in each style side by side, and `--sizes` draws each member's full form at 48 px beside its small form, and its small form at 24 px beside its mark. Draw one and read it before you choose a member for a part, and before you draw a member like others of the cast, so it is seen beside them."
    }

    /// How the AI is told to run `liven`: alone, by its full path, since a command chained after a `cd` or piped
    /// into another never matches the rule that allows it and is refused; and what `shapes` and `style` are for.
    static func commands(checker: URL, scene: URL, lookup: String, fonts: String = "") -> String {
        "Run `\(checker.path)` by its full path, one command per call: never after `cd`, never piped into another command and never chained with `;`, `&&` or `|`, because a chained command is refused even when each part of it is allowed. `\(checker.path) shapes` lists the kinds of shape a movie can draw and the keys each takes, and `\(checker.path) bingo` how a value is worked out with `=` and repeated with `each`. `\(checker.path) curves` lists the curves an act's `ease` can name, `\(checker.path) materials \(scene.path)\(lookup)` the materials a thing can name with their numbers, and `\(checker.path) moves \(scene.path)\(lookup)` lists the named moves a shape or group can `enter`, `leave` or `accent` with, each with its duration and character, and `\(checker.path) behaviors \(scene.path)\(lookup)` the behaviors a thing can `behave` by, each with its params. `\(checker.path) fonts \(scene.path)\(fonts)` lists the fonts a `text` shape's `font` can name, those beside the movie first, then the library's, then the ones built in, then the Mac's; it is long, so run it only when you need a face the user has not named. `\(checker.path) style \(scene.path)\(lookup)` prints the values of the style the movie is drawn in, its palette's colors among them, and `\(checker.path) style <name>\(lookup)` prints a style by name, such as `neomod`. `\(checker.path) words \(scene.path)` prints the movie's narration as lines with their times, and `\(checker.path) words \(scene.path) --find \"<phrase>\"` each place a phrase is spoken, with its time and its line. `\(checker.path) shots \(scene.path)` prints a movie's shots, one line each with its kind, its span and its note. Read the reference and these commands' output for what a movie or a style can say, never the engine's source."
    }

    // MARK: The control channel's frames

    /// The id Liven's `initialize` request goes by, so its response is known when it comes.
    public static let initializeID = "liven-initialize"

    /// The `initialize` request, sent first: Claude Code answers it before the turn with what it offers, its models
    /// among them.
    public static func initialize() -> String {
        json(["type": "control_request", "request_id": initializeID, "request": ["subtype": "initialize"]])
    }

    /// A prompt as the user message the control channel takes.
    public static func message(_ text: String) -> String {
        json(["type": "user", "session_id": "", "parent_tool_use_id": NSNull(),
              "message": ["role": "user", "content": [["type": "text", "text": text]]]])
    }

    /// The answer to a `can_use_tool` request: allowed with the input it asked to run, or denied with the words
    /// Claude Code hands back to the model as the call's result.
    public static func answer(_ request: PermissionRequest, _ answer: PermissionAnswer) -> String {
        let response: [String: Any]
        switch answer {
        case .allow: response = ["behavior": "allow", "updatedInput": request.inputObject]
        case .deny(let message): response = ["behavior": "deny", "message": message]
        case .answered(let answers):
            var input = request.inputObject
            input["answers"] = answers
            response = ["behavior": "allow", "updatedInput": input]
        }
        return json(["type": "control_response",
                     "response": ["subtype": "success", "request_id": request.id, "response": response]])
    }

    /// What a request is answered with when nothing in the app can ask the user about it: denied, in words that
    /// say it needed approval, as Claude Code's own refusal does.
    public static let unasked = "This requires approval, and Liven had nobody to ask."

    /// What a request still waiting is answered with when the turn is stopped.
    public static let stopped = ToolPresenting.Refusal.deniedMessage + " The turn was stopped."

    /// The folder a session's frames are written to: in the temporary folder, under the running app's name and the
    /// session's id, so it is never beside the scene and never mistaken for part of it.
    public static func pictures(session: UUID, in temporary: URL = FileManager.default.temporaryDirectory,
                                product: String = Product.name) -> URL {
        temporary.appendingPathComponent(product, isDirectory: true).appendingPathComponent(session.uuidString.lowercased(), isDirectory: true)
    }

    /// Removes every session's frames, those of any other copy of this app running among them: nothing in the app
    /// calls it, since a quitting app discards its own documents' sessions alone (`Document.discardPictures`).
    public static func discardAllPictures(in temporary: URL = FileManager.default.temporaryDirectory,
                                          product: String = Product.name) {
        try? FileManager.default.removeItem(at: temporary.appendingPathComponent(product, isDirectory: true))
    }

    /// Whether a run failed because Claude Code no longer has the session it was asked to resume.
    public static func lostSession(_ failure: String) -> Bool {
        failure.contains("No conversation found")
    }

    /// The line a prompt's reply opens with when the session it was to resume is gone.
    public static let forgotten = "*The AI no longer remembers what came before; this prompt begins a new conversation.*\n\n"
}

/// The reference, `docs/liven.md`, as the AI is given it.
public enum Reference {
    /// The heading the part on writing a scene and a style begins at, and the one it ends before.
    public static let begins = "## The three layers"
    public static let ends = "## The app"

    /// The part of the reference that says what a scene and a style can say: from "The three layers" to "The app",
    /// leaving out the command's own page before it and, after it, how the app is used and how the engine is
    /// checked, which are near two thirds of the file and nothing a scene is written from. The whole text when
    /// either heading is not found.
    public static func writing(_ text: String) -> String {
        let lines = text.components(separatedBy: "\n")
        guard let first = lines.firstIndex(of: begins),
              let last = lines[first...].firstIndex(of: ends) else { return text }
        return lines[first..<last].joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// The heading of the manner's part a thing is not drawn from: what the engine does not yet do.
    public static let gaps = "## Known gaps in the engine"

    /// The part of a manner's text (its `manner.md`) a thing is drawn from: the whole of it before "Known gaps in the
    /// engine", which says what the engine lacks and nothing a drawing is made by. The whole text when the heading
    /// is not found.
    public static func manner(_ text: String) -> String {
        let lines = text.components(separatedBy: "\n")
        guard let last = lines.firstIndex(of: gaps) else { return text }
        return lines[..<last].joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// The headings that bound the two parts of the reference a cast member is drawn from: names and cast members, up to clocks;
    /// and the shapes, up to writing by hand.
    public static let castMemberBegins = "### Names"
    public static let castMemberEnds = "### Clocks: a group's own time"
    public static let shapesBegin = "### The shapes"
    public static let shapesEnd = "#### Writing by hand"

    /// The part of the reference a cast member is drawn from: names and cast members, with a cast member's params, `height`, `lines`,
    /// forms and `shed_below`; then the shapes and their paint, up to text written by hand. Nothing of acts, beats,
    /// narration, moves, behaviors, Bingo or physics, which a member at rest never says. The whole text when a
    /// heading is not found.
    public static func castMember(_ text: String) -> String {
        let lines = text.components(separatedBy: "\n")
        func part(_ begins: String, _ ends: String) -> String? {
            guard let first = lines.firstIndex(of: begins), let last = lines[first...].firstIndex(of: ends) else { return nil }
            return lines[first..<last].joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        }
        guard let members = part(castMemberBegins, castMemberEnds), let shapes = part(shapesBegin, shapesEnd) else { return text }
        return members + "\n\n" + shapes
    }
}

/// What `Liven.app` carries for the AI in its `Contents/Resources`: the reference for a scene and a style and the
/// `liven` command that checks one. None is there when the app runs unbundled, from `swift run`. The manner is the
/// style's, read from its folder (`Manner`), and is not carried here.
public enum Carried {
    public static func reference(in bundle: Bundle = .main) -> URL? {
        guard let url = bundle.resourceURL?.appendingPathComponent("liven.md"), FileManager.default.fileExists(atPath: url.path) else { return nil }
        return url
    }

    public static func checker(in bundle: Bundle = .main) -> URL? {
        guard let url = bundle.resourceURL?.appendingPathComponent("liven"), FileManager.default.isExecutableFile(atPath: url.path) else { return nil }
        return url
    }
}

// MARK: - Login state

/// Where Claude Code stands on this machine: the four answers `claude auth status --json` can lead to.
public enum ClaudeCodeState: Equatable {
    case notInstalled
    case signedOut
    case signedIn(email: String?, plan: String?)
    /// `claude` is there but did not answer in time, which says nothing about whether it is signed in.
    case noAnswer

    /// Whether a prompt can be sent through it.
    public var isReady: Bool {
        if case .signedIn = self { return true }
        return false
    }

    /// The pane's one line.
    public var line: String {
        switch self {
        case .notInstalled: return "Not installed"
        case .signedOut: return "Signed out"
        case .noAnswer: return "No answer"
        case .signedIn(let email, let plan):
            var line = "Signed in"
            if let email { line += " as \(email)" }
            if let plan { line += " · \(plan.prefix(1).uppercased() + plan.dropFirst())" }
            return line
        }
    }

    /// `claude auth status --json`'s output read: signed in with the account it names, or, for `loggedIn: false` and
    /// for anything that does not read, signed out, so the pane offers Sign In rather than nothing.
    public init(status: Data) {
        guard let object = try? JSONSerialization.jsonObject(with: status) as? [String: Any], object["loggedIn"] as? Bool == true else {
            self = .signedOut
            return
        }
        self = .signedIn(email: object["email"] as? String, plan: object["subscriptionType"] as? String)
    }
}

// MARK: - The stream

/// One thing a line of Claude Code's stream-json said.
public enum ClaudeStreamEvent: Equatable {
    /// The session began: its id, and the model answering.
    case started(session: String, model: String?)
    /// Part of the reply.
    case turn(TurnEvent)
    /// The request ended with this closing message.
    case finished(String)
    /// The request ended in failure, in Claude Code's words.
    case failed(String)
    /// Claude Code answered the `initialize` request, with what it offers as JSON text.
    case initialized(String)
    /// Claude Code asks whether a tool call may run.
    case asked(PermissionRequest)
    /// Claude Code no longer waits for the answer to the request with this id.
    case withdrawn(String)
}

/// Reads Claude Code's stream-json output one line at a time, into the reply's events: text and thinking as they
/// stream, each tool call as it starts, then its whole input, then its result, and each request's tokens. Text and
/// thinking come twice when partial messages are on, once streamed and once in the whole message; the whole message
/// is read only for what did not stream. The last line is the result, which carries the model's window.
public struct ClaudeStreamReader {
    /// Whether blocks arrive as partial messages, which the whole messages then repeat: true from the first block
    /// streamed of any kind, so thinking streamed before any text is not reported again from its whole message.
    private var streamed = false
    /// Whether any text has been reported, so a closing message that did not stream is reported once.
    private var said = false
    /// Whether the last thing reported was text, so a second text block is set apart from the first.
    private var lastWasText = false
    /// The tool calls already started, by id.
    private var tools: Set<String> = []
    /// Whether a request's tokens have been reported from the stream.
    private var counted = false

    public init() {}

    public mutating func read(_ line: String) -> [ClaudeStreamEvent] {
        guard let data = line.data(using: .utf8), let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [] }
        switch object["type"] as? String {
        case "system":
            if object["subtype"] as? String == "compact_boundary" { return Self.boundary(object) }
            guard object["subtype"] as? String == "init", let session = object["session_id"] as? String else { return [] }
            let model = object["model"] as? String
            return [.started(session: session, model: model)] + (model.map { [.turn(.model($0))] } ?? [])
        case "stream_event":
            return event(object["event"] as? [String: Any] ?? [:]).map { .turn($0) }
        case "assistant":
            let content = (object["message"] as? [String: Any])?["content"] as? [[String: Any]] ?? []
            return content.flatMap { block($0) }.map { .turn($0) }
        case "user":
            let content = (object["message"] as? [String: Any])?["content"] as? [[String: Any]] ?? []
            return content.compactMap { item -> ClaudeStreamEvent? in
                guard item["type"] as? String == "tool_result", let id = item["tool_use_id"] as? String else { return nil }
                lastWasText = false
                return .turn(.toolFinished(id: id, result: Self.text(of: item["content"]), failed: item["is_error"] as? Bool == true))
            }
        case "control_request":
            guard let request = PermissionRequest(object) else { return [] }
            return [.asked(request)]
        case "control_cancel_request":
            return (object["request_id"] as? String).map { [.withdrawn($0)] } ?? []
        case "control_response":
            let response = object["response"] as? [String: Any] ?? [:]
            guard response["request_id"] as? String == ClaudeCode.initializeID else { return [] }
            return [.initialized(ClaudeCode.json(response["response"] as? [String: Any] ?? [:]))]
        case "result":
            var events: [ClaudeStreamEvent] = []
            // A turn that made no request, as `/compact` is, ends on a result whose usage is all zero, which is no count.
            if !counted, let usage = object["usage"] as? [String: Any], Self.usage(usage).total > 0 { events.append(.turn(.usage(Self.usage(usage)))) }
            let models = object["modelUsage"] as? [String: Any] ?? [:]
            if let window = models.values.compactMap({ ($0 as? [String: Any])?["contextWindow"] as? Int }).first {
                events.append(.turn(.window(window)))
            }
            let text = (object["result"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if object["is_error"] as? Bool == true || object["subtype"] as? String != "success" {
                return events + [.failed(text.isEmpty ? Self.failure(object) : text)]
            }
            if !said, !text.isEmpty { events.append(.turn(.text(text))) }
            return events + [.finished(text)]
        default:
            return []
        }
    }

    /// A compaction's boundary, the one `/compact` makes and the one Claude Code makes of itself near the window's
    /// end alike: the context before it and after it.
    static func boundary(_ object: [String: Any]) -> [ClaudeStreamEvent] {
        let metadata = object["compact_metadata"] as? [String: Any] ?? [:]
        return [.turn(.compacted(before: metadata["pre_tokens"] as? Int, after: metadata["post_tokens"] as? Int))]
    }

    private mutating func event(_ event: [String: Any]) -> [TurnEvent] {
        switch event["type"] as? String {
        case "content_block_start":
            let block = event["content_block"] as? [String: Any] ?? [:]
            streamed = true
            switch block["type"] as? String {
            case "thinking", "redacted_thinking":
                lastWasText = false
                return [.thinking("")]
            case "text":
                return lastWasText ? [.text("\n\n")] : []
            case "tool_use":
                guard let id = block["id"] as? String else { return [] }
                tools.insert(id)
                lastWasText = false
                return [.toolStarted(id: id, name: block["name"] as? String ?? "")]
            default:
                return []
            }
        case "content_block_delta":
            guard let delta = event["delta"] as? [String: Any] else { return [] }
            switch delta["type"] as? String {
            case "text_delta":
                guard let text = delta["text"] as? String, !text.isEmpty else { return [] }
                streamed = true
                said = true
                lastWasText = true
                return [.text(text)]
            case "thinking_delta":
                guard let text = delta["thinking"] as? String, !text.isEmpty else { return [] }
                return [.thinking(text)]
            default:
                return []
            }
        case "message_delta":
            guard let usage = event["usage"] as? [String: Any] else { return [] }
            counted = true
            return [.usage(Self.usage(usage))]
        default:
            return []
        }
    }

    private mutating func block(_ block: [String: Any]) -> [TurnEvent] {
        switch block["type"] as? String {
        case "tool_use":
            guard let id = block["id"] as? String else { return [] }
            let name = block["name"] as? String ?? ""
            let input = block["input"] as? [String: Any] ?? [:]
            var events: [TurnEvent] = []
            if !tools.contains(id) {
                tools.insert(id)
                events.append(.toolStarted(id: id, name: name))
            }
            lastWasText = false
            return events + [.toolInput(id: id, input: ClaudeCode.json(input), target: Self.target(name, input))]
        case "text" where !streamed:
            guard let text = block["text"] as? String, !text.isEmpty else { return [] }
            let events: [TurnEvent] = lastWasText ? [.text("\n\n"), .text(text)] : [.text(text)]
            said = true
            lastWasText = true
            return events
        case "thinking" where !streamed:
            guard let text = block["thinking"] as? String, !text.isEmpty else { return [] }
            lastWasText = false
            return [.thinking(text)]
        default:
            return []
        }
    }

    /// What a tool acts on, short: a file by its name alone, a command as it was typed, a search by its pattern.
    static func target(_ tool: String, _ input: [String: Any]) -> String {
        if let path = input["file_path"] as? String { return (path as NSString).lastPathComponent }
        if let command = input["command"] as? String { return command }
        if let pattern = input["pattern"] as? String { return pattern }
        return ""
    }

    /// A request's tokens, from a `usage` object.
    static func usage(_ usage: [String: Any]) -> Usage {
        Usage(input: usage["input_tokens"] as? Int ?? 0, cacheWrite: usage["cache_creation_input_tokens"] as? Int ?? 0,
              cacheRead: usage["cache_read_input_tokens"] as? Int ?? 0, output: usage["output_tokens"] as? Int ?? 0)
    }

    /// A tool result's words: its text, or the text items of its content joined; nil when it has none.
    static func text(of content: Any?) -> String? {
        if let text = content as? String { return text }
        guard let items = content as? [[String: Any]] else { return nil }
        let texts = items.compactMap { $0["type"] as? String == "text" ? $0["text"] as? String : nil }
        return texts.isEmpty ? nil : texts.joined(separator: "\n")
    }

    private static func failure(_ result: [String: Any]) -> String {
        // What Claude Code said went wrong, when it said, such as a session it no longer has.
        let said = (result["errors"] as? [Any] ?? []).compactMap { $0 as? String }.filter { !$0.isEmpty }
        if !said.isEmpty { return said.joined(separator: "\n") }
        switch result["subtype"] as? String {
        case "error_max_turns": return "Claude Code stopped after its limit of turns."
        case let subtype?: return "Claude Code stopped: \(subtype)."
        case nil: return "Claude Code stopped without saying why."
        }
    }
}

extension ClaudeCode {
    /// A tool's input as JSON text, its keys sorted so the same input always reads the same.
    static func json(_ object: [String: Any]) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys, .withoutEscapingSlashes]) else { return "{}" }
        return String(decoding: data, as: UTF8.self)
    }
}

// MARK: - The connection

/// Claude Code as a connection. A document keeps one, and so one session: its first prompt starts it and every later
/// prompt resumes it. A session kept from before the app last quit is resumed the same way; one Claude Code no longer
/// has is begun again, and the reply says the AI no longer remembers what came before.
@MainActor
public final class ClaudeCodeConnection: Connection {
    public let kind = AIConnectionKind.claudeCode
    /// The conversation's id with Claude Code.
    public private(set) var session = UUID()
    /// The connection's own id, which names its pictures folder; it outlives a session begun again.
    private let folder = UUID()
    /// The reference and the checker the app carries, given in or named in the system prompt. The manner is read
    /// each turn from the scene's style (`Manner.resolve(scene:styles:)`).
    public var reference: URL?
    public var checker: URL?
    private let settings: Settings
    /// Whether the session exists yet, so the next prompt resumes it rather than starting it again.
    private var begun = false
    /// A session kept for another scene, which the first prompt forks rather than resumes; nil once it has.
    private var forking: UUID?
    /// The frames written so far, so each prompt's has its own name.
    private var frames = 0
    /// The scene's own model, effort, mode and allow rules, kept with its transcript; its next prompt runs with them,
    /// and with the defaults in Settings ▸ AI where it has no settings of its own.
    public var scene = SceneAI()
    /// The scene files this conversation has left by Save As…, which every run is told of and kept from changing.
    public var formerScenes: [URL] = []
    /// Who answers Claude Code's requests to run a tool call; with none, each is denied as needing approval nobody
    /// could give, which the reply shows as not allowed.
    public var approve: (@MainActor (PermissionRequest) async -> PermissionAnswer)?
    private var pictures: URL { ClaudeCode.pictures(session: folder) }
    public var picturesFolder: URL { pictures }

    public init(settings: Settings = Settings(), reference: URL? = Carried.reference(), checker: URL? = Carried.checker()) {
        self.settings = settings
        self.reference = reference
        self.checker = checker
    }

    deinit {
        try? FileManager.default.removeItem(at: ClaudeCode.pictures(session: folder))
    }

    /// The session to keep with the transcript, once Claude Code has begun it, or the one still to be forked; nil
    /// before either.
    public var resumable: String? {
        begun ? session.uuidString.lowercased() : forking?.uuidString.lowercased()
    }

    /// Whether `resumable` is another scene's session, which the next prompt forks.
    public var forks: Bool { !begun && forking != nil }

    /// Takes up a session kept from before, so the next prompt resumes it; or, when it was another scene's, forks it,
    /// so this scene's prompts never land in that scene's conversation.
    public func resume(_ id: String, fork: Bool = false) {
        guard let kept = UUID(uuidString: id) else { return }
        if fork {
            forking = kept
            session = UUID()
            begun = false
        } else {
            forking = nil
            session = kept
            begun = true
        }
    }

    /// Forgets the session: the next prompt begins a new one.
    public func forget() {
        session = UUID()
        begun = false
        forking = nil
    }

    /// Removes the frames this session's prompts were sent with; the document calls it when it closes, since an app
    /// that quits never runs `deinit`.
    public func discardPictures() {
        try? FileManager.default.removeItem(at: pictures)
    }

    /// Writes a prompt's frame, a named member's picture or a reference's, into the session's folder and returns where; nil if it
    /// cannot be written, and the prompt then goes without it.
    private func write(_ frame: Data, name: String = "canvas") -> URL? {
        frames += 1
        let safe = name.filter { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" }
        let url = pictures.appendingPathComponent("\(safe.isEmpty ? "member" : safe)-\(frames).png")
        do {
            try FileManager.default.createDirectory(at: pictures, withIntermediateDirectories: true)
            try frame.write(to: url)
            return url
        } catch {
            return nil
        }
    }

    public func send(_ request: PromptRequest, report: @escaping @Sendable (TurnEvent) -> Void) async throws {
        guard let claude = ClaudeCode.find(settings) else { throw ClaudeCodeConnection.notInstalled }
        let picture = request.context.frame.flatMap { write($0) }
        let members = request.context.named.map { named in
            named.picture.flatMap { write($0, name: "member-" + named.entry.name) }.map(PromptContext.MemberPicture.file)
        }
        let references = request.context.references.map { reference in
            write(reference.picture, name: "reference-" + (reference.name as NSString).deletingPathExtension).map(PromptContext.MemberPicture.file)
        }
        let boards = request.context.boards.map { board in
            write(board.picture, name: "board-" + board.name).map(PromptContext.MemberPicture.file)
        }
        // The folder is there before the session runs, so a still it draws has somewhere to land.
        try? FileManager.default.createDirectory(at: pictures, withIntermediateDirectories: true)
        do {
            try await run(claude, request, picture: picture, members: members, references: references, boards: boards, report: report)
        } catch let failure as ConnectionFailure where (begun || forking != nil) && ClaudeCode.lostSession(failure.description) {
            // The session kept is gone from Claude Code: the prompt begins a new one, and says so.
            forget()
            report(.text(ClaudeCode.forgotten))
            try await run(claude, request, picture: picture, members: members, references: references, boards: boards, report: report)
        }
    }

    private func run(_ claude: URL, _ request: PromptRequest, picture: URL?, members: [PromptContext.MemberPicture?], references: [PromptContext.MemberPicture?],
                     boards: [PromptContext.MemberPicture?], report: @escaping @Sendable (TurnEvent) -> Void) async throws {
        // The manner the scene's style draws in, its own or the fallback's, read this turn.
        let manner = Manner.resolve(scene: request.scene, styles: settings.stylesFolder)
        let arguments = ClaudeCode.arguments(
            session: session, resuming: begun, forking: begun ? nil : forking,
            systemPrompt: request.castMember ? castMemberPrompt(request) : request.auditioning ? auditionPrompt(request, manner: manner?.manner)
                : ClaudeCode.systemPrompt(scene: request.scene, reference: reference, checker: checker, pictures: pictures,
                                                  styles: settings.stylesFolder, moves: settings.library?.folder(.moves),
                                                  behaviors: settings.library?.folder(.behaviors), bingo: settings.library?.folder(.bingo), former: formerScenes,
                                                  withheld: settings.offering().withheld,
                                                  choreographies: settings.offering().withheldChoreographies, library: settings.libraryFolder,
                                                  text: reference.flatMap { try? String(contentsOf: $0, encoding: .utf8) },
                                                  manner: manner?.manner, own: manner?.own ?? false,
                                                  catalog: MotionCatalog(folders: [Library.movesFolder(of: request.scene)] + (settings.library.map { [$0.folder(.moves)] } ?? [])),
                                                  behaviorCatalog: BehaviorCatalog(folders: [Library.behaviorsFolder(of: request.scene)] + (settings.library.map { [$0.folder(.behaviors)] } ?? []))),
            ai: scene.effective(settings.aiDefaults), catalog: settings.claudeModels, allowed: scene.allowed,
            checker: checker, pictures: pictures, room: request.scene.deletingLastPathComponent(), former: formerScenes,
            referred: ClaudeCode.refused(request),
            take: request.castMember || request.auditioning ? nil : settings.libraryFolder.map { ($0, request.scene) },
            questions: !request.castMember && !request.auditioning, editable: ClaudeCode.editable(request))
        // Compact Conversation is Claude Code's own `/compact` on the resumed session, sent alone.
        let prompt = request.compaction.map(Compacting.prompt(focus:)) ?? ([ClaudeCode.moved(to: request.scene, from: formerScenes, castMember: request.castMember)].compactMap { $0 }
            + [request.context.text(before: request.prompt, picture: picture.map { .file($0) }, members: members, references: references, boards: boards)]).joined(separator: "\n\n")
        var reader = ClaudeStreamReader()
        var ending: ClaudeStreamEvent?
        let run = try ControlChannel(claude, arguments, directory: ClaudeCode.workFolder,
                                     first: [ClaudeCode.initialize(), ClaudeCode.message(prompt)])
        try await withTaskCancellationHandler {
            for try await line in run.lines {
                for event in reader.read(line) {
                    switch event {
                    case .started(let id, _): if id == session.uuidString.lowercased() { begun = true; forking = nil }
                    case .turn(let part): report(part)
                    case .finished, .failed:
                        ending = event
                        run.finish()
                    case .asked(let asked):
                        run.ask(asked)
                        let answer = await approve?(asked) ?? .deny(ClaudeCode.unasked)
                        run.answer(asked, answer)
                    case .withdrawn(let id): run.withdraw(id)
                    case .initialized(let response): settings.remember(initialize: response)
                    }
                }
            }
        } onCancel: {
            run.stop()
        }
        let status = run.wait()
        try Task.checkCancellation()
        switch ending {
        case .finished: return
        case .failed(let message): throw ConnectionFailure(message)
        default: throw ConnectionFailure(run.ended(status))
        }
    }

    /// The instructions for a cast member's request: the cast member branch, with the commands naming the styles and fonts the app
    /// looks in, and no catalog of moves or behaviors.
    private func castMemberPrompt(_ request: PromptRequest) -> String {
        ClaudeCode.castMemberPrompt(castMember: request.scene, reference: reference, checker: checker, pictures: pictures, styles: settings.stylesFolder,
                              former: formerScenes, withheld: settings.offering().withheld, library: settings.libraryFolder,
                              text: reference.flatMap { try? String(contentsOf: $0, encoding: .utf8) },
                              manner: Manner.resolve(scene: request.setting, styles: settings.stylesFolder)?.manner)
    }

    /// The instructions for an audition's request: the cast member branch widened to the roster, in the movie's manner.
    private func auditionPrompt(_ request: PromptRequest, manner: Manner?) -> String {
        ClaudeCode.auditionPrompt(scene: request.scene, roster: request.roster, reference: reference, checker: checker, pictures: pictures,
                                  styles: settings.stylesFolder, withheld: settings.offering().withheld, library: settings.libraryFolder,
                                  text: reference.flatMap { try? String(contentsOf: $0, encoding: .utf8) }, manner: manner)
    }

    /// The Test button: one small request with no tools and no session kept, answered with what came back.
    public func test() async throws -> String {
        guard let claude = ClaudeCode.find(settings) else { throw ClaudeCodeConnection.notInstalled }
        var arguments = ["-p", "--input-format", "stream-json", "--output-format", "stream-json", "--verbose", "--tools", "",
                         "--strict-mcp-config", "--no-session-persistence"] + ClaudeCode.isolation
        let ai = settings.aiDefaults, catalog = settings.claudeModels
        if ai.model != "default" { arguments += ["--model", ai.model] }
        if let effort = ai.effort(in: catalog) { arguments += ["--effort", effort.rawValue] }
        let run = try ControlChannel(claude, arguments, directory: FileManager.default.temporaryDirectory,
                                     first: [ClaudeCode.initialize(), ClaudeCode.message("Reply with the single word: ready")])
        var reader = ClaudeStreamReader()
        var model: String?
        var ending: ClaudeStreamEvent?
        try await withTaskCancellationHandler {
            for try await line in run.lines {
                for event in reader.read(line) {
                    switch event {
                    case .started(_, let name): model = name
                    case .finished, .failed:
                        ending = event
                        run.finish()
                    case .asked(let asked):
                        run.ask(asked)
                        run.answer(asked, .deny(ClaudeCode.unasked))
                    case .initialized(let response): settings.remember(initialize: response)
                    case .turn, .withdrawn: break
                    }
                }
            }
        } onCancel: {
            run.stop()
        }
        let status = run.wait()
        switch ending {
        case .finished(let message): return model.map { "\($0) answered “\(message)”" } ?? "Answered “\(message)”"
        case .failed(let message): throw ConnectionFailure(message)
        default: throw ConnectionFailure(run.ended(status))
        }
    }

    /// Where Claude Code stands now: not installed, or what `claude auth status --json` says within five seconds.
    public static func state(_ settings: Settings = Settings()) async -> ClaudeCodeState {
        guard let claude = ClaudeCode.find(settings) else { return .notInstalled }
        guard let output = await LineProcess.capture(claude, ["auth", "status", "--json"], timeout: 5) else { return .noAnswer }
        return ClaudeCodeState(status: output)
    }

    /// The models Claude Code offers now, asked for by the `initialize` handshake alone: no prompt is sent, so no
    /// turn runs and nothing is billed, and `claude` ends once its standard input closes. What it reports is kept in
    /// the defaults; nil when it reports nothing within `timeout` seconds.
    @discardableResult
    public static func catalog(_ settings: Settings = Settings(), timeout: Double = 15) async -> [ModelChoice]? {
        guard let claude = ClaudeCode.find(settings),
              let run = try? ControlChannel(claude, ["-p", "--input-format", "stream-json", "--output-format", "stream-json",
                                                     "--verbose", "--tools", "", "--strict-mcp-config", "--no-session-persistence"]
                                                     + ClaudeCode.isolation,
                                            directory: FileManager.default.temporaryDirectory, first: [ClaudeCode.initialize()])
        else { return nil }
        let clock = Task.detached {
            try await Task.sleep(nanoseconds: UInt64(timeout * 1_000_000_000))
            run.stop()
        }
        defer { clock.cancel() }
        var reader = ClaudeStreamReader()
        var models: [ModelChoice]?
        do {
            reading: for try await line in run.lines {
                for case .initialized(let response) in reader.read(line) {
                    let reported = ModelCatalog.models(initialize: response)
                    if !reported.isEmpty {
                        settings.claudeModels = reported
                        models = reported
                    }
                    run.finish()
                    break reading
                }
            }
        } catch {}
        run.finish()
        _ = await Task.detached { run.wait() }.value
        return models
    }

    /// Sign In: `claude auth login`, which opens the browser and returns when the user is done, then the state again.
    public static func signIn(_ settings: Settings = Settings()) async -> ClaudeCodeState {
        guard let claude = ClaudeCode.find(settings) else { return .notInstalled }
        _ = await LineProcess.capture(claude, ["auth", "login"], timeout: nil)
        return await state(settings)
    }

    static let notInstalled = ConnectionFailure("Claude Code is not installed. Get it at claude.com/claude-code, or name where it is in Settings ▸ AI.")
}

/// `claude` running: its standard input held open for what is sent to it until it is closed, its standard output as
/// lines, and its standard error kept for when it ends without a result. A write to a `claude` that has already ended
/// is dropped, not a signal that ends the app.
final class LineProcess: @unchecked Sendable {
    private let process = Process()
    private let output = Pipe()
    private let errors = Pipe()
    private let input = Pipe()
    private let lock = NSLock()
    private var errorText = Data()
    /// Guards standard input apart from standard error, so a write that waits on a full pipe holds up nothing else.
    private let inputLock = NSLock()
    private var inputOpen = true

    init(_ executable: URL, _ arguments: [String], directory: URL) throws {
        // A pipe whose reader has gone would otherwise end the app with SIGPIPE; ignored, a write fails instead.
        signal(SIGPIPE, SIG_IGN)
        process.executableURL = executable
        process.arguments = arguments
        process.currentDirectoryURL = directory
        process.environment = ClaudeCode.environment(ProcessInfo.processInfo.environment)
        process.standardInput = input
        process.standardOutput = output
        process.standardError = errors
        errors.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard let self else { return }
            self.lock.lock()
            self.errorText.append(data)
            self.lock.unlock()
        }
        do { try process.run() } catch { throw ConnectionFailure("Claude Code did not start: \(error.localizedDescription)") }
    }

    var lines: AsyncLineSequence<FileHandle.AsyncBytes> { output.fileHandleForReading.bytes.lines }

    /// Writes one line to standard input, unless it has been closed.
    func send(_ line: String) {
        inputLock.lock()
        defer { inputLock.unlock() }
        guard inputOpen else { return }
        try? input.fileHandleForWriting.write(contentsOf: Data((line + "\n").utf8))
    }

    /// Closes standard input, once.
    func closeInput() {
        inputLock.lock()
        defer { inputLock.unlock() }
        guard inputOpen else { return }
        inputOpen = false
        try? input.fileHandleForWriting.close()
    }

    func stop() {
        if process.isRunning { process.terminate() }
    }

    /// Waits for it to end, once its output has, and gives its status.
    func wait() -> Int32 {
        process.waitUntilExit()
        errors.fileHandleForReading.readabilityHandler = nil
        return process.terminationStatus
    }

    /// The failure of a run that ended with no result line: the last of what it wrote to standard error.
    func ended(_ status: Int32) -> String {
        lock.lock()
        let text = String(decoding: errorText, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        lock.unlock()
        let last = text.split(separator: "\n").suffix(3).joined(separator: "\n")
        return last.isEmpty ? "Claude Code stopped without answering (exit \(status))." : last
    }

    /// A short command's standard output, or none when it does not end within `timeout` seconds, or does not start.
    static func capture(_ executable: URL, _ arguments: [String], timeout: TimeInterval?) async -> Data? {
        await withCheckedContinuation { continuation in
            DispatchQueue.global().async {
                let process = Process()
                process.executableURL = executable
                process.arguments = arguments
                process.environment = ClaudeCode.environment(ProcessInfo.processInfo.environment)
                process.standardInput = FileHandle.nullDevice
                process.standardError = FileHandle.nullDevice
                let output = Pipe()
                process.standardOutput = output
                let timedOut = Flag()
                do { try process.run() } catch {
                    continuation.resume(returning: nil)
                    return
                }
                if let timeout {
                    DispatchQueue.global().asyncAfter(deadline: .now() + timeout) {
                        if process.isRunning {
                            timedOut.set()
                            process.terminate()
                        }
                    }
                }
                let data = output.fileHandleForReading.readDataToEndOfFile()
                process.waitUntilExit()
                continuation.resume(returning: timedOut.isSet ? nil : data)
            }
        }
    }
}

/// A flag one thread sets and another reads.
private final class Flag: @unchecked Sendable {
    private let lock = NSLock()
    private var value = false
    func set() { lock.lock(); value = true; lock.unlock() }
    var isSet: Bool { lock.lock(); defer { lock.unlock() }; return value }
}
