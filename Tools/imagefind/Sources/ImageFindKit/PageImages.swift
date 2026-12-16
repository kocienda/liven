import Foundation

/// The images an ordinary web page holds, read from its HTML: its `og:image` and `twitter:image`, links to full-size
/// image files, and its `img` and `source` elements, the largest of each `srcset`. Most likely first.
public enum PageImages {
    static let imageExtensions: Set<String> = ["jpg", "jpeg", "png", "webp", "tif", "tiff", "heic", "heif"]
    static let skipExtensions: Set<String> = ["svg", "gif", "ico"]
    /// Words in an address that mark furniture rather than a photograph.
    static let furniture = ["logo", "icon", "sprite", "avatar", "favicon", "badge", "button", "placeholder", "blank.",
                            "spacer", "pixel.", "emoji", "banner-ad", "/ads/", "gravatar", "loading."]

    public static func extract(html: String, page: URL, source: String = "pages") -> [Candidate] {
        var base = page
        if let href = HTML.tags("base", in: html).first?["href"], let b = URL(string: href, relativeTo: page)?.absoluteURL {
            base = b
        }
        func resolve(_ s: String?) -> URL? {
            guard let raw = s?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty, !raw.hasPrefix("data:") else { return nil }
            guard let u = URL(string: raw, relativeTo: base)?.absoluteURL
                ?? URL(string: raw.addingPercentEncoding(withAllowedCharacters: .urlFragmentAllowed) ?? "", relativeTo: base)?.absoluteURL,
                  let scheme = u.scheme?.lowercased(), scheme == "http" || scheme == "https", u.host != nil else { return nil }
            let ext = u.pathExtension.lowercased()
            if skipExtensions.contains(ext) { return nil }
            let lower = u.absoluteString.lowercased()
            if furniture.contains(where: { lower.contains($0) }) { return nil }
            return u
        }
        func number(_ s: String?) -> Int? { s.flatMap { Int($0.trimmingCharacters(in: CharacterSet.decimalDigits.inverted)) } }

        var ordered: [Candidate] = []
        func add(_ u: URL?, width: Int? = nil, height: Int? = nil) {
            guard let u else { return }
            ordered.append(Candidate(image: u, page: page, source: source, width: width, height: height))
        }

        // The page's own choice of picture.
        for meta in HTML.tags("meta", in: html) {
            let key = (meta["property"] ?? meta["name"] ?? "").lowercased()
            if ["og:image", "og:image:url", "og:image:secure_url", "twitter:image", "twitter:image:src"].contains(key) {
                add(resolve(meta["content"]))
            }
        }
        for link in HTML.tags("link", in: html) where (link["rel"] ?? "").lowercased() == "image_src" {
            add(resolve(link["href"]))
        }
        // Links to full-size files, as a thumbnail's link to its original.
        for a in HTML.tags("a", in: html) {
            if let u = resolve(a["href"]), imageExtensions.contains(u.pathExtension.lowercased()) { add(u) }
        }
        // Images in the page, the largest of each srcset first.
        let attrs = ["data-src", "data-original", "data-lazy-src", "data-full", "data-large", "src"]
        for img in HTML.tags("img", in: html) {
            let w = number(img["width"]), h = number(img["height"])
            if let w, let h, w < 200, h < 200 { continue }
            let set = (img["srcset"] ?? img["data-srcset"]).map(HTML.srcset) ?? []
            if let best = set.max(by: { $0.size < $1.size }) { add(resolve(best.url)) }
            for a in attrs { if let u = resolve(img[a]) { add(u, width: set.isEmpty ? w : nil, height: set.isEmpty ? h : nil); break } }
        }
        for s in HTML.tags("source", in: html) {
            if let set = (s["srcset"] ?? s["data-srcset"]).map(HTML.srcset), let best = set.max(by: { $0.size < $1.size }) {
                add(resolve(best.url))
            }
        }
        return Engines.unique(ordered)
    }
}
