import Foundation

/// A `robots.txt` read for the rules that bind this tool: the group naming its product token, `imagefind`, where
/// there is one, else the `*` group.
/// The longest matching rule wins and an `Allow` wins a tie (RFC 9309), with `*` and a closing `$` in a pattern.
public struct RobotsRules: Sendable {
    public struct Rule: Sendable { public var allow: Bool; public var pattern: String }
    public private(set) var rules: [Rule]
    /// Whether the group asks agents to space their requests (`Crawl-delay` or `Request-rate`). The tool never
    /// waits, so it honors either by making one request a run to such a host.
    public private(set) var paced = false

    public static let allowAll = RobotsRules(rules: [])

    /// The product token the tool answers to in a `robots.txt`.
    public static let token = "imagefind"

    init(rules: [Rule]) { self.rules = rules }

    public init(parsing text: String) {
        var own: [Rule] = []
        var any: [Rule] = []
        var namesUs = false
        var ownPaced = false
        var anyPaced = false
        var agents: [String] = []
        var inRules = false
        for raw in text.split(whereSeparator: \.isNewline) {
            let line = raw.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false).first ?? ""
            guard let colon = line.firstIndex(of: ":") else { continue }
            let key = line[..<colon].trimmingCharacters(in: .whitespaces).lowercased()
            let value = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            switch key {
            case "user-agent":
                if inRules { agents = []; inRules = false }
                agents.append(value.lowercased())
            case "allow", "disallow":
                inRules = true
                let rule = Rule(allow: key == "allow", pattern: value)
                if agents.contains(where: { $0.contains(Self.token) }) {
                    namesUs = true
                    if !value.isEmpty { own.append(rule) }
                } else if agents.contains("*"), !value.isEmpty {
                    any.append(rule)
                }
            case "crawl-delay", "request-rate":
                inRules = true
                if agents.contains(where: { $0.contains(Self.token) }) {
                    namesUs = true
                    ownPaced = true
                } else if agents.contains("*") {
                    anyPaced = true
                }
            default:
                continue
            }
        }
        self.rules = namesUs ? own : any
        self.paced = namesUs ? ownPaced : anyPaced
    }

    /// Whether the rules let any agent fetch `url`.
    public func allows(_ url: URL) -> Bool {
        var path = url.path(percentEncoded: true)
        if path.isEmpty { path = "/" }
        if let q = url.query(percentEncoded: true) { path += "?" + q }
        return allows(path: path)
    }

    public func allows(path: String) -> Bool {
        var best: (length: Int, allow: Bool)?
        for rule in rules where Self.match(rule.pattern, path) {
            let length = rule.pattern.count
            if best == nil || length > best!.length || (length == best!.length && rule.allow) { best = (length, rule.allow) }
        }
        return best?.allow ?? true
    }

    /// Whether `pattern` matches a prefix of `path`, `*` standing for any run and a closing `$` for the path's end.
    static func match(_ pattern: String, _ path: String) -> Bool {
        var p = Array(pattern)
        let anchored = p.last == "$"
        if anchored { p.removeLast() }
        let s = Array(path)
        func go(_ i: Int, _ j: Int) -> Bool {
            if i == p.count { return !anchored || j == s.count }
            if p[i] == "*" {
                var k = j
                while true {
                    if go(i + 1, k) { return true }
                    if k == s.count { return false }
                    k += 1
                }
            }
            guard j < s.count, p[i] == s[j] else { return false }
            return go(i + 1, j + 1)
        }
        return go(0, 0)
    }
}

/// What a host's `robots.txt` says of one address.
public enum RobotsVerdict: Sendable, Equatable {
    case allowed
    case disallowed
    /// The host asks for its requests to be spaced, and this run has already made its one request there.
    case paced
    /// The file could not be read (a server error, a stall): the host is not used, as RFC 9309 asks.
    case unreachable(String)
}

/// Each host's `robots.txt`, fetched once a run and shared by every request to that host.
public actor RobotsCache {
    let fetcher: Fetcher
    var hosts: [String: Task<Result<RobotsRules, FetchFailure>, Never>] = [:]
    var admitted = Set<String>()

    public init(fetcher: Fetcher) { self.fetcher = fetcher }

    public func verdict(for url: URL) async -> RobotsVerdict {
        guard let host = url.host?.lowercased(), let scheme = url.scheme else { return .unreachable("no host") }
        let key = "\(scheme)://\(host)\(url.port.map { ":\($0)" } ?? "")"
        let task: Task<Result<RobotsRules, FetchFailure>, Never>
        if let t = hosts[key] {
            task = t
        } else {
            let fetcher = self.fetcher
            task = Task {
                guard let robots = URL(string: key + "/robots.txt") else { return .failure(.network("bad host")) }
                switch await fetcher.get(robots, accept: "text/plain,*/*;q=0.5", limit: 1 << 20, robots: true) {
                case .success(let f):
                    return .success(RobotsRules(parsing: String(decoding: f.data, as: UTF8.self)))
                case .failure(.status(let code)) where (400..<500).contains(code):
                    return .success(.allowAll)
                case .failure(let e):
                    return .failure(e)
                }
            }
            hosts[key] = task
        }
        switch await task.value {
        case .success(let rules):
            guard rules.allows(url) else { return .disallowed }
            if rules.paced, !admitted.insert(key).inserted { return .paced }
            return .allowed
        case .failure(let e): return .unreachable(e.description)
        }
    }
}
