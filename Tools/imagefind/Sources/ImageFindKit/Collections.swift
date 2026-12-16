import Foundation

/// The open collections and free-photo sites that answer an honest tool and whose robots.txt allows the search, found
/// by a survey of 41 sites on 2026-12-16. Each parser reads one saved answer, so each is tested with no network.
public enum Collections {
    // MARK: Wikimedia Commons, by category

    /// Commons bars its search to robots but not its category pages, so a query is tried as the names of categories:
    /// pairs of its words and then its words alone, plural first, each capitalized as Commons writes them
    /// (`nostril flare anatomy` → `Nostril flares`, …, `Nostrils`). Words that name the picture rather than its
    /// subject are left out.
    static let pictureWords: Set<String> = [
        "photo", "photos", "photograph", "photographs", "photography", "image", "images", "picture", "pictures", "close",
        "closeup", "close-up", "up", "from", "below", "above", "side", "front", "back", "view", "views", "profile", "of",
        "the", "a", "an", "and", "in", "on", "with", "at", "for", "to", "detail", "macro", "reference", "high", "resolution",
    ]

    public static func commonsCategories(for query: String, most: Int = 6) -> [String] {
        let words = query.lowercased().split(whereSeparator: { !$0.isLetter && $0 != "-" }).map(String.init)
            .filter { !pictureWords.contains($0) }
        func plural(_ w: String) -> String {
            if w.hasSuffix("s") || w.hasSuffix("x") || w.hasSuffix("ch") || w.hasSuffix("sh") { return w + "es" }
            if w.hasSuffix("y"), let before = w.dropLast().last, !"aeiou".contains(before) { return w.dropLast() + "ies" }
            return w + "s"
        }
        func title(_ s: String) -> String { s.prefix(1).uppercased() + s.dropFirst() }
        var names: [String] = []
        for i in words.indices.dropLast() {
            let pair = words[i] + " " + words[i + 1]
            names += [pair.dropLast(words[i + 1].count) + plural(words[i + 1]), pair].map { title(String($0)) }
        }
        for w in words { names += [title(plural(w)), title(w)] }
        var seen = Set<String>()
        return Array(names.filter { seen.insert($0).inserted }.prefix(most))
    }

    public static func commonsCategoryURL(_ name: String) -> URL {
        let path = name.replacingOccurrences(of: " ", with: "_")
        let encoded = path.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? path
        return URL(string: "https://commons.wikimedia.org/wiki/Category:\(encoded)")!
    }

    static let commonsPhotoExtensions: Set<String> = ["jpg", "jpeg", "png", "webp"]

    /// The files of a category page: each gallery link to `File:` with its thumbnail, made the original under
    /// `upload.wikimedia.org`, or its 1920 px rendering where the original is wider, with the file's own size.
    public static func commonsFiles(_ html: String) -> [Candidate] {
        var out: [Candidate] = []
        // A gallery item is an `a.mw-file-description` to the file's page with the `img` inside it.
        let items = HTML.matches(#"<a href="(/wiki/File:[^"]+)" class="mw-file-description"[^>]*>\s*(<img[^>]*>)"#, in: html)
        for item in items {
            guard let href = item.groups[1], let tag = item.groups[2], let attrs = HTML.tags("img", in: tag).first,
                  let page = URL(string: "https://commons.wikimedia.org" + HTML.decodeEntities(href)),
                  let src = attrs["src"], let thumb = URL(string: src), thumb.path.contains("/thumb/") else { continue }
            let comps = thumb.path.split(separator: "/").map(String.init)
            guard let at = comps.firstIndex(of: "thumb"), comps.count >= at + 5 else { continue }
            let file = comps[at + 3]
            guard commonsPhotoExtensions.contains((file as NSString).pathExtension.lowercased()) else { continue }
            let w = Int(attrs["data-file-width"] ?? ""), h = Int(attrs["data-file-height"] ?? "")
            let base = comps[..<at].joined(separator: "/") + "/" + comps[(at + 1)...(at + 3)].joined(separator: "/")
            let image: URL?
            if let w, w > 1920 {
                image = URL(string: "https://upload.wikimedia.org/\(comps[..<at].joined(separator: "/"))/thumb/\(comps[(at + 1)...(at + 3)].joined(separator: "/"))/1920px-\(file)")
            } else {
                image = URL(string: "https://upload.wikimedia.org/\(base)")
            }
            guard let image else { continue }
            let scale = w.map { $0 > 1920 ? 1920.0 / Double($0) : 1 } ?? 1
            out.append(Candidate(image: image, page: page, source: "commons",
                                 width: w.map { Int(Double($0) * scale) }, height: h.map { Int(Double($0) * scale) }))
        }
        return Engines.unique(out)
    }

    // MARK: Wellcome Collection

    /// Wellcome Collection's open catalogue API, which needs no key: `results[]`, each an image whose IIIF service
    /// is `thumbnail.url` (`…/info.json`) and whose work is `source.id`. The image is asked at 1600 px on its longer
    /// side. Its licenses vary, many non-commercial: fine for looking and measuring, which is all the tool is for.
    public static func wellcomeURL(query q: String) -> URL {
        URL(string: "https://api.wellcomecollection.org/catalogue/v2/images?query=\(Engines.query(q))&pageSize=50")!
    }

    public static func wellcome(_ data: Data) -> [Candidate] {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let results = json["results"] as? [[String: Any]] else { return [] }
        return Engines.unique(results.compactMap { r in
            let info = (r["thumbnail"] as? [String: Any])?["url"] as? String
                ?? ((r["locations"] as? [[String: Any]])?.first?["url"] as? String)
            guard let info, info.hasSuffix("/info.json"),
                  let image = URL(string: String(info.dropLast("/info.json".count)) + "/full/!1600,1600/0/default.jpg") else { return nil }
            let work = (r["source"] as? [String: Any])?["id"] as? String
            return Candidate(image: image, page: work.flatMap { URL(string: "https://wellcomecollection.org/works/\($0)") },
                             source: "wellcome")
        })
    }

    // MARK: Library of Congress

    /// The Library of Congress's photos search as JSON: `results[]`, each with `image_url`, its renderings smallest
    /// first with `#h=…&w=…`, and `url`, its item page. The largest rendering is taken.
    public static func locURL(query q: String) -> URL {
        URL(string: "https://www.loc.gov/photos/?q=\(Engines.query(q))&fo=json&c=20")!
    }

    public static func loc(_ data: Data) -> [Candidate] {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let results = json["results"] as? [[String: Any]] else { return [] }
        return Engines.unique(results.compactMap { r in
            guard let last = (r["image_url"] as? [String])?.last, var comps = URLComponents(string: last) else { return nil }
            let fragment = comps.fragment ?? ""
            comps.fragment = nil
            guard let image = comps.url, image.host != nil else { return nil }
            var size: [String: Int] = [:]
            for part in fragment.split(separator: "&") {
                let kv = part.split(separator: "=")
                if kv.count == 2, let v = Int(kv[1]) { size[String(kv[0])] = v }
            }
            return Candidate(image: image, page: Engines.url(r["url"] as? String), source: "loc", width: size["w"], height: size["h"])
        })
    }

    // MARK: Vecteezy

    /// Vecteezy's free photos for a query, as a page: each result an `a.ez-resource-thumb__link` to its photo's
    /// page, with `data-previews-srcs`, its renderings, the largest last.
    public static func vecteezyURL(query q: String) -> URL {
        URL(string: "https://www.vecteezy.com/free-photos/\(slug(q))")!
    }

    public static func vecteezy(_ html: String) -> [Candidate] {
        let base = URL(string: "https://www.vecteezy.com")!
        return Engines.unique(HTML.tags("a", in: html).compactMap { a in
            guard (a["class"] ?? "").contains("ez-resource-thumb__link"), (a["data-content-type"] ?? "photo") == "photo",
                  let previews = a["data-previews-srcs"],
                  let list = try? JSONSerialization.jsonObject(with: Data(previews.utf8)) as? [String],
                  let image = Engines.url(list.last) else { return nil }
            return Candidate(image: image, page: a["href"].flatMap { URL(string: $0, relativeTo: base)?.absoluteURL }, source: "vecteezy")
        })
    }

    // MARK: Depositphotos

    /// Depositphotos' photos for a query, as a page: each result an `a` with `data-id` and its page, `/photo/…-<id>.html`,
    /// and a preview `…/i/<size>/depositphotos_<id>-stock-photo-….jpg`, asked at 950 px, the largest preview it serves.
    /// Its previews carry a watermark.
    public static func depositphotosURL(query q: String) -> URL {
        URL(string: "https://depositphotos.com/photos/\(slug(q)).html")!
    }

    public static func depositphotos(_ html: String) -> [Candidate] {
        var pages: [String: URL] = [:]
        for m in HTML.matches(#"href="(/photo/[a-z0-9-]+-([0-9]{5,})\.html)""#, in: html) {
            if let path = m.groups[1], let id = m.groups[2], pages[id] == nil {
                pages[id] = URL(string: "https://depositphotos.com" + path)
            }
        }
        var out: [Candidate] = []
        let pattern = #"(https://st[0-9]*\.depositphotos\.com/[0-9]+/[0-9]+/i/)[0-9]+(/depositphotos_([0-9]+)-stock-photo-[a-z0-9-]+\.jpg)"#
        for m in HTML.matches(pattern, in: html) {
            guard let id = m.groups[3], let page = pages[id], let a = m.groups[1], let b = m.groups[2],
                  let image = URL(string: a + "950" + b) else { continue }
            out.append(Candidate(image: image, page: page, source: "depositphotos"))
        }
        return Engines.unique(out)
    }

    /// A query as a site's path writes it: lowercase words joined by hyphens.
    static func slug(_ q: String) -> String {
        q.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }).joined(separator: "-")
    }
}
