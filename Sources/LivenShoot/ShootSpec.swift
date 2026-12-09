import Foundation

/// A time in a shoot file: seconds, a beat of the movie, or a beat with a signed offset (`"snap"`, `"snap+0.3"`,
/// `"snap-0.25"`).
public enum ShootTime: Equatable {
    case seconds(Double)
    case beat(name: String, offset: Double)

    /// A time written as a number or a string, or nil where it is neither. A string that is a beat's whole name is that
    /// beat, so a beat whose name holds a `-` is still found; otherwise the string is split at its last `+` or `-`
    /// followed by a number.
    public static func parse(_ value: Any, beats: [String: Double]? = nil) -> ShootTime? {
        if let number = ShootSpec.number(value) { return .seconds(number) }
        guard let text = value as? String else { return nil }
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        if beats?[trimmed] != nil { return .beat(name: trimmed, offset: 0) }
        if let sign = trimmed.lastIndex(where: { $0 == "+" || $0 == "-" }), sign != trimmed.startIndex {
            let name = trimmed[..<sign].trimmingCharacters(in: .whitespaces)
            let amount = trimmed[trimmed.index(after: sign)...].trimmingCharacters(in: .whitespaces)
            if !name.isEmpty, let offset = Double(amount), offset.isFinite, offset >= 0 {
                return .beat(name: name, offset: trimmed[sign] == "-" ? -offset : offset)
            }
        }
        return .beat(name: trimmed, offset: 0)
    }

    /// The time in the movie's seconds, or nil for a beat the table lacks.
    public func resolve(beats: [String: Double]) -> Double? {
        switch self {
        case .seconds(let seconds): return seconds
        case .beat(let name, let offset): return beats[name].map { $0 + offset }
        }
    }
}

/// A shoot file read: what to launch, how to stage it, what to measure and what to perform when.
///
/// The command reads the file's TOML and resolves its movie's beats; this reads only the values that gives it, so the
/// module needs nothing of the movie language. Every time is held in perform seconds, the movie's time less `from`.
public struct ShootSpec {
    /// One thing wrong with a shoot file: where it is (`act[3].at`, `subject.env`) and what is wrong.
    public struct Problem: Equatable, CustomStringConvertible {
        public let `where`: String
        public let what: String

        public init(_ where: String, _ what: String) {
            self.where = `where`
            self.what = what
        }

        public var description: String { "\(self.where): \(what)" }
    }

    public struct SubjectSpec {
        /// How Liven talks to the subject: over the socket a cooperating app opens, or through Accessibility for an app
        /// that knows nothing of Liven.
        public enum Adapter: String, Equatable, Sendable {
            case cooperative
            case system
        }

        public var adapter: Adapter
        public var launch: SubjectLaunch
        /// For a system subject, whether it is an app already running, driven where it stands rather than launched.
        public var running: Bool
        /// The window's content size in points.
        public var size: [Double]
        public var launchTimeout: Double
        public var settleTimeout: Double
    }

    public struct Setup {
        /// The program and its arguments, the program made whole against the shoot file's folder.
        public var command: [String]
        public var timeout: Double
        /// The caller's `TUG…` variables the program is given all the same; every other `TUG…` variable is left out.
        public var pass: [String] = []
    }

    public struct Anchor: Equatable {
        public var name: String
        /// The subject's own anchor string; a system subject's is its query as `AnchorQuery.anchor` writes it.
        public var anchor: String
        /// A system subject's Accessibility query.
        public var query: AnchorQuery?
    }

    public struct Act {
        /// When it is sent, in perform seconds.
        public var at: Double
        /// The time as the file wrote it.
        public var time: String
        /// The verb it sends, or nil for an act that only records a mark.
        public var verb: String?
        /// The verb's fields, everything beside `at`, `verb` and `mark`.
        public var fields: [String: Any]
        public var mark: String?
    }

    /// What the shoot films of its perform phase, through Liven's agent: the subject's application or its one window,
    /// the frames alone or a movie of them too, and whether the cursor and a lone window's shadow are in the picture.
    public struct Pictures: Equatable {
        public var filter: RecorderSettings.Filter
        /// The movie's format, by `MovieFormat`'s names; nil keeps the frames alone.
        public var movie: String?
        /// The movie's frames a second.
        public var fps: Double
        public var cursor: Bool
        public var shadow: Bool

        public init(filter: RecorderSettings.Filter = .application, movie: String? = nil, fps: Double = 30,
                    cursor: Bool = false, shadow: Bool = false) {
            self.filter = filter
            self.movie = movie
            self.fps = fps
            self.cursor = cursor
            self.shadow = shadow
        }
    }

    public static let defaultLaunchTimeout: Double = 60
    public static let defaultSettleTimeout: Double = 30
    public static let defaultSetupTimeout: Double = 300
    /// The kinds of the core verb `act`.
    public static let actKinds = ["key", "type", "click", "drag", "menu"]
    /// The movie formats a shoot's pictures may be written as, by `MovieFormat`'s names.
    public static let movieFormats = ["prores", "h264", "hevc"]
    /// The core verbs an act may send: every core verb but `hello` and `quit`.
    public static let coreVerbs = ["window.get", "window.setContentSize", "locate", "act", "wait"]

    public var file: URL
    public var movie: URL?
    /// The movie time the perform phase starts at.
    public var from: Double
    public var subject: SubjectSpec
    public var setup: Setup?
    /// The anchors, sorted by name.
    public var anchors: [Anchor]
    /// The acts in time order, stable among acts at one time.
    public var acts: [Act]
    /// When perform ends, in perform seconds.
    public var end: Double
    /// What perform is filmed as, nil for a shoot that keeps no pictures (`pictures = false`).
    public var pictures: Pictures?
    /// Whether the shoot runs in the background, without the front of the screen: refused for a system subject, which
    /// holds the screen, and at launch for a subject that does not declare `background`.
    public var background = false

    /// The longest a whole shoot may run before every timeout of its own has run out, in seconds: launch, setup,
    /// settling and perform.
    public var longest: Double {
        subject.launchTimeout + (setup?.timeout ?? 0) + subject.settleTimeout + end
    }

    /// Every `<app>.<verb>` the acts name, in the order first named.
    public var appVerbs: [String] {
        var seen: [String] = []
        for verb in acts.compactMap(\.verb) where !Self.coreVerbs.contains(verb) && !seen.contains(verb) {
            seen.append(verb)
        }
        return seen
    }

    /// A JSON or TOML number, which may come as an `Int` or a `Double`; never `true` or `false`.
    public static func number(_ value: Any?) -> Double? {
        guard let value else { return nil }
        if value is Bool { return CoreAnswers.numeric(value)?.doubleValue }
        if let int = value as? Int { return Double(int) }
        if let double = value as? Double { return double.isFinite ? double : nil }
        return CoreAnswers.numeric(value)?.doubleValue
    }

    /// Reads a shoot file's values, collecting every problem rather than stopping at the first. `beats` is the movie's
    /// resolved beats, nil when the file names no `movie`. The spec is nil whenever there is a problem.
    public static func read(_ values: [String: Any], file: URL, beats: [String: Double]?) -> (ShootSpec?, [Problem]) {
        var reader = Reader(file: file, beats: beats)
        let spec = reader.read(values)
        return (reader.problems.isEmpty ? spec : nil, reader.problems)
    }
}

private struct Reader {
    let file: URL
    let beats: [String: Double]?
    var problems: [ShootSpec.Problem] = []

    var folder: URL { file.deletingLastPathComponent() }

    init(file: URL, beats: [String: Double]?) {
        self.file = file
        self.beats = beats
    }

    mutating func problem(_ place: String, _ what: String) { problems.append(.init(place, what)) }

    mutating func only(_ table: [String: Any], _ keys: Set<String>, at place: String) {
        for key in table.keys.sorted() where !keys.contains(key) {
            problem(place.isEmpty ? key : "\(place).\(key)", "is not a key a shoot file has here")
        }
    }

    mutating func table(_ value: Any?, at place: String) -> [String: Any]? {
        guard let value else { return nil }
        guard let table = value as? [String: Any] else {
            problem(place, "should be a table")
            return nil
        }
        return table
    }

    mutating func string(_ value: Any?, at place: String) -> String? {
        guard let value else { return nil }
        guard let string = value as? String, !string.isEmpty else {
            problem(place, "should be a string that is not empty")
            return nil
        }
        return string
    }

    mutating func strings(_ value: Any?, at place: String) -> [String]? {
        guard let value else { return nil }
        guard let strings = value as? [String] else {
            problem(place, "should be a list of strings")
            return nil
        }
        return strings
    }

    mutating func positive(_ value: Any?, at place: String, default fallback: Double) -> Double {
        guard let value else { return fallback }
        guard let number = ShootSpec.number(value), number > 0 else {
            problem(place, "should be a number of seconds above 0")
            return fallback
        }
        return number
    }

    /// A time in the movie's seconds.
    mutating func time(_ value: Any, at place: String) -> Double? {
        guard let time = ShootTime.parse(value, beats: beats) else {
            problem(place, "should be seconds, a beat, or a beat with an offset like \"snap+0.25\"")
            return nil
        }
        switch time {
        case .seconds(let seconds):
            guard seconds >= 0 else {
                problem(place, "should be 0 or later")
                return nil
            }
            return seconds
        case .beat(let name, _):
            guard let beats else {
                problem(place, "names the beat \"\(name)\", but the shoot names no movie")
                return nil
            }
            guard let resolved = time.resolve(beats: beats) else {
                problem(place, "names the beat \"\(name)\", which the movie does not have")
                return nil
            }
            return resolved
        }
    }

    /// A program the shoot runs, made whole against the shoot file's folder and checked to be one.
    mutating func command(_ value: Any?, at place: String) -> [String]? {
        guard let words = strings(value, at: place) else { return nil }
        guard let first = words.first, !first.isEmpty else {
            problem(place, "should name a program")
            return nil
        }
        let program = first.hasPrefix("/") ? URL(fileURLWithPath: first)
            : folder.appendingPathComponent(first).standardizedFileURL
        guard FileManager.default.isExecutableFile(atPath: program.path) else {
            problem(place, "names \(program.path), which is not a program")
            return nil
        }
        return [program.path] + words.dropFirst()
    }

    mutating func read(_ values: [String: Any]) -> ShootSpec? {
        only(values, ["movie", "from", "end", "subject", "setup", "anchors", "act", "pictures", "background"], at: "")

        var movie: URL?
        if let path = string(values["movie"], at: "movie") {
            movie = path.hasPrefix("/") ? URL(fileURLWithPath: path) : folder.appendingPathComponent(path).standardizedFileURL
        }
        let from = values["from"].flatMap { time($0, at: "from") } ?? 0

        let subject = readSubject(values["subject"])
        let setup = readSetup(values["setup"])
        // As the file says it, so a subject refused for another key still has its anchors and acts read as its own.
        let system = ((values["subject"] as? [String: Any])?["adapter"] as? String) == ShootSpec.SubjectSpec.Adapter.system.rawValue
        let anchors = readAnchors(values["anchors"], system: system)
        let acts = readActs(values["act"], from: from, system: system, anchors: anchors, size: subject?.size)
        let pictures = readPictures(values["pictures"])
        var background = false
        if let given = values["background"] {
            if let on = given as? Bool {
                background = on
                if on, system {
                    problem("background", "a system subject holds the front of the screen while it performs, so its "
                        + "shoot cannot run in the background")
                }
            } else {
                problem("background", "should be true or false")
            }
        }

        var end = acts.last?.at ?? 0
        if let written = values["end"], let movieEnd = time(written, at: "end") {
            if movieEnd < from {
                problem("end", "is before `from`")
            } else if let last = acts.last, movieEnd - from < last.at {
                problem("end", "is before the last act, at \(text(of: last.time)): perform would end before it is sent")
            } else {
                end = movieEnd - from
            }
        }
        guard let subject else { return nil }
        return ShootSpec(file: file, movie: movie, from: from, subject: subject, setup: setup, anchors: anchors,
                         acts: acts, end: end, pictures: pictures, background: background)
    }

    /// `pictures`: absent or `true` films with every default, `false` films nothing, and a table says how.
    mutating func readPictures(_ value: Any?) -> ShootSpec.Pictures? {
        guard let value else { return ShootSpec.Pictures() }
        if let on = value as? Bool { return on ? ShootSpec.Pictures() : nil }
        guard let table = table(value, at: "pictures") else { return nil }
        only(table, ["filter", "movie", "fps", "cursor", "shadow"], at: "pictures")
        var pictures = ShootSpec.Pictures()
        if let name = string(table["filter"], at: "pictures.filter") {
            if let filter = RecorderSettings.Filter(rawValue: name) {
                pictures.filter = filter
            } else {
                problem("pictures.filter", "should be \"application\" or \"window\"")
            }
        }
        if let movie = string(table["movie"], at: "pictures.movie") {
            if ShootSpec.movieFormats.contains(movie) {
                pictures.movie = movie
            } else {
                problem("pictures.movie", "should be one of \(ShootSpec.movieFormats.joined(separator: ", "))")
            }
        }
        if let fps = table["fps"] {
            if let number = ShootSpec.number(fps), number > 0 {
                pictures.fps = number
            } else {
                problem("pictures.fps", "should be a rate above 0")
            }
        }
        for key in ["cursor", "shadow"] {
            guard let given = table[key] else { continue }
            guard let on = given as? Bool else {
                problem("pictures.\(key)", "should be true or false")
                continue
            }
            if key == "cursor" { pictures.cursor = on } else { pictures.shadow = on }
        }
        return pictures
    }

    mutating func readSubject(_ value: Any?) -> ShootSpec.SubjectSpec? {
        guard let value else {
            problem("subject", "is missing: a shoot names the app or command it launches")
            return nil
        }
        guard let table = table(value, at: "subject") else { return nil }
        only(table, ["adapter", "app", "command", "args", "env", "documents", "running", "size", "launch_timeout",
                     "settle_timeout"], at: "subject")

        var adapter = ShootSpec.SubjectSpec.Adapter.cooperative
        if let name = string(table["adapter"], at: "subject.adapter") {
            if let named = ShootSpec.SubjectSpec.Adapter(rawValue: name) {
                adapter = named
            } else {
                problem("subject.adapter", "should be \"cooperative\" or \"system\"")
            }
        }
        let system = adapter == .system

        var kind: SubjectLaunch.Kind?
        switch (table["app"], table["command"]) {
        case (nil, nil):
            problem("subject", system ? "names no `app`: a system subject is an app, by its bundle id or its path"
                : "names neither an `app` nor a `command`")
        case (.some, .some):
            problem("subject", "names both an `app` and a `command`; a shoot launches one")
        case (.some(let app), nil):
            if let app = string(app, at: "subject.app") { kind = .app(app) }
        case (nil, .some(let command)):
            if system {
                problem("subject.command", "is not a system subject's: it is an app LaunchServices opens, named by `app`")
            } else if let command = self.command(command, at: "subject.command") {
                kind = .command(command)
            }
        }

        let args = strings(table["args"], at: "subject.args") ?? []
        var env: [String: String] = [:]
        if let given = self.table(table["env"], at: "subject.env") {
            for (key, value) in given {
                guard let string = value as? String else {
                    problem("subject.env.\(key)", "should be a string")
                    continue
                }
                env[key] = string
            }
        }
        if !system, !env.values.contains(where: { $0.contains("{socket}") }) {
            problem("subject.env", "never says {socket}, so the subject would not learn where to listen")
        }

        var documents: [URL] = []
        if let written = strings(table["documents"], at: "subject.documents") {
            if !system {
                problem("subject.documents", "is a system subject's: a cooperating app is staged by its setup program")
            }
            for (index, path) in written.enumerated() {
                let url = path.hasPrefix("/") ? URL(fileURLWithPath: path) : folder.appendingPathComponent(path).standardizedFileURL
                if FileManager.default.fileExists(atPath: url.path) {
                    documents.append(url)
                } else {
                    problem("subject.documents[\(index)]", "names \(url.path), which is not there")
                }
            }
        }

        var running = false
        if let given = table["running"] {
            if let on = given as? Bool {
                running = on
            } else {
                problem("subject.running", "should be true or false")
            }
            if !system {
                problem("subject.running", "is a system subject's: Liven launches its own instance of a cooperating app")
            } else if running {
                for key in ["args", "env", "documents"] where table[key] != nil {
                    problem("subject.\(key)", "launches nothing: the subject is an app already running")
                }
                if case .app(let named)? = kind, named.contains("/") || named.hasSuffix(".app") {
                    problem("subject.app", "should be a bundle id: an app already running is found by its bundle id")
                }
            }
        }

        var size: [Double]?
        if let written = table["size"] {
            if let list = written as? [Any], list.count == 2, let numbers = Optional(list.compactMap { ShootSpec.number($0) }),
               numbers.count == 2, numbers.allSatisfy({ $0 > 0 }) {
                size = numbers
            } else {
                problem("subject.size", "should be two numbers above 0, the window's content width and height in points")
            }
        } else {
            problem("subject.size", "is missing: the window's content width and height in points")
        }

        let launchTimeout = positive(table["launch_timeout"], at: "subject.launch_timeout",
                                     default: ShootSpec.defaultLaunchTimeout)
        let settleTimeout = positive(table["settle_timeout"], at: "subject.settle_timeout",
                                     default: ShootSpec.defaultSettleTimeout)
        guard let kind, let size else { return nil }
        return ShootSpec.SubjectSpec(adapter: adapter,
                                     launch: SubjectLaunch(kind: kind, args: args, env: env, documents: documents,
                                                           baseFolder: folder),
                                     running: running, size: size, launchTimeout: launchTimeout,
                                     settleTimeout: settleTimeout)
    }

    mutating func readSetup(_ value: Any?) -> ShootSpec.Setup? {
        guard let value, let table = table(value, at: "setup") else { return nil }
        only(table, ["command", "timeout", "pass"], at: "setup")
        let timeout = positive(table["timeout"], at: "setup.timeout", default: ShootSpec.defaultSetupTimeout)
        let pass = strings(table["pass"], at: "setup.pass") ?? []
        for name in pass where !ShootEnvironment.isTug(name) {
            problem("setup.pass", "names \(name), which the setup program is given anyway: `pass` names `TUG…` variables")
        }
        guard table["command"] != nil else {
            problem("setup.command", "is missing: the program that stages the subject")
            return nil
        }
        guard let command = command(table["command"], at: "setup.command") else { return nil }
        return ShootSpec.Setup(command: command, timeout: timeout, pass: pass)
    }

    /// `[anchors]`: a cooperating subject's are strings it defines, a system subject's Accessibility queries.
    mutating func readAnchors(_ value: Any?, system: Bool) -> [ShootSpec.Anchor] {
        guard let value, let table = table(value, at: "anchors") else { return [] }
        var anchors: [ShootSpec.Anchor] = []
        for name in table.keys.sorted() {
            let place = "anchors.\(name)"
            if system {
                guard let query = table[name] as? [String: Any] else {
                    problem(place, "should be a table, an Accessibility query with a `role`")
                    continue
                }
                let (read, found) = AnchorQuery.read(query)
                for (key, what) in found { problem("\(place).\(key)", what) }
                if let read { anchors.append(.init(name: name, anchor: read.anchor, query: read)) }
            } else if let anchor = string(table[name], at: place) {
                anchors.append(.init(name: name, anchor: anchor, query: nil))
            }
        }
        return anchors
    }

    mutating func readActs(_ value: Any?, from: Double, system: Bool, anchors: [ShootSpec.Anchor],
                           size: [Double]?) -> [ShootSpec.Act] {
        guard let value else { return [] }
        guard let list = value as? [[String: Any]] else {
            problem("act", "should be a list of [[act]] tables")
            return []
        }
        var acts: [ShootSpec.Act] = []
        var marks: Set<String> = []
        for (index, table) in list.enumerated() {
            let place = "act[\(index)]"
            guard let written = table["at"] else {
                problem("\(place).at", "is missing: when the act is sent")
                continue
            }
            let at = time(written, at: "\(place).at")
            let mark = string(table["mark"], at: "\(place).mark")
            if let mark {
                if marks.contains(mark) { problem("\(place).mark", "\"\(mark)\" is marked twice") }
                marks.insert(mark)
            }
            var fields = table
            fields["at"] = nil
            fields["mark"] = nil
            let writtenVerb = fields.removeValue(forKey: "verb")
            for key in ["id", "method"] where fields[key] != nil {
                problem("\(place).\(key)", "is the request's own, so an act may not have a field of that name")
                fields[key] = nil
            }
            var verb: String?
            if writtenVerb != nil || !fields.isEmpty || mark == nil {
                verb = writtenVerb.flatMap { string($0, at: "\(place).verb") } ?? (writtenVerb == nil ? "act" : nil)
            }
            if let named = verb {
                if named == "hello" || named == "quit" {
                    problem("\(place).verb", "\(named) is not a verb an act may send")
                } else if !ShootSpec.coreVerbs.contains(named) && !isAppVerb(named) {
                    problem("\(place).verb", "\(named) is neither a core verb nor an <app>.<verb>")
                } else if system, !ShootSpec.coreVerbs.contains(named) {
                    problem("\(place).verb", "\(named) is an app's own verb, which a system subject does not offer")
                }
                let kinds = system ? ShootSpec.actKinds + SystemSubject.actionKinds : ShootSpec.actKinds
                if named == "act" {
                    let kind = fields["kind"] as? String
                    if let kind, SystemSubject.actionKinds.contains(kind), !system {
                        problem("\(place).kind", "\"\(kind)\" is a system subject's, an Accessibility action")
                    } else if let kind, !kinds.contains(kind) {
                        problem("\(place).kind", "\"\(kind)\" is not one of \(kinds.joined(separator: ", "))")
                    } else if kind == nil {
                        problem("\(place).kind", "is missing: one of \(kinds.joined(separator: ", "))")
                    }
                }
                if system {
                    readSystemFields(named, &fields, at: place, anchors: anchors, size: size)
                } else if named == "act" {
                    readCoreActFields(fields, at: place)
                }
            }
            guard let at else { continue }
            if at < from {
                problem("\(place).at", "is before `from`, where the shoot's perform starts")
                continue
            }
            acts.append(.init(at: at - from, time: text(of: written), verb: verb, fields: fields, mark: mark))
        }
        // Stable: equal times keep the order they were written in.
        return acts.enumerated().sorted { ($0.element.at, $0.offset) < ($1.element.at, $1.offset) }.map(\.element)
    }

    /// The fields of a core `act` sent to a cooperating subject, each as the subject protocol states it: `key` (`key`,
    /// `modifiers`), `type` (`text`), `click` (`x`, `y`, `button`, `clickCount`), `drag` (`from`, `to`, `steps`,
    /// `stepDelayMs`) and `menu` (`identifier`). A field the protocol does not name is refused, as a misspelt one would
    /// otherwise reach the subject and be ignored there.
    mutating func readCoreActFields(_ fields: [String: Any], at place: String) {
        guard let kind = fields["kind"] as? String, ShootSpec.actKinds.contains(kind) else { return }
        func keys(_ allowed: Set<String>) { only(fields, allowed.union(["kind"]), at: place) }
        func text(_ key: String, _ what: String) {
            if (fields[key] as? String).map({ !$0.isEmpty }) != true { problem("\(place).\(key)", what) }
        }
        func number(_ key: String, required: Bool, _ what: String) {
            guard let given = fields[key] else {
                if required { problem("\(place).\(key)", what) }
                return
            }
            if ShootSpec.number(given) == nil { problem("\(place).\(key)", what) }
        }
        func point(_ key: String) {
            guard let table = fields[key] as? [String: Any], table.count == 2, ShootSpec.number(table["x"]) != nil,
                  ShootSpec.number(table["y"]) != nil else {
                problem("\(place).\(key)", "should be a point { x, y } in window points")
                return
            }
        }
        func atLeast(_ key: String, _ least: Double) {
            guard let given = fields[key] else { return }
            if ShootSpec.number(given).map({ $0 >= least && $0 == $0.rounded() }) != true {
                problem("\(place).\(key)", "should be a whole number, \(Int(least)) or more")
            }
        }
        switch kind {
        case "key":
            keys(["key", "modifiers"])
            text("key", "is missing: a character or a named key such as Escape")
            if let given = fields["modifiers"], (given as? [String]).flatMap({ SystemKeys.flags($0) }) == nil {
                problem("\(place).modifiers", "should be a list of cmd, shift, alt and ctrl")
            }
        case "type":
            keys(["text"])
            text("text", "is missing: the text typed")
        case "click":
            keys(["x", "y", "button", "clickCount"])
            number("x", required: true, "should be a number of window points")
            number("y", required: true, "should be a number of window points")
            if let button = fields["button"], !["left", "right"].contains(button as? String ?? "") {
                problem("\(place).button", "should be \"left\" or \"right\"")
            }
            atLeast("clickCount", 1)
        case "drag":
            keys(["from", "to", "steps", "stepDelayMs"])
            point("from")
            point("to")
            atLeast("steps", 1)
            if let given = fields["stepDelayMs"], ShootSpec.number(given).map({ $0 >= 0 }) != true {
                problem("\(place).stepDelayMs", "should be 0 or more")
            }
        case "menu":
            keys(["identifier"])
            text("identifier", "is missing: the menu item's identifier")
        default:
            break
        }
    }

    /// The fields a system subject's verb takes, each checked as the adapter will read it, and an `anchor`, the name of
    /// an entry of `[anchors]`, given its query as `query`. What a shoot types is the file's own `text` and `key`. A
    /// point in window points, a click's `x` and `y` and a drag's ends, must fall inside the window the shoot sizes,
    /// `size` with the standard title bar above it, since a synthesized click goes wherever it lands.
    mutating func readSystemFields(_ verb: String, _ fields: inout [String: Any], at place: String,
                                   anchors: [ShootSpec.Anchor], size: [Double]?) {
        func keys(_ allowed: Set<String>) { only(fields, allowed, at: place) }
        func inside(_ x: Double, _ y: Double, _ key: String) {
            guard let size else { return }
            let height = size[1] + SystemSubject.standardTitleBar
            if x < 0 || y < 0 || x > size[0] || y > height {
                problem("\(place).\(key)", "(\(x.formatted()), \(y.formatted())) is outside the window, "
                    + "\(size[0].formatted()) × \(height.formatted()) points with its title bar: a click there would "
                    + "land on whatever is beside it")
            }
        }
        func anchor(required: Bool) {
            guard let written = fields["anchor"] else {
                if required { problem("\(place).anchor", "is missing: the name of an entry of [anchors]") }
                return
            }
            guard let name = written as? String, let found = anchors.first(where: { $0.name == name }) else {
                problem("\(place).anchor", "should name an entry of [anchors]")
                return
            }
            fields["query"] = found.anchor
        }
        func point(_ key: String) {
            guard let table = fields[key] as? [String: Any], ShootSpec.number(table["x"]) != nil,
                  ShootSpec.number(table["y"]) != nil, table.count == 2 else {
                problem("\(place).\(key)", "should be a point { x, y } in window points")
                return
            }
            inside(ShootSpec.number(table["x"])!, ShootSpec.number(table["y"])!, key)
        }
        func positive(_ key: String) {
            guard let given = fields[key] else { return }
            if ShootSpec.number(given).map({ $0 >= 0 }) != true { problem("\(place).\(key)", "should be 0 or more") }
        }
        switch verb {
        case "act":
            guard let kind = fields["kind"] as? String else { return }
            switch kind {
            case "press":
                keys(["kind", "anchor"])
                anchor(required: true)
            case "set":
                keys(["kind", "anchor", "value"])
                anchor(required: true)
                let value = fields["value"]
                if !(value is String || value is Bool || ShootSpec.number(value) != nil) {
                    problem("\(place).value", "should be the text, number or true or false the element is set to")
                }
            case "menu":
                keys(["kind", "path"])
                if fields["path"] == nil {
                    problem("\(place).path", "is missing: the menu item's titles from the menu bar down, like "
                        + "[\"Format\", \"Font\", \"Bold\"]")
                } else if (fields["path"] as? [String]).map({ !$0.isEmpty && !$0.contains("") }) != true {
                    problem("\(place).path", "should be a list of menu titles that are not empty")
                }
            case "key":
                keys(["kind", "key", "modifiers"])
                if let key = fields["key"] as? String {
                    if SystemKeys.code(for: key) == nil {
                        problem("\(place).key", "\"\(key)\" is neither one character nor a named key such as "
                            + "Return, Escape or Left")
                    }
                } else {
                    problem("\(place).key", "is missing: a character or a named key")
                }
                if let given = fields["modifiers"],
                   (given as? [String]).flatMap({ SystemKeys.flags($0) }) == nil {
                    problem("\(place).modifiers", "should be a list of cmd, shift, alt and ctrl")
                }
            case "type":
                keys(["kind", "text", "delayMs"])
                if (fields["text"] as? String).map({ !$0.isEmpty }) != true {
                    problem("\(place).text", "is missing: the text typed, which is all a shoot types")
                }
                positive("delayMs")
            case "click":
                keys(["kind", "anchor", "x", "y", "button", "clickCount"])
                if fields["anchor"] != nil {
                    anchor(required: true)
                    if fields["x"] != nil || fields["y"] != nil {
                        problem(place, "names both an `anchor` and `x` and `y`; a click is at one")
                    }
                } else if ShootSpec.number(fields["x"]) == nil || ShootSpec.number(fields["y"]) == nil {
                    problem(place, "clicks nowhere: give an `anchor`, or `x` and `y` in window points")
                } else {
                    inside(ShootSpec.number(fields["x"])!, ShootSpec.number(fields["y"])!, "x")
                }
                if let button = fields["button"], !["left", "right"].contains(button as? String ?? "") {
                    problem("\(place).button", "should be \"left\" or \"right\"")
                }
                if let count = fields["clickCount"], ShootSpec.number(count).map({ $0 >= 1 && $0 == $0.rounded() }) != true {
                    problem("\(place).clickCount", "should be a whole number, 1 or more")
                }
            case "drag":
                keys(["kind", "from", "to", "steps", "stepDelayMs"])
                point("from")
                point("to")
                positive("steps")
                positive("stepDelayMs")
            default:
                break
            }
        case "wait":
            keys(["condition", "anchor", "timeoutMs", "quietMs"])
            guard let condition = fields["condition"] as? String else {
                problem("\(place).condition", "is missing: one of \(SystemSubject.conditions.joined(separator: ", "))")
                return
            }
            guard SystemSubject.conditions.contains(condition) else {
                problem("\(place).condition", "\"\(condition)\" is not one of "
                    + SystemSubject.conditions.joined(separator: ", "))
                return
            }
            let named = condition == "exists" || condition == "gone"
            if named {
                anchor(required: true)
            } else if fields["anchor"] != nil {
                problem("\(place).anchor", "is not \(condition)'s: only exists and gone wait on an anchor")
            }
            if fields["quietMs"] != nil, condition != "quiet" {
                problem("\(place).quietMs", "is quiet's alone")
            }
            positive("timeoutMs")
            positive("quietMs")
        case "locate":
            keys(["anchor"])
            anchor(required: true)
        default:
            break
        }
    }

    func isAppVerb(_ verb: String) -> Bool {
        let parts = verb.split(separator: ".", omittingEmptySubsequences: false)
        return parts.count >= 2 && parts.allSatisfy { !$0.isEmpty && !$0.contains(" ") }
    }

    func text(of written: Any) -> String {
        if let string = written as? String { return string }
        if let number = ShootSpec.number(written) { return String(format: "%g", number) }
        return "\(written)"
    }
}
