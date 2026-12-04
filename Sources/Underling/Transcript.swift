// Underling's transcript: what was asked and what came back, as turns of blocks with their times and tokens.
//
// Underling is a foundational framework for making apps, with support for AI interactions, UI components and more. It
// depends on nothing but Foundation and AppKit. Its transcript is Tug's, rebuilt in AppKit, and a host app meets it here,
// with its own connection reporting into this model.
import Foundation

/// A conversation: its turns, oldest first.
public struct Transcript: Codable, Equatable, Sendable {
    public var turns: [Turn]

    public init(turns: [Turn] = []) {
        self.turns = turns
    }

    /// The turn still running, if the last one is.
    public var running: Turn? {
        guard let last = turns.last, last.isRunning else { return nil }
        return last
    }

    /// Starts a turn for a prompt just sent. The choices an earlier reply still offers are retired, so only the last
    /// reply's can be pressed.
    public mutating func begin(_ prompt: String, attachments: [Attachment] = [], at sent: Date = Date()) {
        for turn in turns.indices { turns[turn].retireChoices() }
        turns.append(Turn(prompt: prompt, attachments: attachments, sent: sent))
    }

    /// What the connection reported, taken into the turn running; nothing once it has ended.
    public mutating func apply(_ event: TurnEvent) {
        guard let last = turns.indices.last, turns[last].isRunning else { return }
        turns[last].apply(event)
    }

    /// Ends the turn running.
    public mutating func finish(_ outcome: Outcome, at end: Date = Date()) {
        guard let last = turns.indices.last, turns[last].isRunning else { return }
        turns[last].finish(outcome, at: end)
    }
}

/// One prompt and its reply.
public struct Turn: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    /// What the user sent, as they typed it.
    public var prompt: String
    /// The files the user attached to the prompt, in the order they were attached.
    public var attachments: [Attachment]
    /// When the user sent it.
    public var sent: Date
    /// The reply, as blocks in the order they arrived.
    public var blocks: [Block]
    /// When the reply began: the send, unless the connection says otherwise.
    public var start: Date
    /// When the turn ended; nil while it runs.
    public var end: Date?
    /// The tokens the turn's requests took in and gave out, summed; nil when the connection reports none.
    public var tokens: Int?
    /// How much of the model's window the conversation fills after the turn's last request; nil when unknown.
    public var context: Int?
    /// The model's window, when the connection says what it is.
    public var window: Int?
    /// How the turn ended; nil while it runs.
    public var outcome: Outcome?
    /// The model that answered, as the connection names it ("claude-opus-5-5"); nil when it names none.
    public var model: String?

    public init(id: UUID = UUID(), prompt: String, attachments: [Attachment] = [], sent: Date, blocks: [Block] = [],
                start: Date? = nil, end: Date? = nil, tokens: Int? = nil, context: Int? = nil, window: Int? = nil,
                outcome: Outcome? = nil, model: String? = nil) {
        self.id = id
        self.prompt = prompt
        self.attachments = attachments
        self.sent = sent
        self.blocks = blocks
        self.start = start ?? sent
        self.end = end
        self.tokens = tokens
        self.context = context
        self.window = window
        self.outcome = outcome
        self.model = model
    }

    public var isRunning: Bool { outcome == nil }

    private enum CodingKeys: String, CodingKey {
        case id, prompt, attachments, sent, blocks, start, end, tokens, context, window, outcome, model
    }

    /// A turn kept before attachments were is read with none.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        prompt = try c.decode(String.self, forKey: .prompt)
        attachments = try c.decodeIfPresent([Attachment].self, forKey: .attachments) ?? []
        sent = try c.decode(Date.self, forKey: .sent)
        blocks = try c.decode([Block].self, forKey: .blocks)
        start = try c.decode(Date.self, forKey: .start)
        end = try c.decodeIfPresent(Date.self, forKey: .end)
        tokens = try c.decodeIfPresent(Int.self, forKey: .tokens)
        context = try c.decodeIfPresent(Int.self, forKey: .context)
        window = try c.decodeIfPresent(Int.self, forKey: .window)
        outcome = try c.decodeIfPresent(Outcome.self, forKey: .outcome)
        model = try c.decodeIfPresent(String.self, forKey: .model)
    }

    /// Whether a tool call of the turn running waits on the user's answer before it runs. Choices offered under a
    /// reply are not waited on.
    public var isAsking: Bool {
        isRunning && blocks.contains { block in
            if case .tool(let call) = block.kind, let ask = call.ask { return ask.kind != .choices } else { return false }
        }
    }

    /// Takes away the choices its calls still offer.
    mutating func retireChoices() {
        for index in blocks.indices {
            if case .tool(var call) = blocks[index].kind, call.ask?.kind == .choices {
                call.ask = nil
                blocks[index].kind = .tool(call)
            }
        }
    }

    /// How long the turn ran, or has run so far at `now`.
    public func duration(at now: Date = Date()) -> TimeInterval {
        max(0, (end ?? now).timeIntervalSince(start))
    }

    /// The reply's words: every text block joined, without thinking or tool calls.
    public var replyText: String {
        blocks.compactMap { block -> String? in
            if case .text(let text) = block.kind { return text } else { return nil }
        }.joined(separator: "\n\n")
    }

    // MARK: What a connection reports

    /// Adds streamed words to the reply: onto its last block when that is text, else as a new text block.
    public mutating func appendText(_ text: String) {
        guard !text.isEmpty else { return }
        if let last = blocks.indices.last, case .text(let words) = blocks[last].kind {
            blocks[last].kind = .text(words + text)
        } else {
            blocks.append(Block(kind: .text(text)))
        }
    }

    /// Adds streamed thinking: onto its last block when that is thinking, else as a new thinking block.
    public mutating func appendThinking(_ text: String) {
        if let last = blocks.indices.last, case .thinking(let words) = blocks[last].kind {
            blocks[last].kind = .thinking(words + text)
        } else {
            blocks.append(Block(kind: .thinking(text)))
        }
    }

    /// Starts a tool call, running.
    public mutating func startTool(_ call: ToolCall) {
        blocks.append(Block(kind: .tool(call)))
    }

    /// Changes the tool call with this id, if the reply has one.
    public mutating func updateTool(id: String, _ change: (inout ToolCall) -> Void) {
        for index in blocks.indices.reversed() {
            if case .tool(var call) = blocks[index].kind, call.id == id {
                change(&call)
                blocks[index].kind = .tool(call)
                return
            }
        }
    }

    /// Gives a tool call its result and its end state.
    public mutating func finishTool(id: String, result: String?, failed: Bool = false) {
        updateTool(id: id) { call in
            call.result = result
            call.state = failed ? .failed : .done
        }
    }

    /// Takes in one thing the connection reported.
    public mutating func apply(_ event: TurnEvent) {
        switch event {
        case .model(let name):
            model = name
        case .thinking(let text):
            appendThinking(text)
        case .text(let text):
            appendText(text)
        case .toolStarted(let id, let name):
            let known = blocks.contains { block in
                if case .tool(let call) = block.kind { return call.id == id } else { return false }
            }
            if !known { startTool(ToolCall(id: id, name: name)) }
        case .toolInput(let id, let input, let target):
            updateTool(id: id) { call in
                call.input = input
                call.target = target
            }
        case .toolFinished(let id, let result, let failed):
            finishTool(id: id, result: result, failed: failed)
        case .toolPresented(let id, let presentation):
            updateTool(id: id) { $0.presentation = presentation }
        case .toolAsked(let id, let ask):
            updateTool(id: id) { $0.ask = ask }
        case .usage(let usage):
            tokens = (tokens ?? 0) + usage.total
            context = usage.total
        case .window(let size):
            window = size
        case .compacted(let before, let after):
            if let after { context = after }
            blocks.append(Block(kind: .compaction(before: before, after: after)))
        }
    }

    /// Ends the turn. A tool call still running ends with it, failed unless the turn finished, and no approval is asked
    /// any longer; the choices a call offers stay, whatever the outcome, until the next turn begins.
    public mutating func finish(_ outcome: Outcome, at end: Date, tokens: Int? = nil) {
        self.outcome = outcome
        self.end = end
        if let tokens { self.tokens = tokens }
        for index in blocks.indices {
            if case .tool(var call) = blocks[index].kind, call.state == .running || call.ask != nil {
                if call.state == .running { call.state = outcome == .finished ? .done : .failed }
                if call.ask?.kind != .choices { call.ask = nil }
                blocks[index].kind = .tool(call)
            }
        }
    }
}

/// A file the user attached to a prompt: what kind of file it is, the name it goes by, and where it is. Which kinds a
/// host takes, and what sending one does, are the host's.
public struct Attachment: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var kind: Kind
    /// The name it goes by: the file's own, as a rule.
    public var name: String
    /// The file's path.
    public var path: String

    public init(id: UUID = UUID(), kind: Kind, name: String, path: String) {
        self.id = id
        self.kind = kind
        self.name = name
        self.path = path
    }

    /// An attachment for the file at `url`, named by its file name.
    public init(kind: Kind, url: URL) {
        self.init(kind: kind, name: url.lastPathComponent, path: url.path)
    }

    public var url: URL { URL(fileURLWithPath: path) }

    public enum Kind: String, Codable, Equatable, Sendable, CaseIterable {
        /// Words: plain text or markdown.
        case text
        /// Sound: a recording, or the sound of a movie.
        case audio
        case image
        /// Anything else.
        case file
    }
}

/// One thing a connection reports while a turn runs. Text and thinking arrive in pieces, each added to what came
/// before it; a tool call is started by its id, then given its input once that is whole, then its result.
public enum TurnEvent: Equatable, Sendable {
    /// The model answering, by its id.
    case model(String)
    case thinking(String)
    case text(String)
    case toolStarted(id: String, name: String)
    case toolInput(id: String, input: String, target: String)
    case toolFinished(id: String, result: String?, failed: Bool)
    /// How the host wants a tool call shown: its name in the host's words, its result word, its body.
    case toolPresented(id: String, ToolPresentation)
    /// The host asks the user whether the call may run, or no longer asks (nil).
    case toolAsked(id: String, ToolAsk?)
    /// What one request of the turn took in and gave out.
    case usage(Usage)
    /// The size of the model's window.
    case window(Int)
    /// The conversation was compacted: the model goes on from a summary. The context before it and after it, where
    /// the connection says; the count after is what the conversation now fills.
    case compacted(before: Int?, after: Int?)
}

/// The tokens of one request: what it was sent, as new input, as input written to the cache and as input read
/// from it, and what it gave out. All four are counted against the window.
public struct Usage: Codable, Equatable, Sendable {
    public var input: Int
    public var cacheWrite: Int
    public var cacheRead: Int
    public var output: Int

    public init(input: Int = 0, cacheWrite: Int = 0, cacheRead: Int = 0, output: Int = 0) {
        self.input = input
        self.cacheWrite = cacheWrite
        self.cacheRead = cacheRead
        self.output = output
    }

    public var total: Int { input + cacheWrite + cacheRead + output }
}

/// How a turn ended.
public enum Outcome: Codable, Equatable, Sendable {
    case finished
    /// It failed, with the words that say why.
    case failed(String)
    /// The user stopped it.
    case stopped
}

/// One piece of a reply.
public struct Block: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var kind: Kind

    public init(id: UUID = UUID(), kind: Kind) {
        self.id = id
        self.kind = kind
    }

    public enum Kind: Codable, Equatable, Sendable {
        /// Words to the user, as markdown.
        case text(String)
        /// The model's thinking.
        case thinking(String)
        /// A tool the model called.
        case tool(ToolCall)
        /// Where the conversation was compacted: the model went on from a summary. The context before and after, where
        /// the connection says them. The turns above it stay in the transcript; only the model stopped seeing them.
        case compaction(before: Int?, after: Int?)
    }
}

/// A tool the model called, with what it was given and what it gave back.
public struct ToolCall: Codable, Equatable, Identifiable, Sendable {
    /// The connection's id for the call, which its result is matched by.
    public var id: String
    /// The tool's name ("Edit").
    public var name: String
    /// What it acts on, short ("scene.liven"); empty when nothing is worth naming.
    public var target: String
    /// What it was given, as the connection sent it (JSON text, as a rule).
    public var input: String
    /// What it gave back; nil until it has.
    public var result: String?
    public var state: State
    /// How the host shows the call; nil shows it by its own name, with its input and result as text.
    public var presentation: ToolPresentation?
    /// What the user is asked about the call while it waits on their answer; nil when nothing is asked.
    public var ask: ToolAsk?

    public init(id: String, name: String, target: String = "", input: String = "", result: String? = nil,
                state: State = .running, presentation: ToolPresentation? = nil, ask: ToolAsk? = nil) {
        self.id = id
        self.name = name
        self.target = target
        self.input = input
        self.result = result
        self.state = state
        self.presentation = presentation
        self.ask = ask
    }

    public enum State: String, Codable, Equatable, Sendable {
        case running, done, failed
    }
}

/// What a host attaches to a tool call to say how it is shown. Underling draws the header and the fold; the host says
/// what the call is called, what its result word is, and which body it opens to.
public struct ToolPresentation: Codable, Equatable, Sendable {
    /// The call's name in the host's words ("Edit scene"); nil keeps the tool's own.
    public var title: String?
    /// What it acts on; nil keeps the call's own target.
    public var target: String?
    /// The short word the header shows once the call has ended ("passed", "3 problems"); nil lets Underling choose.
    public var result: String?
    /// What the call opens to; nil shows its input and result as text.
    public var body: ToolBody?
    /// The tone its dot and result word take in place of the state's; nil keeps the state's. A call refused by a
    /// permission is `caution`: a decision made about it, not an error in the tool.
    public var tone: ToolTone?

    public init(title: String? = nil, target: String? = nil, result: String? = nil, body: ToolBody? = nil, tone: ToolTone? = nil) {
        self.title = title
        self.target = target
        self.result = result
        self.body = body
        self.tone = tone
    }
}

/// What a host asks the user about a tool call: before it runs, what the call would do, in full, and the answers the
/// user may give, each a button under it, the default answer the one Return gives and the cancel answer Escape's; or,
/// as `choices`, a question with what to do next, each button with what it does, which stays under the reply after its
/// turn ends and is not waited on.
public struct ToolAsk: Codable, Equatable, Sendable {
    /// What kind of ask it is, where it is not an approval.
    public enum Kind: String, Codable, Equatable, Sendable { case choices }

    /// The words the call's header ends on while it waits ("needs your approval").
    public var word: String
    /// What the call would do, in full: the command, or the path. For choices, the question.
    public var detail: String
    public var choices: [ToolChoice]
    /// Nil for an approval asked before a call runs.
    public var kind: Kind?

    public init(word: String, detail: String, choices: [ToolChoice], kind: Kind? = nil) {
        self.word = word
        self.detail = detail
        self.choices = choices
        self.kind = kind
    }

    /// The answer Return gives.
    public var defaultChoice: ToolChoice? { choices.first { $0.role == .default } }
    /// The answer Escape gives.
    public var cancelChoice: ToolChoice? { choices.first { $0.role == .cancel } }
}

/// One answer to an ask: what the host knows it by, its button's title, and whether a key gives it.
public struct ToolChoice: Codable, Equatable, Sendable {
    public enum Role: String, Codable, Equatable, Sendable { case `default`, cancel, other }

    public var id: String
    public var title: String
    public var role: Role
    /// What choosing it does, said beside its button; nil for an answer its title says whole.
    public var detail: String?

    public init(id: String, title: String, role: Role = .other, detail: String? = nil) {
        self.id = id
        self.title = title
        self.role = role
        self.detail = detail
    }
}

/// A tone a host may give a tool call in place of its state's.
public enum ToolTone: String, Codable, Equatable, Sendable {
    /// Allowed to stand, but not done: a call the permissions refused.
    case caution
}

/// What a tool call opens to.
public enum ToolBody: Codable, Equatable, Sendable {
    /// Nothing: the call is its header alone.
    case none
    /// Monospaced text: a command and its output.
    case text(String)
    /// The lines removed and added between two texts.
    case diff(old: String, new: String)
    /// A picture, from the file at this path.
    case image(path: String)
}
