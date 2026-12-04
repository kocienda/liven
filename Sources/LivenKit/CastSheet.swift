import CoreGraphics
import CoreText
import Foundation

/// A cast sheet: members of a style's cast drawn together as one labeled picture, so a batch, a review round or the
/// assistant sees each member beside the others rather than alone. The sheet between the cells is a mid-gray, with
/// a head naming the styles and the members; each cell is on its style's ground, its member's name under it.
///
/// It has two views. The members view draws each member as one use of its cast member at the height `size` gives, at that
/// size wherever it fits its cell, so the members keep their sizes beside one another; one wider or taller than the
/// cell is drawn smaller, to fit. The sizes view draws each member in the four cells of `sizeCells`: its full form
/// at 48 px beside its small form at 48, and its small form at 24 beside its mark at 24, each form forced whatever
/// the height would choose (`forced(_:form:at:)`), so the question a sheet asks is whether a smaller form is needed
/// at all. A sizes cell is drawn at 2× (a Retina screen's pixels) and those pixels enlarged whole, with no smoothing,
/// so a person reads what a screen would show at that size; a cell whose member has no such form is left plainly empty.
///
/// With one look a member's cells stand together as a slot; with several, its slot holds each look's cells side by
/// side in the order the looks are given, so one idea is seen drawn in each. The slots run in a grid.
///
/// `CastSheet.Faces` is a third sheet, of a style's faces: its face set's states and expressions down the rows, on
/// several people's heads across.
public struct CastSheet {
    /// Which members a sheet draws.
    public enum Members: Equatable {
        /// Every member of the casts of the looks.
        case all
        /// The members whose cast member's top-level `category` is this word.
        case category(String)
        /// These members, in this order.
        case names([String])
    }

    /// What a sheet shows of each member.
    public enum View: Equatable {
        /// One use of it at the sheet's `size`.
        case members
        /// Its forms at 48 and 24 px, the four cells of `sizeCells`.
        case sizes
    }

    /// One cell of the sizes view: a member's form `form` (`full`, or the name of one of its `[form.<name>]`) drawn
    /// as a use `height` px tall, and how many times a 2× pixel of it is enlarged.
    public struct SizeCell: Equatable {
        public let form: String, height: Double, enlarged: Int
        /// What the cell's column is headed.
        public var title: String { "\(form) at \(CastMembers.written(height))" }
    }

    /// The sizes view's cells, in order: two pairs, each a form beside the form that would stand in for it.
    public static let sizeCells = [
        SizeCell(form: "full", height: 48, enlarged: 2), SizeCell(form: "small", height: 48, enlarged: 2),
        SizeCell(form: "small", height: 24, enlarged: 4), SizeCell(form: "mark", height: 24, enlarged: 4),
    ]

    /// The full form's name, a member's own shapes.
    public static let full = "full"

    /// The built-in cast's categories, in the order a list of members groups them; any other word after them, by name.
    public static let categories = ["people", "animals", "things", "tech", "signs", "plants"]

    /// The looks drawn, in order, and the casts their members are drawn from.
    public let looks: [Style]
    public let casts: [StyleCast]
    /// The members drawn, in order.
    public let names: [String]
    /// The styles folder the looks were read with, which the members' uses are drawn with too.
    public let styles: URL?
    /// The height each member is drawn at in the members view.
    public let size: Double
    public let view: View
    public let layout: Layout

    /// One column of a slot: the look it draws in, by its place in `looks`, and in the sizes view, the size cell.
    public struct Column: Equatable {
        public let look: Int
        public let size: SizeCell?
    }

    /// The columns of every slot, in order: each look's, its one cell or its four size cells.
    public var columns: [Column] {
        looks.indices.flatMap { k in view == .members ? [Column(look: k, size: nil)] : Self.sizeCells.map { Column(look: k, size: $0) } }
    }

    /// A sheet of `members` in each of `looks`, read with `styles` the styles folder, showing `view`, each member
    /// drawn `size` px tall in the members view, `columns` slots across; with no `columns`, as many as make 8 cells
    /// across, and one at least. Refused for no look, a look that does not load, a category no member has, and a name
    /// a look's cast lacks.
    public init(looks names: [String], members: Members, styles: URL? = nil, view: View = .members, size: Double = 160, columns: Int? = nil) throws {
        guard !names.isEmpty else { throw LivenError("a cast sheet is drawn in one style or more") }
        guard size >= 8, size <= 1024 else { throw LivenError("a cast sheet's members are drawn 8 to 1024 px tall, not \(CastMembers.written(size))") }
        if let columns, columns < 1 { throw LivenError("a cast sheet is one column across or more, not \(columns)") }
        let looks = try names.map { try Style.load(name: $0, dir: styles, overrides: [:]) }
        let casts = looks.map(StyleCast.init(style:))
        let chosen = try Self.select(members, casts: zip(names, casts).map { ($0, $1) })
        self.looks = looks
        self.casts = casts
        self.names = chosen
        self.styles = styles
        self.size = size
        self.view = view
        let cells = looks.count * (view == .members ? 1 : Self.sizeCells.count)
        let across = columns ?? max(1, 8 / cells)
        self.layout = Layout(members: chosen.count, cells: cells, columns: min(across, max(chosen.count, 1)),
                             cell: view == .members ? Int((size * 1.5).rounded(.up)) : 240)
    }

    /// The members `members` names in the casts given, each with its look's name: every member any of them holds,
    /// by category in `categories`' order and by name within one; those of one category, by name; or the names as
    /// given, each of which every cast must hold.
    public static func select(_ members: Members, casts: [(look: String, cast: StyleCast)]) throws -> [String] {
        switch members {
        case .names(let names):
            guard !names.isEmpty else { throw LivenError("a cast sheet names one member or more") }
            for (look, cast) in casts {
                let missing = names.filter { cast.file(named: $0) == nil }
                if !missing.isEmpty {
                    throw LivenError("the cast of `\(look)` has no " + missing.map { "`\($0)`" }.joined(separator: ", "))
                }
            }
            return names
        case .all, .category:
            let all = Array(Set(casts.flatMap(\.cast.names))).sorted()
            let category = Dictionary(uniqueKeysWithValues: all.map { name in
                (name, casts.lazy.compactMap { $0.cast.file(named: name) }.first.flatMap { try? CastMemberFile(contentsOf: $0) }?.category?.lowercased() ?? "")
            })
            func rank(_ word: String) -> (Int, String) { (categories.firstIndex(of: word) ?? (word.isEmpty ? categories.count + 1 : categories.count), word) }
            let ordered = all.sorted {
                let (a, b) = (rank(category[$0]!), rank(category[$1]!))
                return (a.0, a.1, $0) < (b.0, b.1, $1)
            }
            guard case .category(let word) = members else {
                guard !ordered.isEmpty else { throw LivenError("the casts of " + casts.map { "`\($0.look)`" }.joined(separator: ", ") + " hold no member") }
                return ordered
            }
            let found = ordered.filter { category[$0] == word.lowercased() }
            guard !found.isEmpty else {
                let words = Set(category.values.filter { !$0.isEmpty }).sorted { rank($0) < rank($1) }
                throw LivenError("no member is of the category `\(word)`; the categories are " + words.map { "`\($0)`" }.joined(separator: ", "))
            }
            return found
        }
    }

    /// A cast member file's text in which a use `height` px tall draws the form `form`, whatever its own forms would choose:
    /// for `full`, every smaller form is taken out of the running; for a smaller form, every other one is, and the
    /// form is taken at that height. The forms stay in the text, their `under` changed, so the shapes the forced form
    /// sheds and the lines it is drawn with are those of a use at that height. Nil where the cast member has no such form.
    public static func forced(_ text: String, form: String, at height: Double, name: String) throws -> String? {
        let forms = try CastMemberFile(name: name, text: text).forms
        guard form == full || forms.contains(where: { $0.name == form }) else { return nil }
        var file = try SceneFile(text: text)
        for other in forms {
            let under: Double = other.name == form ? max(other.under, height + 1) : 0.001
            if under != other.under { try file.set(under, at: SceneFile.Address([.key("form"), .key(other.name), .key("under")])) }
        }
        return file.text
    }

    /// Where everything on a sheet stands, in pixels from its top left: the head, then a row naming the columns where
    /// a slot has more than one, then the rows of slots, each cell a drawing over a band with its member's name.
    public struct Layout: Equatable {
        /// How many members, the cells a member's slot holds, and the slots across.
        public let members: Int, cells: Int, columns: Int
        /// A cell's drawing is `cell` px square, over a `band` px band; cells are `gutter` px apart.
        public let cell: Int
        public let band = 28, gutter = 12, head = 44, columnBand = 24

        /// The gap between two slots, wider than the gutter between a slot's own cells.
        public var slotGap: Int { cells > 1 ? gutter * 3 : gutter }

        public init(members: Int, cells: Int, columns: Int, cell: Int) {
            self.members = members
            self.cells = cells
            self.columns = columns
            self.cell = cell
        }

        public var rows: Int { (members + columns - 1) / columns }
        /// The width of one slot: its cells and the gutters between them.
        public var slotWidth: Int { cells * cell + (cells - 1) * gutter }
        /// Where the first row of cells starts.
        public var top: Int { head + (cells > 1 ? columnBand : 0) + gutter }
        public var width: Int { 2 * gutter + columns * slotWidth + (columns - 1) * slotGap }
        public var height: Int { top + rows * (cell + band) + max(rows - 1, 0) * gutter + gutter }

        /// The box of member `member`'s drawing in its slot's cell `column`, from the sheet's top left.
        public func cell(member: Int, column: Int) -> CGRect {
            let across = member % columns, row = member / columns
            let x = gutter + across * (slotWidth + slotGap) + column * (cell + gutter)
            let y = top + row * (cell + band + gutter)
            return CGRect(x: x, y: y, width: cell, height: cell)
        }

        /// The band under that drawing, which holds the member's name.
        public func band(member: Int, column: Int) -> CGRect {
            let c = cell(member: member, column: column)
            return CGRect(x: c.minX, y: c.maxY, width: c.width, height: CGFloat(band))
        }
    }

    /// A member that could not be drawn, and why. Its cell is left empty but for its name.
    public struct Failure: Equatable {
        public let member: String, look: String, reason: String
    }

    /// What one cell shows: the picture, how many times each of its pixels is enlarged, and the frame's margin
    /// round the member in the picture's pixels. Nil where the member has no form the cell asks for.
    struct Drawn {
        let picture: CGImage
        var enlarged: Int
        let margin: Double
    }

    /// Draws member `name` for column `column`: nil where the cell is to be left empty.
    func draw(_ name: String, _ column: Column) throws -> Drawn? {
        let look = looks[column.look]
        guard let file = casts[column.look].file(named: name) else { throw LivenError("the cast of `\(look.name)` has no `\(name)`") }
        guard let cell = column.size else {
            let drawing = try loadDrawing(castMember: file, style: look.name, styles: styles, size: size)
            let fit = min(1, Double(layout.cell) / drawing.env.width, Double(layout.cell) / drawing.env.height)
            return Drawn(picture: try drawing.image(at: 0, scale: fit, ground: false), enlarged: 1, margin: 0)
        }
        let text = try String(contentsOf: file, encoding: .utf8)
        guard let forced = try Self.forced(text, form: cell.form, at: cell.height, name: name) else { return nil }
        let drawing = try loadDrawing(castMember: file, text: forced, style: look.name, styles: styles, size: cell.height)
        // The fitted frame's margin, as `loadDrawing(castMember:)` leaves it round a member this small: 40 px a side.
        let margin = max(40, 0.1 * max(drawing.env.width, drawing.env.height) / 1.2)
        return Drawn(picture: try drawing.image(at: 0, scale: 2, ground: false), enlarged: cell.enlarged, margin: 2 * margin)
    }

    /// The sheet as one picture, and the members that could not be drawn.
    public func image() throws -> (image: CGImage, failures: [Failure]) {
        let w = layout.width, h = layout.height
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            throw LivenError("could not make a \(w) × \(h) cast sheet")
        }
        let pen = SheetPen(ctx: ctx, height: h)
        func flipped(_ r: CGRect) -> CGRect { pen.flipped(r) }
        ctx.setFillColor(CGColor(srgbRed: 0.5, green: 0.5, blue: 0.5, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))

        let dark = SheetPen.dark, light = SheetPen.light
        func font(_ size: CGFloat, bold: Bool = false) -> CTFont { SheetPen.font(size, bold: bold) }
        func write(_ text: String, in box: CGRect, font: CTFont, ink: CGColor, centered: Bool = true) {
            pen.write(text, in: box, font: font, ink: ink, centered: centered)
        }

        let lookNames = looks.map(\.name)
        let what = names.count == 1 ? "1 member" : "\(names.count) members"
        let title = lookNames.joined(separator: " · ") + " — " + what + (view == .sizes ? ", forms at 48 and 24 px, each pixel of a 2× drawing enlarged" : "")
        write(title, in: CGRect(x: layout.gutter, y: 0, width: w - 2 * layout.gutter, height: layout.head), font: font(18, bold: true), ink: dark, centered: false)
        let columns = self.columns
        if columns.count > 1 {
            for across in 0..<layout.columns {
                for (k, column) in columns.enumerated() {
                    let c = layout.cell(member: across, column: k)
                    let head = [looks.count > 1 ? lookNames[column.look] : nil, column.size?.title].compactMap { $0 }.joined(separator: " · ")
                    write(head, in: CGRect(x: c.minX, y: CGFloat(layout.head), width: c.width, height: CGFloat(layout.columnBand)), font: font(13, bold: true), ink: dark)
                }
            }
        }

        var failures: [Failure] = []
        for (m, name) in names.enumerated() {
            // Each column's drawing first, so the two cells of a pair are enlarged alike: by as much as both fit.
            var drawn: [Drawn?] = []
            for column in columns {
                do {
                    drawn.append(try draw(name, column))
                } catch {
                    failures.append(Failure(member: name, look: looks[column.look].name, reason: "\(error)"))
                    drawn.append(Drawn(picture: try Self.blank(), enlarged: 0, margin: 0))
                }
            }
            if view == .sizes {
                for pair in stride(from: 0, to: drawn.count, by: 2) {
                    let both = drawn[pair..<pair + 2].compactMap { $0 }.filter { $0.enlarged > 0 }
                    guard let nominal = both.map(\.enlarged).max() else { continue }
                    let widest = both.map { max(Double($0.picture.width), Double($0.picture.height)) - 2 * $0.margin }.max() ?? 1
                    let fits = max(1, min(nominal, Int(Double(layout.cell) / max(widest, 1))))
                    for k in pair..<pair + 2 where drawn[k] != nil && drawn[k]!.enlarged > 0 { drawn[k]!.enlarged = fits }
                }
            }
            for (k, column) in columns.enumerated() {
                let look = looks[column.look]
                let box = layout.cell(member: m, column: k), band = layout.band(member: m, column: k)
                ctx.setFillColor(rgb(look.ground.color))
                ctx.fill(flipped(box.union(band)))
                let ink = Style.lightness(look.ground.color) > 0.5 ? dark : light
                write(name, in: band, font: font(13), ink: ink)
                guard let cell = drawn[k] else {
                    write("no \(column.size?.form ?? "such") form", in: box, font: font(13), ink: ink)
                    continue
                }
                guard cell.enlarged > 0 else {
                    write("not drawn", in: box, font: font(13, bold: true), ink: ink)
                    continue
                }
                let pw = CGFloat(cell.picture.width * cell.enlarged), ph = CGFloat(cell.picture.height * cell.enlarged)
                let at = CGRect(x: box.midX - pw / 2, y: box.midY - ph / 2, width: pw, height: ph)
                ctx.saveGState()
                ctx.clip(to: flipped(box))
                ctx.interpolationQuality = cell.enlarged > 1 ? .none : .default
                ctx.draw(cell.picture, in: flipped(at))
                ctx.restoreGState()
            }
        }
        guard let sheet = ctx.makeImage() else { throw LivenError("could not make the cast sheet") }
        return (sheet, failures)
    }

    /// A picture of one clear pixel, standing for a cell that could not be drawn.
    static func blank() throws -> CGImage {
        guard let ctx = CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue), let image = ctx.makeImage() else {
            throw LivenError("could not make a blank cell")
        }
        return image
    }
}

/// What a sheet writes its words with, on a context whose layout counts down from the top.
struct SheetPen {
    let ctx: CGContext
    /// The sheet's height in pixels.
    let height: Int

    static let dark = CGColor(srgbRed: 0.08, green: 0.08, blue: 0.08, alpha: 1)
    static let light = CGColor(srgbRed: 0.96, green: 0.96, blue: 0.96, alpha: 1)

    static func font(_ size: CGFloat, bold: Bool = false) -> CTFont {
        FontCatalog.builtIn(postScript: bold ? "IBMPlexSans-Bold" : "IBMPlexSans")?.font(size) as CTFont? ?? FontCatalog.fallback(size) as CTFont
    }

    /// Core Graphics counts up from the bottom; the layout counts down from the top.
    func flipped(_ r: CGRect) -> CGRect { CGRect(x: r.minX, y: CGFloat(height) - r.maxY, width: r.width, height: r.height) }

    /// Writes `text` centered in `box` (from the top left), cut with an ellipsis where it is wider.
    func write(_ text: String, in box: CGRect, font: CTFont, ink: CGColor, centered: Bool = true) {
        let attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): ink,
        ]
        var line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
        if CTLineGetTypographicBounds(line, nil, nil, nil) > Double(box.width) - 8,
           let cut = CTLineCreateTruncatedLine(line, Double(box.width) - 8, .end, CTLineCreateWithAttributedString(NSAttributedString(string: "…", attributes: attributes))) {
            line = cut
        }
        var ascent: CGFloat = 0, descent: CGFloat = 0
        let width = CTLineGetTypographicBounds(line, &ascent, &descent, nil)
        let r = flipped(box)
        let x = centered ? r.minX + (r.width - CGFloat(width)) / 2 : r.minX
        ctx.textPosition = CGPoint(x: x, y: r.minY + (r.height - ascent - descent) / 2 + descent)
        CTLineDraw(line, ctx)
    }
}

extension CastSheet {
    /// A faces sheet: a style's face set drawn on several people at once, so a state or an expression is judged on
    /// each head it will be worn by and beside the others. A column is a member; a row is one state of one part,
    /// at its full amount over the neutral face, every other part at its neutral, and after the states a row is an
    /// expression. Each row is named at its left. A cell is the member's head drawn large: the member as a sprite
    /// `height` px tall, cropped to the square about the shapes of its part `head`, on the style's ground.
    public struct Faces {
        /// One row: a state of a part, or an expression.
        public struct Row: Equatable {
            /// The face key the row sets, `eyes`, `lids`, `brows` or `mouth`; nil for an expression.
            public let part: String?
            /// The state's name, or the expression's.
            public let name: String
            /// What the row is named at its left.
            public var label: String { part.map { "\($0) \(name)" } ?? name }
        }

        /// The people a faces sheet draws where none is named, and those Tooled adds, whose faces are their own.
        public static let people = ["adult", "kid", "elder", "lady", "face"]
        public static let tooledPeople = ["gent", "grandpa"]

        /// The members a sheet in `look` draws where none is named.
        public static func standard(look: String) -> [String] { people + (look == "tooled" ? tooledPeople : []) }

        /// The height each member is drawn at before its head is cut out.
        public static let height = 480.0
        /// The name the sheet gives a state's row as an expression of its own.
        static let stateExpression = "sheet-state"
        /// A family and the face key that sets both its sides.
        static let keys: [(family: FaceSet.Family, key: String)] = [(.eyes, "eyes"), (.lid, "lids"), (.brow, "brows"), (.mouth, "mouth")]

        public let look: Style
        public let cast: StyleCast
        public let set: FaceSet
        /// The members drawn, in order.
        public let names: [String]
        public let rows: [Row]
        public let styles: URL?
        public let layout: Layout

        /// The rows of `set`: each family's states by name, the eyes', the lids', the brows' and the mouth's, then
        /// the expressions, `rest` first and the others by name.
        public static func rows(of set: FaceSet) -> [Row] {
            let states = keys.flatMap { pair in set.states(of: pair.family).map { Row(part: pair.key, name: $0) } }
            let expressions = set.expressions.sorted { ($0 != FaceSet.rest ? 1 : 0, $0) < ($1 != FaceSet.rest ? 1 : 0, $1) }
            return states + expressions.map { Row(part: nil, name: $0) }
        }

        /// A faces sheet of `members` in `look`, read with `styles` the styles folder; with no members, the people of
        /// `standard(look:)`. Refused for a look that does not load, one with no face set and a name its cast lacks.
        public init(look name: String, members: [String] = [], styles: URL? = nil) throws {
            let look = try Style.load(name: name, dir: styles, overrides: [:])
            let cast = StyleCast(style: look)
            self.look = look
            self.cast = cast
            self.set = try FaceSet.find(named: nil, style: look, styles: styles)
            self.names = try CastSheet.select(.names(members.isEmpty ? Self.standard(look: look.name) : members), casts: [(name, cast)])
            self.rows = Self.rows(of: set)
            self.styles = styles
            self.layout = Layout(members: names.count, rows: rows.count, states: rows.filter { $0.part != nil }.count)
        }

        /// Where everything on a faces sheet stands, in pixels from its top left: the head, a band of the members'
        /// names, then the rows, each a label and a cell a member, the expressions after a wider gap.
        public struct Layout: Equatable {
            public let members: Int, rows: Int
            /// How many of the rows are states; the rest, after them, are expressions.
            public let states: Int
            public let cell = 200, label = 168, gutter = 12, head = 44, band = 28

            public init(members: Int, rows: Int, states: Int) {
                self.members = members
                self.rows = rows
                self.states = states
            }

            public var top: Int { head + band + gutter }
            public var width: Int { gutter + label + members * (cell + gutter) }
            public var height: Int { top + rows * (cell + gutter) + (states > 0 && states < rows ? 2 * gutter : 0) }

            private func y(row: Int) -> Int { top + row * (cell + gutter) + (states > 0 && row >= states ? 2 * gutter : 0) }

            /// The box of row `row`'s cell of member `member`.
            public func cell(row: Int, member: Int) -> CGRect {
                CGRect(x: gutter + label + member * (cell + gutter), y: y(row: row), width: cell, height: cell)
            }

            /// The box row `row` is named in, at its left.
            public func label(row: Int) -> CGRect { CGRect(x: gutter, y: y(row: row), width: label, height: cell) }

            /// The box member `member` is named in, over its column.
            public func band(member: Int) -> CGRect {
                CGRect(x: gutter + label + member * (cell + gutter), y: head, width: cell, height: band)
            }
        }

        /// Member `name`'s head in `row`: the picture, and the point of it, in its pixels from the top left, that
        /// stands at the cell's center.
        func draw(_ name: String, _ row: Row) throws -> (picture: CGImage, center: CGPoint) {
            guard let file = cast.file(named: name) else { throw LivenError("the cast of `\(look.name)` has no `\(name)`") }
            let state: [String: Any] = row.part.map { [Self.stateExpression: [$0: row.name]] } ?? [:]
            let drawing = try loadDrawing(castMember: file, style: look.name, styles: styles, size: Self.height,
                                          expression: row.part == nil ? row.name : Self.stateExpression, expressions: state)
            guard let head = drawing.box(ofPart: "head") else { throw LivenError("the cast member `\(name)` has no part `head` to draw its face on") }
            let scale = Double(layout.cell) / (1.12 * Double(max(head.width, head.height)))
            return (try drawing.image(at: 0, scale: scale, ground: false), CGPoint(x: head.midX * scale, y: head.midY * scale))
        }

        /// The sheet as one picture, and the members that could not be drawn, each once.
        public func image() throws -> (image: CGImage, failures: [Failure]) {
            let w = layout.width, h = layout.height
            guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
                throw LivenError("could not make a \(w) × \(h) faces sheet")
            }
            let pen = SheetPen(ctx: ctx, height: h)
            ctx.setFillColor(CGColor(srgbRed: 0.5, green: 0.5, blue: 0.5, alpha: 1))
            ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
            let expressions = rows.count - layout.states
            let title = "\(look.name) — the face set `\(set.name)` on \(names.count == 1 ? "1 member" : "\(names.count) members"): "
                + "\(layout.states) \(layout.states == 1 ? "state" : "states") over the neutral face, then \(expressions) \(expressions == 1 ? "expression" : "expressions")"
            pen.write(title, in: CGRect(x: layout.gutter, y: 0, width: w - 2 * layout.gutter, height: layout.head), font: SheetPen.font(18, bold: true), ink: SheetPen.dark, centered: false)
            for (m, name) in names.enumerated() {
                pen.write(name, in: layout.band(member: m), font: SheetPen.font(13, bold: true), ink: SheetPen.dark)
            }
            let ink = Style.lightness(look.ground.color) > 0.5 ? SheetPen.dark : SheetPen.light
            var failures: [Failure] = []
            for (r, row) in rows.enumerated() {
                pen.write(row.label, in: layout.label(row: r), font: SheetPen.font(15, bold: row.part == nil), ink: SheetPen.dark, centered: false)
                for (m, name) in names.enumerated() {
                    let box = layout.cell(row: r, member: m)
                    ctx.setFillColor(rgb(look.ground.color))
                    ctx.fill(pen.flipped(box))
                    // A member that failed once fails in every row for the same reason, and is said once.
                    guard !failures.contains(where: { $0.member == name }) else { continue }
                    do {
                        let cell = try draw(name, row)
                        let at = CGRect(x: box.midX - cell.center.x, y: box.midY - cell.center.y, width: CGFloat(cell.picture.width), height: CGFloat(cell.picture.height))
                        ctx.saveGState()
                        ctx.clip(to: pen.flipped(box))
                        ctx.draw(cell.picture, in: pen.flipped(at))
                        ctx.restoreGState()
                    } catch {
                        failures.append(Failure(member: name, look: look.name, reason: "\(error)"))
                        pen.write("not drawn", in: box, font: SheetPen.font(13, bold: true), ink: ink)
                    }
                }
            }
            guard let sheet = ctx.makeImage() else { throw LivenError("could not make the faces sheet") }
            return (sheet, failures)
        }
    }
}

extension Scene {
    /// The box about the shapes of the part `part` of a cast member drawn alone, in the frame's pixels from its top
    /// left at the drawing's start; nil for a member with no such part, or none of whose shapes there has an outline.
    func box(ofPart part: String) -> CGRect? {
        guard let use = groups.firstIndex(where: { $0.castMember != nil }),
              let g = groups.firstIndex(where: { $0.name == CastMembers.scoped(part, in: groups[use].name) }) else { return nil }
        var box = CGRect.null
        for (n, a) in actors.enumerated() where within(a, g) {
            guard let outline = frameOutline(n, 0)?.path.boundingBoxOfPath, !outline.isNull, !outline.isInfinite else { continue }
            box = box.union(outline)
        }
        return box.isNull ? nil : box
    }
}
