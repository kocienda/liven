import Foundation

/// An image found by a source: its own address, the page it was found on, and the size the source claims, if any.
public struct Candidate: Sendable, Hashable {
    public var image: URL
    public var page: URL?
    public var source: String
    public var width: Int?
    public var height: Int?

    public init(image: URL, page: URL?, source: String, width: Int? = nil, height: Int? = nil) {
        self.image = image
        self.page = page
        self.source = source
        self.width = width
        self.height = height
    }

    /// The site the image counts against for the per-domain cap: its page's, else its own.
    public var site: String { Domains.site(of: page ?? image) }
}

/// Sites by their registrable domain, near enough: `www.` and other subdomains dropped, a country's second level
/// (`co.uk`, `com.au`) kept.
public enum Domains {
    static let secondLevels: Set<String> = ["co", "com", "org", "net", "ac", "gov", "edu", "ne", "or", "go", "gob", "nic"]

    public static func site(of url: URL) -> String { site(host: url.host ?? "") }

    public static func site(host: String) -> String {
        let labels = host.lowercased().split(separator: ".").map(String.init)
        guard labels.count > 2 else { return labels.joined(separator: ".") }
        let last = labels[labels.count - 1]
        let second = labels[labels.count - 2]
        let keep = (last.count == 2 && secondLevels.contains(second)) ? 3 : 2
        return labels.suffix(keep).joined(separator: ".")
    }

    /// Whether `host` is `domain` or under it.
    public static func host(_ host: String, isUnder domain: String) -> Bool {
        let h = host.lowercased()
        let d = domain.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: ". "))
        guard !d.isEmpty else { return false }
        return h == d || h.hasSuffix("." + d)
    }
}

/// The domains never used: the built-in list, extended by flags or a file.
public struct Blocklist: Sendable {
    /// Domains whose terms bar this use. `eyewiki.org`'s terms forbid copying its content by automated means.
    public static let barredByTerms = ["eyewiki.org"]

    /// Sites that shut the door on this tool, found by asking once (2026-12-16, the trials and a survey of 41 sites)
    /// and never asked again: each refuses a client that names itself or bars its pages in its robots.txt. A web
    /// search's result on one of these is skipped before any request.
    public static let refusing = [
        "shutterstock.com": "refuses this client (HTTP 403)",
        "gettyimages.com": "refuses this client (HTTP 403)",
        "dreamstime.com": "refuses this client (HTTP 403)",
        "pinterest.com": "robots.txt bars its pages",
        "pexels.com": "refuses this client (HTTP 403)",
        "pixabay.com": "refuses this client (HTTP 403)",
        "unsplash.com": "refuses this client (HTTP 401)",
        "rawpixel.com": "refuses this client (HTTP 403)",
        "stocksnap.io": "refuses this client (HTTP 403)",
        "kaboompics.com": "refuses this client (HTTP 403)",
        "freepik.com": "refuses this client (HTTP 403)",
        "alamy.com": "refuses this client (HTTP 403)",
        "stock.adobe.com": "refuses this client (HTTP 403)",
        "picryl.com": "refuses this client (HTTP 403)",
    ]

    /// Sources not asked at all, found on 2026-12-16: a search engine whose robots.txt bars its image results to any
    /// agent, and a site whose previews are too small to keep. Named in every run's report, so the report says what
    /// was left out and why.
    public static let enginesNotAsked = [
        ("bing-images", "www.bing.com bars /images/search in its robots.txt"),
        ("brave-images", "search.brave.com bars /images in its robots.txt"),
        ("yandex-images", "yandex.com bars /images/* in its robots.txt"),
        ("openverse", "api.openverse.org bars /v1/images in its robots.txt"),
        ("123rf", "its previews are 450 px, under the floor"),
    ]

    public static var builtIn: [String] { barredByTerms + refusing.keys.sorted() }

    public private(set) var domains: [String]
    /// The domains whose images are never used however they are reached: those barred by their terms and those the
    /// user names. A site that only refuses this client is not among them, since an image of it relayed by a search
    /// engine's proxy never asks it.
    public private(set) var neverUsed: [String]

    public init(extra: [String] = []) {
        domains = Self.builtIn + extra.map { $0.lowercased() }
        neverUsed = Self.barredByTerms + extra.map { $0.lowercased() }
    }

    /// The domains of a file: one a line, `#` starting a comment.
    public static func read(file: URL) throws -> [String] {
        let text = try String(contentsOf: file, encoding: .utf8)
        return text.split(whereSeparator: \.isNewline).compactMap { line in
            let bare = line.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false).first ?? ""
            let d = bare.trimmingCharacters(in: .whitespaces)
            return d.isEmpty ? nil : d
        }
    }

    /// The listed domain `url`'s host falls under, if any.
    public func barring(_ url: URL?) -> String? {
        guard let host = url?.host else { return nil }
        return domains.first { Domains.host(host, isUnder: $0) }
    }

    /// The never-used domain `url`'s host falls under, if any.
    public func barringUse(_ url: URL?) -> String? {
        guard let host = url?.host else { return nil }
        return neverUsed.first { Domains.host(host, isUnder: $0) }
    }
}
