import Foundation

/// The parsers of each source's answer: a results page or a JSON document in, candidates out. Each reads only what it
/// is given, so each is tested against a saved page.
public enum Engines {
    static func url(_ s: String?) -> URL? {
        guard let s, !s.isEmpty else { return nil }
        let t = s.hasPrefix("//") ? "https:" + s : s
        guard let u = URL(string: t) ?? URL(string: t.addingPercentEncoding(withAllowedCharacters: .urlFragmentAllowed) ?? ""),
              let scheme = u.scheme?.lowercased(), scheme == "https" || scheme == "http", u.host != nil else { return nil }
        return u
    }

    static func query(_ q: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return (q.addingPercentEncoding(withAllowedCharacters: allowed) ?? q)
    }

    static func unique(_ c: [Candidate]) -> [Candidate] {
        var seen = Set<URL>()
        return c.filter { seen.insert($0.image).inserted }
    }

    // MARK: Brave Search API (a key)

    /// Brave Search's API, with a key in `BRAVE_SEARCH_API_KEY`: `results[]` each with `url`, the page, and
    /// `properties.url`, the image.
    public static func braveAPIURL(query q: String) -> URL {
        URL(string: "https://api.search.brave.com/res/v1/images/search?q=\(query(q))&count=100")!
    }

    public static func braveAPI(_ data: Data) -> [Candidate] {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let results = json["results"] as? [[String: Any]] else { return [] }
        return unique(results.compactMap { r in
            let props = r["properties"] as? [String: Any]
            guard let image = url(props?["url"] as? String) else { return nil }
            return Candidate(image: image, page: url(r["url"] as? String), source: "brave-api",
                             width: props?["width"] as? Int, height: props?["height"] as? Int)
        })
    }

    // MARK: Google Programmable Search (a key)

    /// Google's Custom Search JSON API, with `GOOGLE_CSE_KEY` and `GOOGLE_CSE_ID`: `items[]` each with `link`, the
    /// image, and `image.contextLink`, its page. It gives ten a request.
    public static func googleCSEURL(query q: String, key: String, cx: String, start: Int) -> URL {
        URL(string: "https://www.googleapis.com/customsearch/v1?key=\(query(key))&cx=\(query(cx))&q=\(query(q))&searchType=image&num=10&start=\(start)")!
    }

    public static func googleCSE(_ data: Data) -> [Candidate] {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let items = json["items"] as? [[String: Any]] else { return [] }
        return unique(items.compactMap { item in
            let meta = item["image"] as? [String: Any]
            guard let image = url(item["link"] as? String) else { return nil }
            return Candidate(image: image, page: url(meta?["contextLink"] as? String), source: "google-cse",
                             width: meta?["width"] as? Int, height: meta?["height"] as? Int)
        })
    }

    // MARK: Kagi Search API (a key, paid by the request)

    /// Kagi's Search API: one POST of the query with `workflow` `images`, answered with `data.image[]`, each with
    /// `url`, the page, and `image` with its `url`, an address on Kagi's proxy, and its `width` and `height`. One
    /// request gives a few hundred, so a run asks once. A result Kagi marks `props.ai_generated` is left out, since
    /// these are reference photographs.
    public static let kagiURL = URL(string: "https://kagi.com/api/v1/search")!

    public static func kagiBody(query q: String) -> Data {
        (try? JSONSerialization.data(withJSONObject: ["query": q, "workflow": "images"], options: [.sortedKeys])) ?? Data()
    }

    public static func kagi(_ data: Data) -> [Candidate] {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let found = json["data"] as? [String: Any],
              let results = found["image"] as? [[String: Any]] else { return [] }
        return unique(results.compactMap { r in
            let props = r["props"] as? [String: Any]
            if props?["ai_generated"] as? Bool == true { return nil }
            let picture = r["image"] as? [String: Any]
            guard let image = url(picture?["url"] as? String) else { return nil }
            return Candidate(image: image, page: url(r["url"] as? String), source: "kagi",
                             width: picture?["width"] as? Int, height: picture?["height"] as? Int)
        })
    }

    // MARK: DuckDuckGo web search

    /// DuckDuckGo's HTML web search, its page of ten results: each `a.result__a`, its `href` the page itself or a
    /// `/l/?uddg=` redirect holding it.
    public static func duckDuckGoWebURL(query q: String) -> URL {
        URL(string: "https://html.duckduckgo.com/html/?q=\(query(q))")!
    }

    public static func duckDuckGoWeb(_ html: String) -> [URL] {
        var seen = Set<URL>()
        return HTML.tags("a", in: html).compactMap { a -> URL? in
            guard let cls = a["class"], cls.split(separator: " ").contains("result__a"), let href = a["href"] else { return nil }
            var target = href
            if let comps = URLComponents(string: href.hasPrefix("//") ? "https:" + href : href),
               let uddg = comps.queryItems?.first(where: { $0.name == "uddg" })?.value {
                target = uddg
            }
            guard let u = url(target), !(u.host ?? "").hasSuffix("duckduckgo.com"), seen.insert(u).inserted else { return nil }
            return u
        }
    }
}
