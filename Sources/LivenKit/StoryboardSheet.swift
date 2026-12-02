import AppKit
import CoreGraphics
import CoreText
import Foundation

/// A storyboard laid out as one picture: an even grid of boards in reading order, every cell the same size whatever
/// its shot's length, on a mid-gray sheet under a head that names the scene. Each cell is the board's head (its
/// number, kind and name), its picture (the scene drawn at the board frame, with a breakdown's camera cards on, or a
/// broken shot's reason in the picture's place), its length bar drawn against the longest shot's with a tick a marker,
/// the pin hollow at the default and solid when pinned, and the length at the bar's right end, and its caption (the
/// shot's note, then the words spoken across it). Where the breakdown has scenes, each scene's boards start a row of
/// their own under a band naming the scene and its note. `liven storyboard` and File ▸ Export Storyboard… write it.
public struct StoryboardSheet {
    /// The longer side of each board's picture, in pixels, as on a strip.
    public static let side: Double = 360
    /// The least width of a cell, so a tall picture's caption has room for its words.
    public static let leastWidth = 240
    public static let gutter = 12, head = 24, title = 36, bar = 22, caption = 84
    /// The band over a scene's boards.
    public static let sceneHead = 30

    /// Where everything of one board stands on the sheet, in a top-down space: y grows down the sheet.
    public struct Cell: Equatable {
        public let index: Int
        /// The whole cell.
        public let rect: CGRect
        public let head: CGRect
        /// The picture's place, centered in its row of the cell at the picture's own size.
        public let picture: CGRect
        /// The bar's band: its track on the left, the length written at its right end.
        public let bar: CGRect
        public let caption: CGRect
    }

    /// The bar of one board, in the bar band's own space from its left: how far its length reaches, each marker's
    /// tick, and the pin, absent for a broken shot.
    public struct Bar: Equatable {
        public let track: Double
        public let length: Double
        public let ticks: [Double]
        public let pin: Double?
        public let solid: Bool
    }

    public let storyboard: Storyboard
    public let width: Int
    public let height: Int
    public let columns: Int
    /// The picture's size in a cell, and the scale a frame is drawn at to make it.
    public let pictureSize: CGSize
    public let scale: Double
    public let cells: [Cell]
    /// The band over each scene's boards, with the scene's name and note; none where the breakdown has no scenes.
    public let heads: [Head]

    /// A scene's band: its name, its note and where it stands.
    public struct Head: Equatable {
        public let name: String
        public let note: String?
        public let rect: CGRect
    }

    /// The layout of `storyboard` for frames `width` × `height`: up to six columns for a tall or square frame and up
    /// to three for a wide one, as a strip has, and no more than the largest section's boards; `columns` asks for
    /// another count.
    public init(_ storyboard: Storyboard, frameWidth: Double, frameHeight: Double, columns asked: Int? = nil) {
        self.storyboard = storyboard
        let (pw, ph, scale) = StripSheet.cell(width: frameWidth, height: frameHeight)
        self.scale = scale
        pictureSize = CGSize(width: pw, height: ph)
        let count = storyboard.boards.count
        // Each section starts a row of its own, a scene's under its band; with no scenes, one section of every board.
        let sections = storyboard.sections.isEmpty ? [Storyboard.Section(name: nil, note: nil, boards: 0..<count)] : storyboard.sections
        let widest = sections.map(\.boards.count).max() ?? count
        let columns = max(1, min(max(widest, 1), asked ?? (frameWidth > frameHeight ? 3 : 6)))
        self.columns = columns
        let g = Self.gutter
        let cellW = max(pw, Self.leastWidth)
        let cellH = Self.head + ph + Self.bar + Self.caption
        width = columns * cellW + (columns + 1) * g
        var top = Self.title + g
        var cells: [Cell] = []
        var heads: [Head] = []
        for section in sections {
            if let name = section.name {
                heads.append(Head(name: name, note: section.note, rect: CGRect(x: g, y: top, width: width - 2 * g, height: Self.sceneHead)))
                top += Self.sceneHead
            }
            for (j, k) in section.boards.enumerated() {
                let x = Double(g + (j % columns) * (cellW + g))
                let y = Double(top + (j / columns) * (cellH + g))
                let w = Double(cellW)
                let head = CGRect(x: x, y: y, width: w, height: Double(Self.head))
                let picture = CGRect(x: x + (w - Double(pw)) / 2, y: head.maxY, width: Double(pw), height: Double(ph))
                let bar = CGRect(x: x, y: head.maxY + Double(ph), width: w, height: Double(Self.bar))
                let caption = CGRect(x: x, y: bar.maxY, width: w, height: Double(Self.caption))
                cells.append(Cell(index: k, rect: CGRect(x: x, y: y, width: w, height: Double(cellH)), head: head, picture: picture, bar: bar, caption: caption))
            }
            top += max(1, (section.boards.count + columns - 1) / columns) * (cellH + g)
        }
        self.cells = cells
        self.heads = heads
        height = top
    }

    /// The width the length is written in at a bar's right end.
    public static let lengthLabel: Double = 52

    /// A board's bar in a band `width` wide: its track all but the label's room, its length its share of the track.
    public static func bar(_ board: Storyboard.Board, width: Double) -> Bar {
        let track = max(0, width - lengthLabel)
        let length = track * board.share
        func x(_ own: Double) -> Double { board.length > 0 ? length * min(max(own / board.length, 0), 1) : 0 }
        let pin: Double? = board.broken == nil ? board.ownTime.map(x) : nil
        return Bar(track: track, length: length, ticks: board.markers.map { x($0.time) }, pin: pin, solid: board.pin == .pinned)
    }

    /// A board's length as its bar writes it: `4.2 s`.
    public static func length(_ board: Storyboard.Board) -> String { Strip.label(board.length) }

    /// A board's head: `3  split  numbers`.
    public static func headLine(_ board: Storyboard.Board) -> String { "\(board.number)  \(board.kind.rawValue)  \(board.name)" }

    /// The title a sheet is headed by: the scene's file, its count of shots and the video's length, which
    /// `liven storyboard` and File ▸ Export Storyboard… both write.
    public static func title(file: String, storyboard: Storyboard, until: Double) -> String {
        let n = storyboard.boards.count
        return "\(file)  ·  \(n) shot\(n == 1 ? "" : "s"), \(Strip.label(until))"
    }

    /// The sheet drawn, each picture by `picture(k, scale)`, the frame of board `k` at `scale`; a broken board asks
    /// for none. `title` heads the sheet.
    public func image(title: String, picture: (Int, Double) throws -> CGImage) throws -> CGImage {
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        guard let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            throw LivenError("could not make a \(width) × \(height) storyboard")
        }
        // Lay out top-down, as the cells are written.
        ctx.translateBy(x: 0, y: Double(height))
        ctx.scaleBy(x: 1, y: -1)
        ctx.setFillColor(CGColor(srgbRed: 0.5, green: 0.5, blue: 0.5, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        // Labels are content, drawn into the picture, so they are set in the built-in Plex Sans, not the Mac's UI face.
        let regular = FontCatalog.builtIn(postScript: "IBMPlexSans")?.font(13) as CTFont? ?? FontCatalog.fallback(13) as CTFont
        let bold = FontCatalog.builtIn(postScript: "IBMPlexSans-Bold")?.font(13) as CTFont? ?? FontCatalog.fallback(13) as CTFont
        let big = FontCatalog.builtIn(postScript: "IBMPlexSans-Bold")?.font(17) as CTFont? ?? FontCatalog.fallback(17) as CTFont
        let ink = CGColor(srgbRed: 0.08, green: 0.08, blue: 0.08, alpha: 1)
        let quiet = CGColor(srgbRed: 0.2, green: 0.2, blue: 0.2, alpha: 1)
        let caution = CGColor(srgbRed: 0.85, green: 0.6, blue: 0.15, alpha: 1)
        let track = CGColor(srgbRed: 0.42, green: 0.42, blue: 0.42, alpha: 1)

        let g = Double(Self.gutter)
        text(title, in: CGRect(x: g, y: 8, width: Double(width) - 2 * g, height: Double(Self.title) - 8), font: big, color: ink, ctx: ctx)
        // Each scene's band: its name, then its note, over a rule along its foot.
        for head in heads {
            let said = NSMutableAttributedString(attributedString: Self.attributed(head.name, font: big, color: ink))
            if let note = head.note, !note.isEmpty { said.append(Self.attributed("   \(note)", font: regular, color: quiet)) }
            draw(said, in: CGRect(x: head.rect.minX, y: head.rect.minY + 2, width: head.rect.width, height: head.rect.height - 4), ctx: ctx)
            ctx.setFillColor(quiet)
            ctx.fill(CGRect(x: head.rect.minX, y: head.rect.maxY - 3, width: head.rect.width, height: 1))
        }
        for cell in cells {
            let k = cell.index
            let board = storyboard.boards[k]
            text(Self.headLine(board), in: CGRect(x: cell.head.minX, y: cell.head.minY + 2, width: cell.head.width, height: cell.head.height), font: bold, color: ink, ctx: ctx)
            if let broken = board.broken {
                ctx.setFillColor(caution)
                ctx.fill(cell.picture)
                text(broken, in: cell.picture.insetBy(dx: 10, dy: 10), font: regular, color: ink, ctx: ctx)
            } else {
                let image = try picture(k, scale)
                // An image drawn in the flipped space would stand on its head: draw it upright in its rect.
                ctx.saveGState()
                ctx.translateBy(x: cell.picture.minX, y: cell.picture.maxY)
                ctx.scaleBy(x: 1, y: -1)
                ctx.draw(image, in: CGRect(x: (cell.picture.width - Double(image.width)) / 2, y: (cell.picture.height - Double(image.height)) / 2, width: Double(image.width), height: Double(image.height)))
                ctx.restoreGState()
            }
            // The bar: its track, its length, a tick a marker, the pin, and the length written at its right end.
            let bar = Self.bar(board, width: cell.bar.width)
            let mid = cell.bar.midY
            ctx.setFillColor(track)
            ctx.fill(CGRect(x: cell.bar.minX, y: mid - 2, width: bar.track, height: 4))
            ctx.setFillColor(ink)
            ctx.fill(CGRect(x: cell.bar.minX, y: mid - 2, width: max(bar.length, 1), height: 4))
            for t in bar.ticks { ctx.fill(CGRect(x: cell.bar.minX + t - 0.75, y: mid - 7, width: 1.5, height: 14)) }
            if let p = bar.pin {
                let dot = CGRect(x: cell.bar.minX + p - 5, y: mid - 5, width: 10, height: 10)
                ctx.setFillColor(CGColor(srgbRed: 0.5, green: 0.5, blue: 0.5, alpha: 1))
                ctx.fillEllipse(in: dot)
                ctx.setStrokeColor(ink)
                ctx.setLineWidth(1.5)
                if bar.solid { ctx.setFillColor(ink); ctx.fillEllipse(in: dot) } else { ctx.strokeEllipse(in: dot.insetBy(dx: 0.75, dy: 0.75)) }
            }
            text(Self.length(board), in: CGRect(x: cell.bar.maxX - Self.lengthLabel + 4, y: mid - 9, width: Self.lengthLabel - 4, height: 18), font: regular, color: ink, ctx: ctx, right: true)
            // The caption: its note first, so a long stretch of words never cuts it off, then the words spoken across it.
            let said = NSMutableAttributedString()
            if let note = board.note, !note.isEmpty {
                said.append(Self.attributed(note, font: bold, color: quiet))
            }
            if !board.caption.isEmpty {
                if said.length > 0 { said.append(Self.attributed("\n", font: regular, color: ink)) }
                said.append(Self.attributed("“\(board.caption)”", font: regular, color: ink))
            }
            draw(said, in: cell.caption.insetBy(dx: 0, dy: 4), ctx: ctx)
        }
        guard let sheet = ctx.makeImage() else { throw LivenError("could not make the storyboard") }
        return sheet
    }

    static func attributed(_ s: String, font: CTFont, color: CGColor, right: Bool = false) -> NSAttributedString {
        var attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): color,
        ]
        if right {
            var alignment = CTTextAlignment.right
            let style = withUnsafeBytes(of: &alignment) { raw -> CTParagraphStyle in
                var setting = CTParagraphStyleSetting(spec: .alignment, valueSize: MemoryLayout<CTTextAlignment>.size, value: raw.baseAddress!)
                return CTParagraphStyleCreate(&setting, 1)
            }
            attributes[NSAttributedString.Key(kCTParagraphStyleAttributeName as String)] = style
        }
        return NSAttributedString(string: s, attributes: attributes)
    }

    private func text(_ s: String, in rect: CGRect, font: CTFont, color: CGColor, ctx: CGContext, right: Bool = false) {
        draw(Self.attributed(s, font: font, color: color, right: right), in: rect, ctx: ctx)
    }

    /// Text set in `rect` of the flipped, top-down space, wrapped by words and cut at its foot.
    private func draw(_ s: NSAttributedString, in rect: CGRect, ctx: CGContext) {
        guard s.length > 0, rect.width > 0, rect.height > 0 else { return }
        ctx.saveGState()
        // Core Text sets upward: give it an upright space whose origin is the rect's foot.
        ctx.translateBy(x: rect.minX, y: rect.maxY)
        ctx.scaleBy(x: 1, y: -1)
        ctx.textMatrix = .identity
        let setter = CTFramesetterCreateWithAttributedString(s)
        let frame = CTFramesetterCreateFrame(setter, CFRange(location: 0, length: 0), CGPath(rect: CGRect(origin: .zero, size: rect.size), transform: nil), nil)
        CTFrameDraw(frame, ctx)
        ctx.restoreGState()
    }
}

public extension Drawing {
    /// The storyboard sheet of a scene written as a breakdown, each picture drawn at its board frame; refused for any
    /// other drawing. Load the scene with `cards` on so a camera shot's board is its card.
    func storyboardSheet(title: String, columns: Int? = nil) throws -> CGImage {
        guard let storyboard else {
            throw LivenError("the movie is not a breakdown: it has no `[shot.<name>]` tables, so it has no storyboard")
        }
        let sheet = StoryboardSheet(storyboard, frameWidth: env.width, frameHeight: env.height, columns: columns)
        try bake(through: storyboard.boards.compactMap(\.time).max(), progress: nil)
        return try sheet.image(title: title) { k, scale in
            try image(at: storyboard.boards[k].time ?? 0, scale: scale, ground: true)
        }
    }
}
