import AppKit

/// The callouts' color of a folio, chosen by what the folio draws (`docs/folios.md`, rule 9). The folio's paper
/// (`notebooks/folio.liven`) offers its candidates in order of preference as the Bingo `callout_color(k)` for `k` from
/// 0 to `callout_count - 1`, and draws its leaders and their dots in `callout_color(item(callout, 0))`. The pick reads
/// the drawn folio beside every leader and around every dot, where the leader would be seen against what it crosses,
/// and takes the first candidate that stands out from all of it by `floor`, or else the one that stands out most.
extension FolioCheck {
    /// A folio's pick: the candidate it takes, the one it was drawn with, and how far each stands out.
    public struct Callout {
        /// The index of the candidate taken, and its color.
        public let index: Int
        public let color: String
        /// The index the folio was drawn with, `item(callout, 0)`.
        public let drawn: Int
        /// Each candidate's color and how far it stands out: the tenth percentile of its OKLab distance from the
        /// pixels read, so a stray pixel or two does not decide.
        public let scores: [(color: String, score: Double)]

        /// Whether the taken candidate stands out by `floor`.
        public var standsOut: Bool { scores[index].score >= FolioCheck.floor }

        /// The line `liven still --folio` prints.
        public var line: String {
            let all = scores.map { "\($0.color) \(String(format: "%.2f", $0.score))" }.joined(separator: ", ")
            return "\(color), callout \(index) of \(scores.count) (\(all))"
        }
    }

    /// How far, in OKLab, a callout must stand out from the least of what it is drawn over: about the distance
    /// between the green and a pale leaf, or the magenta and a red muscle.
    public static let floor = 0.18

    /// The pick for a folio `drawing` reads from `url`; nil where it draws no leader or offers no candidates.
    public static func callout(_ drawing: Drawing, file url: URL) -> Callout? {
        guard let scene = drawing as? Scene, let file = try? SceneFile(contentsOf: url) else { return nil }
        guard let list = scene.env.data.lists["callout"], let first = list.items.first, case .number(let x) = first else { return nil }
        guard case .number(let n)? = try? Bingo.evaluate("= callout_count", in: scene.scope), n >= 1 else { return nil }
        var colors: [String] = []
        for k in 0..<Int(n) {
            guard case .word(let w)? = try? Bingo.evaluate("= callout_color(\(k))", in: scene.scope), let _ = rgb(w) else { return nil }
            colors.append(w)
        }
        let entries = file.values["shape"] as? [[String: Any]] ?? []
        func like(_ a: Scene.Actor) -> String? {
            guard let address = a.address, address.steps.count > 1, case .key("shape") = address.steps[0],
                  case .index(let k) = address.steps[1], k < entries.count else { return nil }
            return entries[k]["like"] as? String
        }
        // Where to read: either side of each leader, just past its stroke, and round each dot, just past its edge.
        var at: [CGPoint] = []
        for a in scene.actors where a.parent == nil && !a.hide {
            switch like(a) {
            case "leader":
                guard let line = a.shape as? LineShape else { continue }
                let p = CGPoint(x: line.from[0], y: line.from[1]), q = CGPoint(x: line.to[0], y: line.to[1])
                let length = hypot(q.x - p.x, q.y - p.y)
                guard length > 1 else { continue }
                let ux = (q.x - p.x) / length, uy = (q.y - p.y) / length
                for s in stride(from: 0.0, through: Double(length), by: 6) {
                    for side in [-1.0, 1.0] {
                        at.append(CGPoint(x: p.x + ux * s - uy * side * 8, y: p.y + uy * s + ux * side * 8))
                    }
                }
            case "leader-dot":
                let r = max(a.w, a.h) / 2 + 5
                for k in 0..<16 {
                    let angle = Double(k) * .pi / 8
                    at.append(CGPoint(x: a.x + r * cos(angle), y: a.y + r * sin(angle)))
                }
            default:
                continue
            }
        }
        guard !at.isEmpty, let picture = try? scene.image(at: 0, scale: 1, ground: true),
              let read = pixels(picture, at: at, width: Double(scene.env.width)), !read.isEmpty else { return nil }
        let labs = read.map(oklab)
        let scores: [(color: String, score: Double)] = colors.map { color in
            let c = oklab(rgb(color)!)
            let d = labs.map { hypot(hypot($0.0 - c.0, $0.1 - c.1), $0.2 - c.2) }.sorted()
            return (color, d[d.count / 10])
        }
        let index = scores.firstIndex { $0.score >= floor } ?? scores.indices.max { scores[$0].score < scores[$1].score }!
        return Callout(index: index, color: colors[index], drawn: Int(x), scores: scores)
    }

    /// The sRGB of a hex color word, `#rrggbb`, each from 0 to 1.
    static func rgb(_ word: String) -> (Double, Double, Double)? {
        let hex = word.hasPrefix("#") ? String(word.dropFirst()) : word
        guard hex.count == 6, let v = UInt32(hex, radix: 16) else { return nil }
        return (Double(v >> 16 & 0xff) / 255, Double(v >> 8 & 0xff) / 255, Double(v & 0xff) / 255)
    }

    /// The picture's sRGB at each point of the frame, a frame `width` px wide; points off the picture are left out.
    static func pixels(_ picture: CGImage, at points: [CGPoint], width: Double) -> [(Double, Double, Double)]? {
        let w = picture.width, h = picture.height
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        context.draw(picture, in: CGRect(x: 0, y: 0, width: w, height: h))
        guard let data = context.data?.assumingMemoryBound(to: UInt8.self) else { return nil }
        let k = Double(w) / width
        return points.compactMap { p in
            let px = Int(Double(p.x) * k), py = Int(Double(p.y) * k)
            guard px >= 0, py >= 0, px < w, py < h else { return nil }
            let i = py * w * 4 + px * 4
            return (Double(data[i]) / 255, Double(data[i + 1]) / 255, Double(data[i + 2]) / 255)
        }
    }

    /// An sRGB color in OKLab.
    static func oklab(_ c: (Double, Double, Double)) -> (Double, Double, Double) {
        func linear(_ v: Double) -> Double { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        let r = linear(c.0), g = linear(c.1), b = linear(c.2)
        let l = cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
        let m = cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
        let s = cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
        return (0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
                1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
                0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s)
    }
}
