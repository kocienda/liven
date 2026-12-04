import AppKit
import CoreGraphics
import CoreText
import Foundation

/// One round of a spike drawn as sheets: for each movie one sheet, of its named `[stills]` where it has them, each
/// labeled by its name, and otherwise a strip across its length; and one index sheet of the whole round, every
/// movie's pictures together under the movie's name, with the spike's name, question and round at its head.
/// `liven spike` prints what it did.
///
/// - **Where:** into the spike's `out/r<n>/`, one `<movie>.png` a movie and `index.png`. Drawing again redraws the
///   current round over itself: the round's folder is emptied first, so a movie taken out leaves no sheet behind.
///   Starting the next round is `Spike.nextRound()`, which leaves every earlier round's folder as it was.
/// - **Reading:** each movie is read as a movie beside the spike's own `props/` and, where the spike has one, its
///   `styles/`, and leniently, as the storyboard's sheet reads one, with the camera's cards on.
/// - **Planning:** making a round reads every movie and works out every file it will write before anything is
///   written, refusing a round two of whose movies would write one name. A movie that cannot be read is noted and
///   the rest go on; its place on the index says why.
/// - **Nothing to draw:** a spike with no movie writes nothing, and its report says so.
public struct SpikeRound {
    /// The folders a movie is read with, beyond what stands beside it.
    public struct Reading {
        /// Where `<name>.toml` styles are; by default the spike's `styles/` where it has one.
        public var styles: URL?
        public var moves: URL?
        public var fonts: URL?
        public var behaviors: URL?
        public var bingo: URL?

        public init(styles: URL? = nil, moves: URL? = nil, fonts: URL? = nil, behaviors: URL? = nil, bingo: URL? = nil) {
            self.styles = styles
            self.moves = moves
            self.fonts = fonts
            self.behaviors = behaviors
            self.bingo = bingo
        }
    }

    /// The frames a strip across a movie's length shows.
    public static let stripCount = 8
    /// The longer side of a picture on the index, in pixels; a movie's own sheet draws it at `StripSheet.side`.
    public static let indexSide: Double = 240

    /// One movie of the round and what is drawn of it.
    public struct Movie {
        public let file: URL
        /// Its sheet, `out/r<n>/<movie>.png`.
        public let output: URL
        /// The moments drawn and the label each is written with: its stills by name, or a strip's times.
        public let moments: [(time: Double, label: String)]
        /// Whether the moments are the movie's stills.
        public let stills: Bool
        /// Why it could not be read; nil for a movie that reads.
        public let broken: String?
        let drawing: Drawing?

        public var name: String { file.deletingPathExtension().lastPathComponent }
    }

    public let spike: Spike
    /// The round's folder, `out/r<n>/`.
    public let folder: URL
    public let movies: [Movie]
    /// The index sheet, `out/r<n>/index.png`.
    public var index: URL { folder.appendingPathComponent("index.png") }

    /// The round planned: every movie read and every file it will write worked out, nothing written.
    public init(_ spike: Spike, reading: Reading = Reading()) throws {
        self.spike = spike
        folder = spike.roundFolder()
        var styles = reading.styles
        let own = spike.folder.appendingPathComponent("styles")
        var isFolder: ObjCBool = false
        if styles == nil, FileManager.default.fileExists(atPath: own.path, isDirectory: &isFolder), isFolder.boolValue { styles = own }
        var taken: [String: URL] = ["index": spike.folder.appendingPathComponent("index.png")]
        var movies: [Movie] = []
        for file in spike.movies {
            let name = file.deletingPathExtension().lastPathComponent
            if let other = taken[name.lowercased()] {
                throw LivenError("\(spike.name): \(file.lastPathComponent) and \(other.lastPathComponent) would both write \(name).png; rename one")
            }
            taken[name.lowercased()] = file
            let output = folder.appendingPathComponent("\(name).png")
            do {
                let drawing = try loadDrawing(scene: file, styles: styles, moves: reading.moves, fonts: reading.fonts, behaviors: reading.behaviors, bingo: reading.bingo, lenient: true, cards: true)
                let (moments, stills) = Self.moments(of: drawing)
                movies.append(Movie(file: file, output: output, moments: moments, stills: stills, broken: nil, drawing: drawing))
            } catch {
                movies.append(Movie(file: file, output: output, moments: [], stills: false, broken: "\(error)", drawing: nil))
            }
        }
        self.movies = movies
    }

    /// What is drawn of a movie: its named stills in time order where it has any, else one frame for a movie that
    /// stands still or lasts no time, else `stripCount` frames evenly from its start to its last frame.
    static func moments(of drawing: Drawing) -> (moments: [(time: Double, label: String)], stills: Bool) {
        let stills = (drawing as? Scene)?.schedule.stills ?? []
        if !stills.isEmpty {
            return (stills.sorted { $0.time < $1.time }.map { ($0.time, $0.name) }, true)
        }
        let end = drawing.until
        guard !drawing.isStill, end > 0 else { return ([(0, Strip.label(0))], false) }
        let n = stripCount
        return ((0..<n).map { k in let t = end * Double(k) / Double(n - 1); return (t, Strip.label(t)) }, false)
    }

    /// What a round wrote.
    public struct Report {
        public let spike: Spike
        /// Each movie's sheet written.
        public var written: [URL] = []
        /// Each movie that could not be read or drawn, and why.
        public var broken: [(file: URL, why: String)] = []
        /// The index sheet; nil where there was nothing to draw.
        public var index: URL?

        /// The report as lines a person reads: the round, a line a movie, and the index last.
        public var lines: [String] {
            guard let index else {
                return ["\(spike.name): nothing to draw: the spike has no movie (a `.liven`, `.toml` or `.json` movie at its top level)"]
            }
            var out = ["\(spike.name), round \(spike.round)"]
            for w in written { out.append("wrote \(w.lastPathComponent)") }
            for b in broken { out.append("broken \(b.file.lastPathComponent): \(b.why)") }
            let n = written.count
            out.append("\(n) movie\(n == 1 ? "" : "s") drawn\(broken.isEmpty ? "" : ", \(broken.count) broken")")
            out.append(index.path)
            return out
        }
    }

    /// Draws the round: empties its folder, writes each movie's sheet and then the index. A spike with no movie
    /// writes nothing.
    public func run() throws -> Report {
        var report = Report(spike: spike)
        guard !movies.isEmpty else { return report }
        let fm = FileManager.default
        if fm.fileExists(atPath: folder.path) { try fm.removeItem(at: folder) }
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)

        // Each movie's pictures, drawn once at the sheet's scale; the index draws them smaller.
        var pictures: [[CGImage]] = []
        var broken: [String?] = []
        for movie in movies {
            guard let drawing = movie.drawing else {
                pictures.append([])
                broken.append(movie.broken)
                report.broken.append((movie.file, movie.broken ?? "it could not be read"))
                continue
            }
            do {
                try drawing.bake(through: movie.moments.map(\.time).max(), progress: nil)
                let scale = StripSheet.cell(width: drawing.env.width, height: drawing.env.height).scale
                let drawn = try movie.moments.map { try drawing.image(at: $0.time, scale: scale, ground: true) }
                let sheet = try StripSheet.draw(width: drawing.env.width, height: drawing.env.height, labels: movie.moments.map(\.label)) { k, _ in drawn[k] }
                try writePNG(sheet, to: movie.output)
                report.written.append(movie.output)
                pictures.append(drawn)
                broken.append(nil)
            } catch {
                pictures.append([])
                broken.append("\(error)")
                report.broken.append((movie.file, "\(error)"))
            }
        }
        let sheet = try SpikeIndexSheet(round: self, pictures: pictures, broken: broken).image()
        try writePNG(sheet, to: index)
        report.index = index
        return report
    }
}

/// The index sheet of a spike's round: the spike's name, round and question at its head, then each movie under a
/// band with its name, its pictures in a row of cells each with its label, as a strip lays them out, or, for a
/// movie that could not be drawn, why in the pictures' place. On a mid-gray sheet, in reading order.
struct SpikeIndexSheet {
    static let gutter = 12, title = 30, question = 26, band = 30, label = 22, brokenHeight = 72

    let round: SpikeRound
    let pictures: [[CGImage]]
    let broken: [String?]

    /// Where each movie's section stands, top-down: its band and its cells.
    struct Section {
        let band: CGRect
        let cells: [CGRect]
        let pictureSize: CGSize
        let broken: CGRect?
    }

    let width: Int
    let height: Int
    let sections: [Section]

    init(round: SpikeRound, pictures: [[CGImage]], broken: [String?]) throws {
        self.round = round
        self.pictures = pictures
        self.broken = broken
        let g = Self.gutter
        // The widest section sets the sheet's width; a broken movie's section takes what the others leave.
        var widths: [Int] = []
        var layouts: [(cellW: Int, cellH: Int, columns: Int, count: Int)] = []
        for (m, movie) in round.movies.enumerated() {
            guard broken[m] == nil, let drawing = movie.drawing else { layouts.append((0, 0, 0, 0)); widths.append(0); continue }
            let (w, h) = Self.cell(width: drawing.env.width, height: drawing.env.height)
            let count = pictures[m].count
            let columns = min(count, drawing.env.width > drawing.env.height ? 4 : 8)
            layouts.append((w, h, columns, count))
            widths.append(columns * w + (columns + 1) * g)
        }
        let width = max(widths.max() ?? 0, 720)
        var top = g + Self.title + Self.question + g
        var sections: [Section] = []
        for (m, layout) in layouts.enumerated() {
            let band = CGRect(x: g, y: top, width: width - 2 * g, height: Self.band)
            top += Self.band + g / 2
            if broken[m] != nil {
                let box = CGRect(x: g, y: top, width: width - 2 * g, height: Self.brokenHeight)
                sections.append(Section(band: band, cells: [], pictureSize: .zero, broken: box))
                top += Self.brokenHeight + g
                continue
            }
            var cells: [CGRect] = []
            for k in 0..<layout.count {
                let x = g + (k % layout.columns) * (layout.cellW + g)
                let y = top + (k / layout.columns) * (layout.cellH + Self.label + g)
                cells.append(CGRect(x: x, y: y, width: layout.cellW, height: layout.cellH))
            }
            let rows = max(1, (layout.count + layout.columns - 1) / layout.columns)
            sections.append(Section(band: band, cells: cells, pictureSize: CGSize(width: layout.cellW, height: layout.cellH), broken: nil))
            top += rows * (layout.cellH + Self.label + g)
        }
        self.width = width
        height = top
        self.sections = sections
    }

    /// A picture's cell on the index for frames `width` × `height`: the longer side `SpikeRound.indexSide`.
    static func cell(width: Double, height: Double) -> (Int, Int) {
        let long = max(width, height), side = SpikeRound.indexSide
        let other = Int((side * min(width, height) / long).rounded(.up))
        return width >= height ? (Int(side), other) : (other, Int(side))
    }

    func image() throws -> CGImage {
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        guard let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            throw LivenError("could not make a \(width) × \(height) index sheet")
        }
        ctx.interpolationQuality = .high
        // Lay out top-down, as the sections are written.
        ctx.translateBy(x: 0, y: Double(height))
        ctx.scaleBy(x: 1, y: -1)
        ctx.setFillColor(CGColor(srgbRed: 0.5, green: 0.5, blue: 0.5, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        // Labels are content, drawn into the picture, so they are set in the built-in Plex Sans, not the Mac's UI face.
        let regular = FontCatalog.builtIn(postScript: "IBMPlexSans")?.font(13) as CTFont? ?? FontCatalog.fallback(13) as CTFont
        let bold = FontCatalog.builtIn(postScript: "IBMPlexSans-Bold")?.font(15) as CTFont? ?? FontCatalog.fallback(15) as CTFont
        let big = FontCatalog.builtIn(postScript: "IBMPlexSans-Bold")?.font(20) as CTFont? ?? FontCatalog.fallback(20) as CTFont
        let asked = FontCatalog.builtIn(postScript: "IBMPlexSans")?.font(16) as CTFont? ?? FontCatalog.fallback(16) as CTFont
        let ink = CGColor(srgbRed: 0.08, green: 0.08, blue: 0.08, alpha: 1)
        let quiet = CGColor(srgbRed: 0.2, green: 0.2, blue: 0.2, alpha: 1)
        let caution = CGColor(srgbRed: 0.85, green: 0.6, blue: 0.15, alpha: 1)

        let g = Double(Self.gutter)
        let spike = round.spike
        let inner = Double(width) - 2 * g
        text("\(spike.name)  ·  round \(spike.round)", in: CGRect(x: g, y: g, width: inner, height: Double(Self.title)), font: big, color: ink, ctx: ctx)
        text(spike.question, in: CGRect(x: g, y: g + Double(Self.title), width: inner, height: Double(Self.question)), font: asked, color: ink, ctx: ctx)
        for (m, section) in sections.enumerated() {
            let movie = round.movies[m]
            let said = NSMutableAttributedString(attributedString: StoryboardSheet.attributed(movie.file.lastPathComponent, font: bold, color: ink))
            let what = movie.broken != nil || broken[m] != nil ? "broken" : movie.stills ? "\(movie.moments.count) still\(movie.moments.count == 1 ? "" : "s")" : "strip across \(Strip.label(movie.drawing?.until ?? 0))"
            said.append(StoryboardSheet.attributed("   \(what)", font: regular, color: quiet))
            draw(said, in: section.band.insetBy(dx: 0, dy: 2), ctx: ctx)
            ctx.setFillColor(quiet)
            ctx.fill(CGRect(x: section.band.minX, y: section.band.maxY - 3, width: section.band.width, height: 1))
            if let box = section.broken {
                ctx.setFillColor(caution)
                ctx.fill(box)
                text(broken[m] ?? "it could not be drawn", in: box.insetBy(dx: 10, dy: 10), font: regular, color: ink, ctx: ctx)
                continue
            }
            for (k, cell) in section.cells.enumerated() {
                let picture = pictures[m][k]
                // Fit the picture in its cell, upright in the flipped space.
                let fit = min(cell.width / Double(picture.width), cell.height / Double(picture.height))
                let w = Double(picture.width) * fit, h = Double(picture.height) * fit
                ctx.saveGState()
                ctx.translateBy(x: cell.minX, y: cell.maxY)
                ctx.scaleBy(x: 1, y: -1)
                ctx.draw(picture, in: CGRect(x: (cell.width - w) / 2, y: (cell.height - h) / 2, width: w, height: h))
                ctx.restoreGState()
                let label = CGRect(x: cell.minX, y: cell.maxY + 3, width: cell.width, height: Double(Self.label))
                text(movie.moments[k].label, in: label, font: regular, color: ink, ctx: ctx)
            }
        }
        guard let sheet = ctx.makeImage() else { throw LivenError("could not make the index sheet") }
        return sheet
    }

    private func text(_ s: String, in rect: CGRect, font: CTFont, color: CGColor, ctx: CGContext) {
        draw(StoryboardSheet.attributed(s, font: font, color: color), in: rect, ctx: ctx)
    }

    /// Text set in `rect` of the flipped, top-down space, wrapped by words and cut at its foot.
    private func draw(_ s: NSAttributedString, in rect: CGRect, ctx: CGContext) {
        guard s.length > 0, rect.width > 0, rect.height > 0 else { return }
        ctx.saveGState()
        ctx.translateBy(x: rect.minX, y: rect.maxY)
        ctx.scaleBy(x: 1, y: -1)
        ctx.textMatrix = .identity
        let setter = CTFramesetterCreateWithAttributedString(s)
        let frame = CTFramesetterCreateFrame(setter, CFRange(location: 0, length: 0), CGPath(rect: CGRect(origin: .zero, size: rect.size), transform: nil), nil)
        CTFrameDraw(frame, ctx)
        ctx.restoreGState()
    }
}
