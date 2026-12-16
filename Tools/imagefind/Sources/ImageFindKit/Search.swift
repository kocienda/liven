import Foundation

/// A run: the sources asked at once, their candidates interleaved, the images fetched and judged until the count is
/// met, and the folder written.
public struct Search: Sendable {
    public struct Options: Sendable {
        public var query: String?
        public var pages: [URL] = []
        public var out: URL
        public var count = 20
        public var policy = Policy()
        public var exclude: [String] = []
        /// How many pages of the web search to read for their images.
        public var webPages = 10
        /// How many images to take from one page at most.
        public var perPage = 8
        /// The sources to ask, by name; all when nil.
        public var sources: Set<String>?
        public var timeout: TimeInterval = 8
        public var replace = false

        public init(query: String?, out: URL) {
            self.query = query
            self.out = out
        }
    }

    public struct Outcome: Sendable {
        public var manifest: Manifest
        public var folder: URL
    }

    /// Every source by name, in the order they are interleaved.
    public static let sourceNames = ["brave-api", "google-cse", "web"]

    let options: Options
    let blocklist: Blocklist
    let fetcher: Fetcher
    let robots: RobotsCache
    let environment: [String: String]

    public init(options: Options, environment: [String: String] = ProcessInfo.processInfo.environment) {
        self.options = options
        blocklist = Blocklist(extra: options.exclude)
        fetcher = Fetcher(timeout: options.timeout, blocklist: blocklist)
        robots = RobotsCache(fetcher: fetcher)
        self.environment = environment
    }

    struct Gathered: Sendable {
        var report: SourceReport
        var lanes: [[Candidate]]
        /// Hosts that refused this source within the run, by why: no later request of the run goes to them.
        var refused: [String: String] = [:]
    }

    public func run() async throws -> Outcome {
        try prepareFolder()
        let gathered = await gather()
        let notAsked = Blocklist.enginesNotAsked.map { SourceReport(name: $0.0, candidates: 0, note: "not asked: \($0.1)") }
        var tally: [String: Int] = [:]
        let queue = interleave(gathered.map(\.lanes), tally: &tally)
        var selector = Selector(policy: options.policy)
        var files: [String] = []
        var bytes: [(number: Int, data: Data)] = []
        var dropped = gathered.reduce(into: [String: String]()) { all, g in all.merge(g.refused) { a, _ in a } }
        await fetchAndJudge(queue, selector: &selector, tally: &tally, dropped: &dropped) { kept, data in
            let name = Manifest.fileName(kept.number, of: options.count, ext: kept.info.fileExtension)
            try? data.write(to: options.out.appendingPathComponent(name))
            files.append(name)
            bytes.append((kept.number, data))
        }
        let manifest = Manifest(query: options.query, pages: options.pages, userAgent: Fetcher.userAgent, kept: selector.kept,
                                files: files, sources: gathered.map(\.report) + notAsked, tally: tally, droppedHosts: dropped)
        try Data(manifest.markdown().utf8).write(to: options.out.appendingPathComponent("manifest.md"))
        try manifest.json().write(to: options.out.appendingPathComponent("manifest.json"))
        if let sheet = ContactSheet.png(of: bytes) {
            try sheet.write(to: options.out.appendingPathComponent("contact.png"))
        }
        return Outcome(manifest: manifest, folder: options.out)
    }

    // MARK: The folder

    static func isOurs(_ name: String) -> Bool {
        if ["manifest.md", "manifest.json", "contact.png"].contains(name) { return true }
        let parts = name.split(separator: ".")
        return parts.count == 2 && parts[0].allSatisfy(\.isNumber) && ["jpg", "png", "webp"].contains(String(parts[1]))
    }

    func prepareFolder() throws {
        let fm = FileManager.default
        try fm.createDirectory(at: options.out, withIntermediateDirectories: true)
        let ours = try fm.contentsOfDirectory(atPath: options.out.path).filter(Self.isOurs)
        guard !ours.isEmpty else { return }
        guard options.replace else {
            throw SearchError("\(options.out.path) already holds a run (\(ours.count) files); pass --replace to write over it")
        }
        for name in ours { try fm.removeItem(at: options.out.appendingPathComponent(name)) }
    }

    // MARK: Gathering

    func wanted(_ name: String) -> Bool { options.sources?.contains(name) ?? true }

    func gather() async -> [Gathered] {
        var jobs: [(Int, @Sendable () async -> Gathered)] = []
        let q = options.query
        if let q {
            let all: [(String, @Sendable () async -> Gathered)] = [
                ("brave-api", { await braveAPI(q) }),
                ("google-cse", { await googleCSE(q) }),
                ("web", { await web(q) }),
            ]
            for (i, job) in all.enumerated() where wanted(job.0) { jobs.append((i, job.1)) }
        }
        if !options.pages.isEmpty {
            let pages = options.pages
            jobs.append((100, { await self.pages(pages, name: "pages", from: "the command line") }))
        }
        return await withTaskGroup(of: (Int, Gathered).self) { group in
            for (i, job) in jobs { group.addTask { (i, await job()) } }
            var out: [(Int, Gathered)] = []
            for await r in group { out.append(r) }
            return out.sorted { $0.0 < $1.0 }.map(\.1)
        }
    }

    /// Asks one source for one answer and parses it, or says why it gave nothing. `checkRobots` is false only for an
    /// API asked with the user's own key, which is the site's leave for this use.
    func engine(_ name: String, _ url: URL, accept: String = "text/html,application/xhtml+xml",
                headers: [String: String] = [:], checkRobots: Bool = true, parse: (Data) -> [Candidate]) async -> Gathered {
        switch await answer(url, accept: accept, headers: headers, checkRobots: checkRobots) {
        case .failure(let why):
            return Gathered(report: SourceReport(name: name, candidates: 0, note: why.message), lanes: [])
        case .success(let data):
            let found = parse(data)
            let note = found.isEmpty ? "dropped: no results read (a challenge page, a block, or a changed page)" : "ok"
            return Gathered(report: SourceReport(name: name, candidates: found.count, note: note), lanes: [found])
        }
    }

    func answer(_ url: URL, accept: String, headers: [String: String] = [:], checkRobots: Bool = true) async -> Result<Data, SourceError> {
        if let d = blocklist.barring(url) { return .failure(SourceError("dropped: \(d) is on the never-use list")) }
        if checkRobots {
            switch await robots.verdict(for: url) {
            case .allowed: break
            case .disallowed: return .failure(SourceError("refused: robots.txt of \(url.host ?? "") disallows \(url.path)"))
            case .unreachable(let why): return .failure(SourceError("dropped: robots.txt of \(url.host ?? "") unreadable (\(why))"))
            }
        }
        switch await fetcher.get(url, accept: accept, limit: 8 << 20, headers: headers) {
        case .success(let f): return .success(f.data)
        case .failure(let e): return .failure(SourceError("dropped: \(e)"))
        }
    }

    func braveAPI(_ q: String) async -> Gathered {
        guard let key = environment["BRAVE_SEARCH_API_KEY"], !key.isEmpty else {
            return Gathered(report: SourceReport(name: "brave-api", candidates: 0, note: "skipped: BRAVE_SEARCH_API_KEY not set"), lanes: [])
        }
        return await engine("brave-api", Engines.braveAPIURL(query: q), accept: "application/json",
                            headers: ["X-Subscription-Token": key], checkRobots: false, parse: Engines.braveAPI)
    }

    func googleCSE(_ q: String) async -> Gathered {
        guard let key = environment["GOOGLE_CSE_KEY"], let cx = environment["GOOGLE_CSE_ID"], !key.isEmpty, !cx.isEmpty else {
            return Gathered(report: SourceReport(name: "google-cse", candidates: 0, note: "skipped: GOOGLE_CSE_KEY and GOOGLE_CSE_ID not set"), lanes: [])
        }
        var all: [Candidate] = []
        var note = "ok"
        for start in [1, 11, 21] {
            let page = await engine("google-cse", Engines.googleCSEURL(query: q, key: key, cx: cx, start: start),
                                    accept: "application/json", checkRobots: false, parse: Engines.googleCSE)
            if page.report.candidates == 0 { if all.isEmpty { note = page.report.note }; break }
            all += page.lanes.flatMap { $0 }
        }
        return Gathered(report: SourceReport(name: "google-cse", candidates: all.count, note: note), lanes: [all])
    }

    /// An ordinary web search, its result pages read for their images.
    func web(_ q: String) async -> Gathered {
        let search = Engines.duckDuckGoWebURL(query: q)
        switch await answer(search, accept: "text/html") {
        case .failure(let why):
            return Gathered(report: SourceReport(name: "web", candidates: 0, note: "duckduckgo \(why.message)"), lanes: [])
        case .success(let data):
            let links = Engines.duckDuckGoWeb(String(decoding: data, as: UTF8.self))
            guard !links.isEmpty else {
                return Gathered(report: SourceReport(name: "web", candidates: 0, note: "dropped: duckduckgo gave no results read"), lanes: [])
            }
            // A result on a site that has shut its door is skipped here, before any request, and the next taken.
            let open = links.filter { blocklist.barring($0) == nil }
            var gathered = await pages(Array(open.prefix(options.webPages)), name: "web", from: "duckduckgo's results")
            let skipped = Set(links.compactMap { blocklist.barring($0) }).sorted()
            if !skipped.isEmpty {
                gathered.report.note += "; results not visited, never contacted: \(skipped.joined(separator: ", "))"
            }
            return gathered
        }
    }

    /// Pages read for their images, each a lane of its own so the interleave draws from every page in turn. One
    /// host's pages are asked one after another, and the first refusal ends that host for the run.
    func pages(_ urls: [URL], name: String, from origin: String) async -> Gathered {
        var byHost: [(host: String, urls: [URL])] = []
        for url in urls {
            let host = url.host?.lowercased() ?? url.absoluteString
            if let k = byHost.firstIndex(where: { $0.host == host }) { byHost[k].urls.append(url) } else { byHost.append((host, [url])) }
        }
        struct HostResult: Sendable {
            var lanes: [(Int, [Candidate])] = []
            var read = 0
            var refusal: String?
            var skipped = 0
        }
        let results = await withTaskGroup(of: (String, HostResult).self) { group in
            for (host, list) in byHost {
                group.addTask {
                    var r = HostResult()
                    for url in list {
                        if r.refusal != nil { r.skipped += 1; continue }
                        switch await answer(url, accept: "text/html,application/xhtml+xml") {
                        case .failure(let e):
                            r.refusal = e.message.hasPrefix("refused: robots.txt") ? "refused by its robots.txt" : e.message
                        case .success(let data):
                            r.read += 1
                            let found = PageImages.extract(html: String(decoding: data, as: UTF8.self), page: url, source: name)
                            r.lanes.append((urls.firstIndex(of: url) ?? 0, Array(found.prefix(options.perPage))))
                        }
                    }
                    return (host, r)
                }
            }
            var out: [String: HostResult] = [:]
            for await (host, r) in group { out[host] = r }
            return out
        }
        let lanes = results.values.flatMap(\.lanes).sorted { $0.0 < $1.0 }.map(\.1).filter { !$0.isEmpty }
        let read = results.values.reduce(0) { $0 + $1.read }
        var note = "\(urls.count) pages from \(origin), \(read) read"
        var refused: [String: String] = [:]
        for (host, _) in byHost {
            guard let r = results[host], let why = r.refusal else { continue }
            refused[host] = why
            note += "; \(host) \(why)" + (r.skipped > 0 ? ", its \(r.skipped) other page\(r.skipped == 1 ? "" : "s") not asked" : "")
        }
        return Gathered(report: SourceReport(name: name, candidates: lanes.reduce(0) { $0 + $1.count }, note: note),
                        lanes: lanes, refused: refused)
    }

    // MARK: Interleaving

    /// One candidate from each lane in turn, so the first images tried come from every source and page; repeated
    /// addresses taken out, an address that differs from an earlier one only in its query (a crop or a size of one
    /// file, as image services serve them) among them, and barred domains.
    func interleave(_ sources: [[[Candidate]]], tally: inout [String: Int]) -> [Candidate] {
        var lanes = sources.flatMap { $0 }.map { $0[...] }
        var seen = Set<String>()
        var out: [Candidate] = []
        while lanes.contains(where: { !$0.isEmpty }) {
            for i in lanes.indices {
                guard let c = lanes[i].first else { continue }
                lanes[i] = lanes[i].dropFirst()
                let named = PageImages.imageExtensions.contains(c.image.pathExtension.lowercased())
                let file = named ? (c.image.host?.lowercased() ?? "") + c.image.path : c.image.absoluteString
                guard seen.insert(file).inserted else {
                    tally["same file at another address", default: 0] += 1
                    continue
                }
                if blocklist.barring(c.image) != nil || blocklist.barring(c.page) != nil {
                    tally["on the never-use list", default: 0] += 1
                    continue
                }
                out.append(c)
            }
        }
        return out
    }

    // MARK: Fetching

    enum Fetch: Sendable {
        case image(ImageInfo, Data)
        case notImage(String)
        case robots
        case failed(FetchFailure)
    }

    static func dropsHost(_ f: FetchFailure) -> Bool {
        switch f {
        case .status(let c): return c == 429 || c == 403 || c == 401 || c == 407 || c >= 500
        case .timeout, .login, .network: return true
        case .tooLarge: return false
        }
    }

    func fetchAndJudge(_ queue: [Candidate], selector: inout Selector, tally: inout [String: Int],
                       dropped: inout [String: String], write: (Kept, Data) -> Void) async {
        let fetcher = self.fetcher
        let robots = self.robots
        await withTaskGroup(of: (Candidate, Fetch).self) { group in
            var next = queue[...]
            var pending: [String: Int] = [:]
            var running = 0
            func launch() {
                while running < 8, selector.kept.count + running < options.count + 4, let c = next.first {
                    next = next.dropFirst()
                    if let host = c.image.host?.lowercased(), dropped[host] != nil {
                        tally["host dropped earlier", default: 0] += 1
                        continue
                    }
                    if let w = c.width, let h = c.height, min(w, h) < options.policy.minShortSide {
                        tally["too small (by the source's size)", default: 0] += 1
                        continue
                    }
                    guard selector.room(for: c.site, pending: pending[c.site, default: 0]) else {
                        tally["over the domain cap", default: 0] += 1
                        continue
                    }
                    pending[c.site, default: 0] += 1
                    running += 1
                    group.addTask {
                        switch await robots.verdict(for: c.image) {
                        case .disallowed: return (c, .robots)
                        case .unreachable(let why): return (c, .failed(.network("robots.txt unreadable: \(why)")))
                        case .allowed: break
                        }
                        switch await fetcher.get(c.image, accept: "image/jpeg,image/png,image/webp,image/*;q=0.8", limit: 30 << 20) {
                        case .failure(let e): return (c, .failed(e))
                        case .success(let f):
                            guard let info = ImageInfo.inspect(f.data) else { return (c, .notImage(f.mime ?? "unreadable")) }
                            return (c, .image(info, f.data))
                        }
                    }
                }
            }
            launch()
            for await (c, result) in group {
                running -= 1
                pending[c.site, default: 1] -= 1
                switch result {
                case .robots:
                    tally["robots.txt barred", default: 0] += 1
                case .notImage:
                    tally["not an image", default: 0] += 1
                case .failed(let f):
                    tally["failed", default: 0] += 1
                    if Self.dropsHost(f), let host = c.image.host?.lowercased(), dropped[host] == nil { dropped[host] = f.description }
                case .image(let info, let data):
                    guard selector.kept.count < options.count else { break }
                    switch selector.judge(c, info) {
                    case .keep:
                        write(selector.kept[selector.kept.count - 1], ImageInfo.bytesToWrite(data, info: info) ?? data)
                        tally["kept", default: 0] += 1
                    case .notPhoto: tally["not a photo type", default: 0] += 1
                    case .small: tally["too small", default: 0] += 1
                    case .duplicate: tally["duplicate", default: 0] += 1
                    case .nearDuplicate: tally["near-duplicate", default: 0] += 1
                    case .domainCap: tally["over the domain cap", default: 0] += 1
                    }
                }
                if selector.kept.count >= options.count { group.cancelAll(); continue }
                launch()
            }
        }
    }
}

public struct SearchError: Error, CustomStringConvertible {
    public let description: String
    init(_ s: String) { description = s }
}

struct SourceError: Error, Sendable {
    let message: String
    init(_ m: String) { message = m }
}
