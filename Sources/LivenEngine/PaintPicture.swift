import CoreGraphics
import Foundation
import IOSurface
import Metal
import simd

/// One picture of a plan as the painter paints it, its stages methods over the picture's own state: the masks a run
/// of items is drawn inside (`enter`, `clip`), the marks (`marks`), a layer (`layer`), the sequence of groups
/// (`paintItems`), and the encoding (`encode` and the passes after it). Made for one call of `paint` and dropped
/// with it.
final class PaintPicture {
    unowned let painter: MetalPainter
    let plan: FramePlan
    let store: PaintStore
    /// Where the picture is painted onto in the place of a picture read back; the plan's pixels a side.
    let surface: IOSurface?
    let width: Int, height: Int
    /// Pixels a side painted for each pixel of the picture.
    let by: Int
    let start: UInt64

    var device: MTLDevice { painter.device }
    var blank: MTLTexture { painter.blank }

    // MARK: What one pass draws

    /// What one pass draws: its vertices, its rows of the slot table, its calls, and the lines its strokes widened
    /// on the picture are laid out from.
    final class Stream {
        var vertices: [PaintVertex] = [], slots: [PaintSlot] = [], draws: [MetalPainter.Draw] = []
        var lines: [PaintLine] = []

        /// A run that follows the last one in the buffer, under its textures and its scissor, is one call with it.
        func add(_ draw: MetalPainter.Draw) {
            if draw.mode == .paint || draw.mode == .cast || draw.mode == .soft || draw.mode == .light || draw.mode == .depth, let last = draws.last, last.mode == draw.mode, last.kept == draw.kept, last.stencil == draw.stencil, last.texture === draw.texture, last.layer == draw.layer, last.blurred == draw.blurred,
               last.scissor == draw.scissor, last.first + last.count == draw.first, last.page == nil || draw.page == nil || last.page == draw.page {
                draws[draws.count - 1].count += draw.count
                draws[draws.count - 1].page = last.page ?? draw.page
            } else {
                draws.append(draw)
            }
        }

        /// A mesh's triangles under `slot`, as the call `draw` says but for where its vertices are.
        /// With `lines`, the index of the first of the mesh's `PaintLine`s in this stream, the row reads them.
        func add(_ mesh: [Tessellator.Point], _ slot: PaintSlot, _ draw: MetalPainter.Draw, lines first: Int? = nil) {
            if mesh.isEmpty { return }
            let n = UInt32(slots.count)
            var slot = slot
            if let first {
                slot.flags |= PaintSlot.line
                slot.lineDelta = Int32(first - vertices.count)
            }
            slots.append(slot)
            var draw = draw
            draw.first = vertices.count
            draw.count = mesh.count
            add(draw)
            for p in mesh { vertices.append(PaintVertex(x: p.x, y: p.y, slot: n)) }
        }

        /// `rect` as two triangles under `slot`.
        func quad(_ rect: CGRect, _ slot: PaintSlot, _ draw: MetalPainter.Draw) {
            let n = UInt32(slots.count)
            slots.append(slot)
            var draw = draw
            draw.first = vertices.count
            draw.count = 6
            add(draw)
            let x0 = Float(rect.minX), y0 = Float(rect.minY), x1 = Float(rect.maxX), y1 = Float(rect.maxY)
            vertices += [
                PaintVertex(x: x0, y: y0, slot: n), PaintVertex(x: x1, y: y0, slot: n), PaintVertex(x: x0, y: y1, slot: n),
                PaintVertex(x: x1, y: y0, slot: n), PaintVertex(x: x1, y: y1, slot: n), PaintVertex(x: x0, y: y1, slot: n),
            ]
        }
    }

    /// How a shape's own space reaches the picture: the row's place, which the shader reads, and the whole way to the
    /// picture's pixels. Flat, the row goes straight to the pixels and is the whole way; under a camera the row goes
    /// to the plan's space and the frame's `world` takes it on.
    struct Through {
        var row: simd_float4x4
        var total: Transform3
        /// The shape's space to the plan's.
        var place: Transform3
    }

    /// The masks a run of items is drawn inside are painted before the main pass, into a cell of a clip texture's
    /// page: each mask counted in the page's stencil, then the cell filled where the count is all of them, so the
    /// cell holds how much of each pixel is inside every mask. A mark of the run multiplies by that, which is how
    /// Core Graphics applies a clip: by a pixel's coverage, not by which of its samples a mask and a mark share.
    struct Cell {
        var page: Int
        /// The cell's corner in its page, and the rect of the picture it holds, both in the picture's pixels.
        var x: Int, y: Int
        var rect: CGRect
    }

    enum Inside {
        /// No mask.
        case open
        case cell(Cell)
        /// Masks that leave nothing of the picture.
        case nothing
    }

    struct Page {
        var draws: [MetalPainter.Draw] = []
        /// Where the next cell goes: along a shelf as tall as its tallest cell.
        var x = 0, y = 0, shelf = 0
        var height = 0
        /// A page as large as the picture, each cell at its own place in the picture: a cell painted to be kept,
        /// which must come out the same wherever a page of the picture's own would have put it, since an outline
        /// moved to another place in a page falls on its samples a little otherwise.
        var aligned = false
        var rects: [CGRect] = []
    }

    // MARK: The picture's state

    /// The main pass's.
    let body = Stream()
    var tessellating = 0.0
    /// The meshes the picture asks the tessellation cache for, cut and found apart.
    var asked = TessellationCache.Asked()
    /// A row of the ramp texture for each gradient the picture names.
    var rampOf: [ObjectIdentifier: UInt32] = [:], ramps: [UInt8] = []
    /// A pixel of the picture is `by` pixels a side of what is painted, which is what an outline is flattened for.
    let deviceScale: Double
    let world: Transform3

    var pages: [Page] = [], cells = 0
    /// The page the next cell of the picture's own goes in.
    var packed: Int?
    var maskVertices: [PaintVertex] = [], maskSlots: [PaintSlot] = []
    /// A page is as wide as the picture and at most four pictures tall, or as tall as a texture may be.
    let pageMost: Int
    var run: (item: FramePlan.Item, inside: Inside)?
    /// Every set of masks the picture has painted a cell for, with the cell.
    var entered: [(item: FramePlan.Item, inside: Inside)] = []
    /// The store's pages of kept cells this picture reads, a cell's `page` counting them down from -1, and the cells
    /// it paints into them: each painted in a page of the picture's own and then copied across.
    let keeping: PaintStore.View?
    var restPages: [MTLTexture] = []
    /// The world the store's cells are asked under: the picture's, under a camera; nil flat.
    let clipWorld: Transform3?
    var fresh: [(key: PaintStore.ClipKey, cell: PaintStore.ClipCell, from: Cell)] = []

    /// The layers of the picture, each flattened in a cell of a page before the main pass. A page is measured in the
    /// picture's pixels and painted, as the picture is, `by` texels a side to each.
    var atlas: LayerAtlas
    var layerPages: [Stream] = []
    /// The cells of each page whose coverage is blurred for a soft shadow, with how far.
    var softs: [[(cell: CGRect, sigma: Double)]] = []
    /// The target of the shadows' amount, where the picture holds a soft shadow.
    var shade: (color: MTLTexture, resolved: MTLTexture)?
    /// The kept depth and the reduced picture, where the picture is blurred about a camera's focus.
    var focusTargets: MetalPainter.Focusing?
    let whole: CGRect
    /// While an item's marks are made to be kept, each row that is a mark's shadow, with how solid its mark is.
    var castLog: [(slot: Int, alpha: Float)]?

    /// What this picture changes in its copy of the store's slot table: the rows drawn inside a cell of masks, and
    /// the shadows' rows where the ground stands otherwise than when they were written.
    var clipPatches: [(rows: Range<Int>, cell: Cell)] = [], castPatches: [(row: Int, color: SIMD4<Float>)] = []
    /// And the rows of what the Stage is moving, each with the affine it takes in the picture's pixels, or seen
    /// through a camera, the transform it takes in the plan's space.
    var movePatches: [(rows: Range<Int>, by: CGAffineTransform)] = []
    var deepMovePatches: [(rows: Range<Int>, by: Transform3)] = []
    var keptTriangles = 0, keptRows = 0
    var painted = (direct: 0, layered: 0, kept: 0)
    /// In a flat picture, each band of surfaces' depth as a function of the frame's z: `offset + scale · z`, within
    /// its own share of the depth range (`settleBands(_:)`).
    var bands: [Int: (scale: Double, offset: Double)] = [:]
    /// The surface draws the main pass issued.
    var surfaceDraws = 0, surfaceTriangles = 0
    /// The casters drawn into the light's picture, and that picture, where the picture holds a lit surface.
    var lightDraws = 0
    var light: LightShade.Picture?
    /// The light's picture this picture drew, not kept, with what it saw: kept once the picture is committed.
    var freshLight: (seen: LightShade.Seen, picture: LightShade.Picture)?
    /// Whether the picture draws an edge line (`asksForLines`), set before its items are painted; the paint of each
    /// surface it numbered, the number less one; the depth its main pass kept, where something after that pass reads
    /// it; and the surfaces drawn into its numbers.
    var drawsLines = false
    var numbered: [SurfacePaint] = []
    var keptDepth: MTLTexture?
    var numberDraws = 0
    /// For a test: the numbers read back once the picture is done, and the texture they are read into meanwhile.
    var readsNumbers = false
    var numbersReading: MTLTexture?
    var numbersRead: (width: Int, height: Int, values: [UInt32])?

    /// The ramps of the picture's gradients, made before the passes that read them.
    var rampTexture: MTLTexture

    init(painter: MetalPainter, plan: FramePlan, store: PaintStore, surface: IOSurface?) throws {
        self.painter = painter
        self.plan = plan
        self.store = store
        self.surface = surface
        width = plan.pixels.width
        height = plan.pixels.height
        guard width > 0, height > 0 else { throw LivenError("a picture is at least one pixel a side, not \(width) × \(height)") }
        by = try painter.factor(width, height)
        start = PaintTiming.now()
        deviceScale = Tessellator.stretch(plan.toPixels) * Double(by)
        world = plan.world
        pageMost = max(height, min(MetalPainter.side / by, 4 * height))
        keeping = plan.view
        clipWorld = plan.deep ? plan.world : nil
        if let keeping { store.settleClips(world: clipWorld, in: keeping.set) }
        atlas = LayerAtlas(side: MetalPainter.layerPage / by)
        whole = CGRect(x: 0, y: 0, width: width, height: height)
        rampTexture = painter.blank
    }

    // MARK: Ramps and places

    func ramp(_ gradient: CGGradient) throws -> UInt32 {
        if let row = rampOf[ObjectIdentifier(gradient)] { return row }
        let row = UInt32(rampOf.count)
        ramps += try MetalPainter.ramp(of: gradient)
        rampOf[ObjectIdentifier(gradient)] = row
        return row
    }

    func through(_ place: Transform3) -> Through {
        if plan.deep { return Through(row: MetalPainter.float(place.matrix), total: world * place, place: place) }
        let m = place.flattened.concatenating(plan.toPixels)
        return Through(row: PaintSlot.place(m), total: Transform3(m), place: place)
    }

    /// How finely a shape's outlines are cut, for marks reaching `reach` of its space through `place`: flat, by the
    /// affine's stretch; under a camera, by the most it is stretched on screen at the reach's corners.
    func cutTolerance(_ place: Transform3, over reach: CGRect) -> Double {
        guard plan.deep else { return Tessellator.tolerance(for: place.flattened, deviceScale: deviceScale) }
        return Tessellator.tolerance(stretch: FramePlan.stretch(of: reach, through: world * place), deviceScale: Double(by))
    }

    // MARK: The masks

    func restPage(_ texture: MTLTexture) -> Int {
        if let i = restPages.firstIndex(where: { $0 === texture }) { return -(i + 1) }
        restPages.append(texture)
        return -restPages.count
    }

    func enter(_ item: FramePlan.Item) -> Inside {
        if let run, FramePlan.sameClips(run.item, item) { return run.inside }
        // Items apart in the picture's order that are drawn inside the same masks, as a union's many clipped shapes
        // are between the shapes it covers, read the one cell painted for the first of them.
        if let found = entered.first(where: { FramePlan.sameClips($0.item, item) && $0.item.clipsMoved == item.clipsMoved }) {
            run = found
            return found.inside
        }
        var inside = Inside.open
        defer {
            run = (item, inside)
            if !item.clips.isEmpty { entered.append((item, inside)) }
        }
        if item.clips.isEmpty { return inside }
        inside = .nothing
        // The masks of an item that has stopped have stopped too, so their coverage is kept with it.
        let key = keeping != nil && item.keep != nil && item.scissor == nil && !item.clipsMoved ? PaintStore.ClipKey(shapes: item.clips.map(\.shape), widths: item.clips.map(\.width)) : nil
        if let key, let keeping, let found = store.clipCell(key, in: keeping.set, world: clipWorld) {
            cells += 1
            inside = .cell(Cell(page: restPage(found.texture), x: found.x, y: found.y, rect: found.rect))
            return inside
        }
        // What of the picture every mask's box holds, inside the item's scissor.
        let m = through(item.clipSpace)
        var rect = CGRect(x: 0, y: 0, width: width, height: height)
        if let scissor = item.scissor { rect = rect.intersection(scissor.integral) }
        for mask in item.clips {
            let box = mask.box
            guard !box.isNull, !box.isInfinite, !rect.isNull else { return inside }
            rect = rect.intersection(plan.pixelBox(box, through: m.total).integral)
        }
        guard !rect.isNull, rect.width >= 1, rect.height >= 1 else { return inside }
        let w = Int(rect.width), h = Int(rect.height)
        var reserved: PaintStore.ClipCell?
        if key != nil, let keeping {
            reserved = store.reserveClip(width: w, height: h, pageWidth: width, pageHeight: pageMost, by: by, in: keeping.set, world: clipWorld, device: device)
            reserved?.rect = rect
        }
        let p: Int, cell: Cell
        if reserved != nil {
            if let free = pages.firstIndex(where: { page in page.aligned && !page.rects.contains { $0.intersects(rect) } }) {
                p = free
            } else {
                pages.append(Page(height: height, aligned: true))
                p = pages.count - 1
            }
            pages[p].rects.append(rect)
            cell = Cell(page: p, x: Int(rect.minX), y: Int(rect.minY), rect: rect)
        } else {
            var q = packed ?? pages.count
            if q == pages.count { pages.append(Page()) }
            if pages[q].x + w > width {
                pages[q].y += pages[q].shelf
                pages[q].x = 0
                pages[q].shelf = 0
            }
            if pages[q].y + h > pageMost {
                pages.append(Page())
                q = pages.count - 1
            }
            packed = q
            p = q
            cell = Cell(page: p, x: pages[p].x, y: pages[p].y, rect: rect)
            pages[p].x += w
            pages[p].shelf = max(pages[p].shelf, h)
            pages[p].height = max(pages[p].height, cell.y + h)
        }
        cells += 1
        let area = CGRect(x: cell.x, y: cell.y, width: w, height: h)
        let began = PaintTiming.now()
        let tolerance = cutTolerance(item.clipSpace, over: item.clips.reduce(CGRect.null) { $0.union($1.box) })
        for (level, mask) in item.clips.enumerated() {
            var slot = PaintSlot()
            slot.place = m.row
            slot.offset = SIMD2(Float(Double(cell.x) - rect.minX), Float(Double(cell.y) - rect.minY))
            let n = UInt32(maskSlots.count)
            maskSlots.append(slot)
            // Each part is counted at the mask's level where the count still stands at the level, so where parts
            // overlap the count rises once: the mask covers where any part does.
            for part in mask.parts {
                let mesh = TessellationCache.shared.fill(part.path, rule: part.rule, tolerance: tolerance, asked: &asked)
                if mesh.isEmpty { continue }
                pages[p].draws.append(MetalPainter.Draw(texture: blank, first: maskVertices.count, count: mesh.count, scissor: area, mode: .push, stencil: UInt32(level)))
                for point in mesh { maskVertices.append(PaintVertex(x: point.x, y: point.y, slot: n)) }
            }
        }
        tessellating += PaintTiming.since(began)
        let n = UInt32(maskSlots.count)
        maskSlots.append(MetalPainter.screenSlot())
        pages[p].draws.append(MetalPainter.Draw(texture: blank, first: maskVertices.count, count: 6, scissor: area, stencil: UInt32(item.clips.count)))
        let x0 = Float(area.minX), y0 = Float(area.minY), x1 = Float(area.maxX), y1 = Float(area.maxY)
        maskVertices += [
            PaintVertex(x: x0, y: y0, slot: n), PaintVertex(x: x1, y: y0, slot: n), PaintVertex(x: x0, y: y1, slot: n),
            PaintVertex(x: x1, y: y0, slot: n), PaintVertex(x: x1, y: y1, slot: n), PaintVertex(x: x0, y: y1, slot: n),
        ]
        if let key, let reserved {
            fresh.append((key, reserved, cell))
            inside = .cell(Cell(page: restPage(reserved.texture), x: reserved.x, y: reserved.y, rect: rect))
        } else {
            inside = .cell(cell)
        }
        return inside
    }

    /// A slot inside a run's masks reads their cell.
    func clip(_ slot: inout PaintSlot, _ cell: Cell?) {
        guard let cell else { return }
        slot.flags |= PaintSlot.clipped
        slot.clip = SIMD4(Float(cell.rect.minX), Float(cell.rect.minY), Float(cell.rect.width), Float(cell.rect.height))
        slot.clipAt = SIMD2(Float(cell.x * by), Float(cell.y * by))
    }

    // MARK: The marks

    /// Marks under slots that take them from the shape's own space through `m` to the picture's pixels and on by
    /// `shift`, at `opacity`, in each mark's color or its gradient across the mark's box. A mark's triangles never
    /// overlap one another, so one mark at any alpha, and several at an alpha of 1, are what a flattened layer would
    /// show. With `shadow`, which is hard, each mark's triangles go down a second time before it, moved by the
    /// shadow's offset in the shadow's color.
    func marks(_ ops: [PaintOp], of source: FramePlan.Source, through m: Through, tolerance: Double, opacity: Double, shift: SIMD2<Float>, shadow: PaintShadow?, scissor: CGRect?, cell: Cell?, into s: Stream, flattening: Bool) throws {
        let blank = self.blank
        // How many masks the operations have opened, counted in the pass's own stencil, innermost last.
        var level = 0
        var opened: [[Tessellator.Point]] = []
        // A mesh in no color: what a mask is counted by.
        func mask(_ mesh: [Tessellator.Point], _ mode: MetalPainter.Draw.Mode) {
            var slot = PaintSlot()
            slot.place = m.row
            slot.offset = shift
            slot.color = SIMD4(0, 0, 0, 0)
            s.add(mesh, slot, MetalPainter.Draw(texture: blank, first: 0, count: 0, scissor: scissor, mode: mode, stencil: UInt32(level)))
        }
        var i = 0
        while i < ops.count {
            let op = ops[i]
            i += 1
            let began = PaintTiming.now()
            let mesh: [Tessellator.Point], ink: Fill, size: CGSize
            // A stroke widened on the picture: where its lines begin in the stream, and its line units' size.
            var lines: Int?, lineScale: Float = 1
            switch op {
            case let .fill(path, rule, paint, box):
                mesh = TessellationCache.shared.fill(path, rule: rule, tolerance: tolerance, asked: &asked)
                ink = paint
                size = box
            case let .stroke(path, style, paint, box, lineSpace) where plan.deep && !style.narrows:
                let made = TessellationCache.shared.screenStroke(path, style, lineSpace: lineSpace, tolerance: tolerance, asked: &asked)
                mesh = made.points
                lines = s.lines.count
                s.lines += made.lines
                lineScale = Float((m.place * Transform3(lineSpace ?? .identity)).planeStretch)
                ink = paint
                size = box
            case let .stroke(path, style, paint, box, lineSpace):
                mesh = TessellationCache.shared.stroke(path, style, lineSpace: lineSpace, tolerance: tolerance, asked: &asked)
                ink = paint
                size = box
            case let .beginClip(path, rule):
                // One more mask, in the shape's own space, inside the item's own.
                let mesh = TessellationCache.shared.fill(path, rule: rule, tolerance: tolerance, asked: &asked)
                tessellating += PaintTiming.since(began)
                mask(mesh, .push)
                opened.append(mesh)
                level += 1
                try MetalPainter.checkClips(level, source)
                continue
            case .endClip:
                guard let mesh = opened.popLast() else { throw LivenError("\(source) ends a clip it did not begin") }
                mask(mesh, .pop)
                level -= 1
                continue
            case let .beginLayer(inner, cast):
                // Everything up to the layer's own end is flattened and set down here, among the marks about it.
                var depth = 1, j = i
                while j < ops.count {
                    if case .beginLayer = ops[j] { depth += 1 }
                    if case .endLayer = ops[j] {
                        depth -= 1
                        if depth == 0 { break }
                    }
                    j += 1
                }
                guard j < ops.count else { throw LivenError("\(source) begins a layer it does not end") }
                guard !flattening else { throw LivenError("the GPU painter cannot yet paint a layer inside a layer, which \(source) asks for") }
                try layer(Array(ops[i ..< j]), of: source, through: m, tolerance: tolerance, opacity: inner * opacity, shadow: cast, scissor: scissor, level: level, cell: cell, into: s)
                i = j + 1
                continue
            case .endLayer:
                throw LivenError("\(source) ends a layer it did not begin")
            case let .surface(mesh, paint):
                guard !flattening else { throw LivenError("the GPU painter never flattens a surface, and \(source) asks for it") }
                surface(mesh, paint, through: m, opacity: opacity, scissor: scissor, level: level, cell: cell, into: s)
                continue
            case let .image(image, rect, tint, alpha):
                // The picture across its rect, the right way up; with a tint, the tint wherever the picture has
                // alpha.
                let rect = rect.standardized
                guard rect.width > 0, rect.height > 0, alpha > 0 else { continue }
                guard shadow == nil else { throw LivenError("the GPU painter casts a picture's shadow from a layer, and \(source) asks for it directly") }
                var slot = PaintSlot()
                clip(&slot, cell)
                slot.place = m.row
                slot.offset = shift
                slot.g0 = SIMD2(Float(rect.minX), Float(rect.minY))
                slot.g1 = SIMD2(Float(rect.width), Float(rect.height))
                if let tint {
                    slot.kind = PaintSlot.tinted
                    slot.color = MetalPainter.flat(tint, opacity: alpha * opacity)
                } else {
                    slot.kind = PaintSlot.image
                    let o = Float(alpha * opacity)
                    slot.color = SIMD4(o, o, o, o)
                }
                s.quad(rect, slot, MetalPainter.Draw(texture: try painter.texture(of: image), first: 0, count: 0, scissor: scissor, stencil: UInt32(level), page: cell?.page))
                continue
            }
            tessellating += PaintTiming.since(began)
            if mesh.isEmpty { continue }
            var slot = PaintSlot()
            clip(&slot, cell)
            slot.place = m.row
            slot.offset = shift
            slot.lineScale = lineScale
            switch ink {
            case let .color(color):
                slot.color = MetalPainter.flat(color, opacity: opacity)
                slot.kind = PaintSlot.flat
            case let .gradient(gradient, colors):
                // The ramp's texels hold the stops' own alpha; the slot's color is the item's.
                let o = Float(opacity)
                slot.color = SIMD4(o, o, o, o)
                slot.ramp = try ramp(colors)
                if gradient.radial {
                    slot.kind = PaintSlot.radial
                    slot.g0 = SIMD2(Float(max(size.width, 1e-9) / 2), Float(max(size.height, 1e-9) / 2))
                } else {
                    let line = gradient.ends(w: size.width, h: size.height)
                    slot.kind = PaintSlot.linear
                    slot.g0 = SIMD2(Float(line.start.x), Float(line.start.y))
                    slot.g1 = SIMD2(Float(line.end.x), Float(line.end.y))
                }
            }
            let draw = MetalPainter.Draw(texture: blank, first: 0, count: 0, scissor: scissor, stencil: UInt32(level), page: cell?.page)
            if let shadow, shadow.color.w > 0 {
                // The shadow of a mark in one color is the mark's own triangles, as dark as the mark is solid.
                guard case .color = ink, shadow.blur == 0 else { throw LivenError("the GPU painter casts only a hard shadow of a mark in one color directly, and \(source) asks for another") }
                var cast = slot
                cast.kind = PaintSlot.flat
                cast.flags |= PaintSlot.cast
                cast.color = shadow.color * slot.color.w
                cast.offset = shift + SIMD2(Float(shadow.dx), Float(shadow.dy))
                castLog?.append((s.slots.count, slot.color.w))
                var casting = draw
                casting.mode = shadow.light ? .light : .cast
                s.add(mesh, cast, casting, lines: lines)
            }
            s.add(mesh, slot, draw, lines: lines)
        }
        guard opened.isEmpty else { throw LivenError("\(source) begins a clip it does not end") }
    }

    /// A surface's draws: one that writes its depth as it paints where it is opaque; where it fades, one into depth
    /// alone and then one in color where it is nearest, so its far side never shows through it; and art laid on
    /// a surface, one in color over it, writing none. Inside an item's masks it reads their cell as a mark does, and
    /// is drawn nowhere outside them.
    func surface(_ mesh: SurfaceMesh, _ paint: SurfacePaint, through m: Through, opacity: Double, scissor: CGRect?, level: Int, cell: Cell? = nil, into s: Stream) {
        // A surface with baked shapes is drawn from its morph's rest mesh, whose buffers its shapes are made against.
        let mesh = paint.morph?.base ?? mesh
        var row = PaintSurfaceRow()
        if plan.deep {
            row.place = MetalPainter.float(m.total.matrix)
        } else {
            // The frame's z kept, which the surface's band is read along.
            row.place = MetalPainter.float((Transform3(plan.toPixels) * m.place).matrix)
            row.flags |= PaintSurfaceRow.flat
            let band = bands[paint.band] ?? (0, 0.5)
            row.depthScale = Float(band.scale)
            row.depthOffset = Float(band.offset)
        }
        row.color = MetalPainter.flat(paint.color, opacity: opacity)
        if paint.art { row.flags |= PaintSurfaceRow.art }
        row.number = number(paint)
        if let inside = paint.inside {
            let c = MetalPainter.flat(inside, opacity: opacity)
            func byte(_ v: Float) -> UInt32 { UInt32((min(max(v, 0), 1) * 255).rounded()) }
            row.inside = byte(c.x) | byte(c.y) << 8 | byte(c.z) << 16 | byte(c.w) << 24
        }
        if let cut = paint.cut { row.cut = SIMD4(Float(cut.x), Float(cut.y), Float(cut.z), Float(cut.w)) }
        if let press = paint.press, press.give > 0 {
            row.floor = SIMD4(Float(press.floor.x), Float(press.floor.y), Float(press.floor.z), Float(press.floor.w))
            row.press = Float(press.give)
            row.pressBand = Float(press.band)
            row.pressShare = Float(press.share)
        }
        // Every ramp as long as the surface's own, a short one carried on in its last tone.
        let tones = paint.shade == nil ? 1 : min(2 + paint.deeper.count, SurfacePaint.mostTones)
        // The last of them for hollows alone: the light steps the surface through the rest, as `SurfaceTone` reads it.
        let tone = SurfaceTone(paint: paint, mesh: mesh)
        func ramp(_ colors: [CGColor]) -> [SIMD4<Float>] {
            guard let last = colors.last else { return [] }
            return (0 ..< tones).map { MetalPainter.flat($0 < colors.count ? colors[$0] : last, opacity: opacity) }
        }
        if let pattern = paint.pattern, pattern.count > 0, !pattern.ramp.isEmpty {
            row.patternKind = pattern.kind.rawValue
            row.patternCount = Float(pattern.count)
            row.patternTurn = Float(pattern.turn)
            row.setPattern(ramp(pattern.ramp))
        }
        if paint.shade != nil || paint.lit != nil {
            // The mesh's normals carried into the world by the inverse transpose of its turn and stretch, so a
            // stretched mesh keeps its step, and its light, square to the light.
            row.normals = Self.normals(of: paint.toWorld)
            let l = paint.light.vector, length = simd_length(l)
            let unit = length > 0 ? l / length : SIMD3(0, 0, 1)
            row.light = SIMD4(Float(unit.x), Float(unit.y), Float(unit.z), 0)
        }
        var fills: [PaintFillLight] = []
        if let lit = paint.lit {
            // The lit finish: its one color lit smooth in linear light, its sky, scatter and highlight beside it.
            row.flags |= PaintSurfaceRow.lit
            row.world = MetalPainter.float(paint.toWorld.matrix)
            let sky = MetalPainter.flat(lit.sky, opacity: 1)
            row.sky = SIMD4(sky.x, sky.y, sky.z, Float(min(max(lit.ambient, 0), 1)))
            let tint = MetalPainter.flat(lit.scatterColor ?? paint.color, opacity: 1)
            row.scatter = SIMD4(tint.x, tint.y, tint.z, lit.scatterColor == nil ? 0 : Float(min(max(lit.scatter, 0), 1)))
            row.highlight = SIMD4(Float(min(max(lit.size, 0), 1)), Float(min(max(lit.strength, 0), 1)), Float(min(max(lit.occlusion, 0), 1)),
                                  Float(max(lit.soft, 0)))
            // Its bands, in the two fields the stepped tones use and a lit row reads no other way.
            row.tones = lit.bands >= 2 ? UInt32(min(lit.bands, 64)) : 0
            row.threshold = Float(min(max(lit.bandSoft, 0), 1))
            // Its sheen and its wet lobe, light rather than color, so art over it takes them too.
            row.wet = Float(min(max(lit.wet, 0), 1))
            let sheen = MetalPainter.flat(lit.sheenColor ?? CGColor(red: 1, green: 1, blue: 1, alpha: 1), opacity: 1)
            row.sheen = SIMD4(sheen.x, sheen.y, sheen.z, Float(min(max(lit.sheen, 0), 1)))
            func share(_ v: Double) -> Float { Float(v.isFinite ? min(max(v, 0), 1) : 0) }
            row.polish = SIMD4(share(lit.anisotropy), share(lit.coat), share(lit.coatSize), share(lit.fresnel))
            row.mirror = SIMD4(share(lit.reflection), Self.sourceRadians(lit.lightSize), 0, 0)
            // Its wear, read off its bend and open share; art keeps its color whole.
            if !paint.art {
                row.wear = SIMD4(share(lit.wear), lit.wearColor == nil ? 0 : 1, 0, 0)
                if let c = lit.wearColor {
                    let tone = MetalPainter.flat(c, opacity: 1)
                    row.wearColor = SIMD4(tone.x, tone.y, tone.z, 1)
                }
            }
            // Its variation, read in the surface's own space at rest; art keeps its color whole.
            if !paint.art {
                let mottle = lit.mottleSize > 0 ? min(max(lit.mottle, 0), 1) : 0
                let grain = lit.grainSize > 0 ? min(max(lit.grain, 0), 1) : 0
                row.variation = SIMD4(Float(mottle), Float(mottle > 0 ? 1 / lit.mottleSize : 0),
                                      Float(grain), Float(grain > 0 ? 1 / lit.grainSize : 0))
                if let way = lit.grainWay {
                    let v = way.vector, length = simd_length(v)
                    if length > 0 { row.grainWay = SIMD4(Float(v.x / length), Float(v.y / length), Float(v.z / length), 1) }
                }
                row.seed = lit.seed
                row.restToMember = MetalPainter.float(lit.restToMember.matrix)
            }
            fills = lit.fills.compactMap { f in
                let v = f.toward.vector, length = simd_length(v)
                guard length > 0, f.amount > 0 else { return nil }
                let c = MetalPainter.flat(f.color, opacity: 1)
                return PaintFillLight(toward: SIMD4(Float(v.x / length), Float(v.y / length), Float(v.z / length), Float(f.amount)),
                                      color: SIMD4(c.x, c.y, c.z, Self.sourceRadians(f.size)))
            }
            row.fills = UInt32(fills.count)
            row.tone = Float(min(max(lit.tone, 0), 1))
            // Its pattern's numbers ride the fill lights' buffer after them, two float4s to a light's place, so a
            // draw binds one buffer and two draws alike but for their meshes are told apart by it as by their lights.
            if !paint.art, let laid = lit.pattern {
                // A weave drawn as threads is fitted round the closed surface it lies on, so its seam meets.
                let pattern = laid.fitted(round: laid.kind == .weave && laid.fits ? mesh.widestRound : nil)
                row.patternLit = pattern.kind.rawValue
                row.patternPlace = pattern.onSurface ? 1 : 0
                row.patternSeed = pattern.seed
                row.patternWords = UInt32(pattern.words.count)
                row.patternWeights = SIMD4(Float(min(max(pattern.color, 0), 1)), Float(min(max(pattern.bump, 0), 1)), Float(min(max(pattern.gloss, 0), 1)), 0)
                let scale = pattern.scale > 0 && pattern.scale.isFinite ? pattern.scale : 1
                let turn = pattern.turn * .pi / 180
                row.patternLay = SIMD4(Float(cos(turn) / scale), Float(sin(turn) / scale), Float(pattern.round), 0)
                var words = pattern.words
                if words.count % 2 == 1 { words.append(SIMD4(0, 0, 0, 0)) }
                for k in stride(from: 0, to: words.count, by: 2) { fills.append(PaintFillLight(toward: words[k], color: words[k + 1])) }
            }
            // The surround's panels ride after the pattern's numbers, two fill lights' places each: the way toward the
            // panel and its brightness, its color, then the tangents of its half angles across and up.
            for p in lit.panels {
                let v = p.toward.vector, length = simd_length(v)
                guard length > 0, p.brightness > 0, p.width > 0, p.height > 0 else { continue }
                let c = MetalPainter.flat(p.color, opacity: 1)
                fills.append(PaintFillLight(toward: SIMD4(Float(v.x / length), Float(v.y / length), Float(v.z / length), Float(p.brightness)),
                                            color: SIMD4(c.x, c.y, c.z, 0)))
                fills.append(PaintFillLight(toward: SIMD4(Float(tan(min(p.width, 179) * .pi / 360)), Float(tan(min(p.height, 179) * .pi / 360)), 0, 0),
                                            color: SIMD4(0, 0, 0, 0)))
                row.panels += 1
            }
        } else if let shade = paint.shade {
            // Two tones or more stepped by the light.
            row.flags |= PaintSurfaceRow.toned
            row.shade = MetalPainter.flat(shade, opacity: opacity)
            row.threshold = Float(paint.threshold)
            row.tones = UInt32(tone.tones)
            row.hollow = UInt32(tone.hollow)
            row.toneStart = UInt32(tone.start)
            row.shaded = UInt32(tone.shaded)
            // A row that reads cast shade finds its samples in the light's picture by their place in the world.
            if tone.shaded > 0 { row.world = MetalPainter.float(paint.toWorld.matrix) }
            row.setDeeper(ramp([paint.color, shade] + paint.deeper).dropFirst(2).map { $0 })
            if paint.smooth { row.flags |= PaintSurfaceRow.smooth }
            if let shine = paint.shine, tone.shineEdge <= 1 {
                row.shine = MetalPainter.flat(shine.color, opacity: opacity)
                row.shineEdge = Float(tone.shineEdge)
            }
        }
        // Bones all at rest bend nothing: the surface takes the plain path. Bones with no joints have no rows, and
        // are no bent draw; their carriers are read only where the mesh keeps its shares, else the surface is drawn
        // as its joints alone bend it.
        let moving = paint.bones.flatMap { $0.atRest ? nil : $0 }
        let bones = moving.flatMap { $0.rows.isEmpty ? nil : $0.rows }
        let carriers = moving.flatMap { !$0.carriers.isEmpty && mesh.carried != nil ? $0.carrierRows : nil }
        var draw = MetalPainter.Draw(texture: blank, first: 0, count: 0, scissor: scissor, stencil: UInt32(level))
        // What the light's picture places it by, for a surface that casts: art and a shadow on a floor cast none. One
        // drawn at less than its whole opacity casts as much shade as it is opaque (`LightShade`).
        let world = paint.casts && !paint.art ? MetalPainter.float(paint.toWorld.matrix) : nil
        if let cell {
            row.flags |= PaintSurfaceRow.clipped
            row.clip = SIMD4(Float(cell.rect.minX), Float(cell.rect.minY), Float(cell.rect.width), Float(cell.rect.height))
            row.clipAt = SIMD2(Float(cell.x * by), Float(cell.y * by))
            draw.page = cell.page
        }
        if paint.art {
            draw.mode = .onSurface
            draw.surface = .init(mesh: mesh, row: row, depthOnly: false, bones: bones, carriers: carriers, host: paint.host, morph: paint.morph, amounts: paint.amounts, fills: fills)
            if !paint.host.isEmpty { draw.surface?.hostCarriers = moving.flatMap { $0.carriers.isEmpty ? nil : $0.carrierRows } }
            draw.surface?.hostMorph = paint.hostMorph
            draw.surface?.hostAmounts = paint.hostAmounts
            s.add(draw)
        } else if row.color.w >= 1 {
            draw.mode = .solid
            draw.surface = .init(mesh: mesh, row: row, depthOnly: false, bones: bones, carriers: carriers, world: world, morph: paint.morph, amounts: paint.amounts, fills: fills)
            s.add(draw)
        } else {
            draw.mode = .solid
            draw.surface = .init(mesh: mesh, row: row, depthOnly: true, bones: bones, carriers: carriers, morph: paint.morph, amounts: paint.amounts, fills: fills)
            s.add(draw)
            draw.mode = .onSurface
            draw.surface = .init(mesh: mesh, row: row, depthOnly: false, bones: bones, carriers: carriers, world: world, morph: paint.morph, amounts: paint.amounts, fills: fills)
            s.add(draw)
        }
    }


    /// The eye a pass is told of, in the world: a perspective camera's point with w 1, else the way toward the viewer
    /// with w 0, an orthographic camera's or, for a flat plan with no camera, the flat lens's, straight out of the frame.
    static func eye(of camera: Camera?) -> SIMD4<Float> {
        guard let camera else { return SIMD4(0, 0, 1, 0) }
        switch camera.lens {
        case .perspective:
            let e = camera.eye.vector
            return SIMD4(Float(e.x), Float(e.y), Float(e.z), 1)
        case .orthographic:
            let back = -camera.axes.forward.vector
            return SIMD4(Float(back.x), Float(back.y), Float(back.z), 0)
        }
    }

    /// A light's source, the angle it subtends in degrees, as the lit fragment reads it: radians, held below a half
    /// turn, 0 for anything not a finite positive angle.
    static func sourceRadians(_ degrees: Double) -> Float {
        guard degrees.isFinite, degrees > 0 else { return 0 }
        return Float(min(degrees, 179) * .pi / 180)
    }

    /// The matrix that carries a mesh's normals into the world: the inverse transpose of the upper 3×3 of its
    /// place there, its fourth row and column zero.
    static func normals(of toWorld: Transform3) -> simd_float4x4 {
        let m = toWorld.matrix
        let upper = simd_double3x3(columns: (SIMD3(m.columns.0.x, m.columns.0.y, m.columns.0.z),
                                             SIMD3(m.columns.1.x, m.columns.1.y, m.columns.1.z),
                                             SIMD3(m.columns.2.x, m.columns.2.y, m.columns.2.z)))
        let n = simd_determinant(upper) == 0 ? upper : upper.inverse.transpose
        return MetalPainter.float(simd_double4x4(columns: (SIMD4(n.columns.0, 0), SIMD4(n.columns.1, 0), SIMD4(n.columns.2, 0), SIMD4(0, 0, 0, 0))))
    }

    // MARK: A layer

    /// Marks flattened: painted at an alpha of 1 into a cell of a layer page, then set down in `s` as one quad at
    /// `opacity`, texel on pixel, over their shadow, which is the cell's alpha, blurred where the shadow is soft, in
    /// the shadow's color at the shadow's offset. The cell holds what of the picture the marks reach, and for a soft
    /// shadow as far again as its blur spreads them.
    /// With `body` false only the shadow is set down, and the layer itself is not: a glow under the marks its item's
    /// shape paints for itself.
    func layer(_ ops: [PaintOp], of source: FramePlan.Source, through m: Through, tolerance: Double, opacity: Double, shadow: PaintShadow?, scissor: CGRect?, level: Int, cell: Cell?, into s: Stream, body: Bool = true) throws {
        guard !FramePlan.holdsSurface(ops) else { throw LivenError("the GPU painter never flattens a surface, and \(source) asks for it") }
        var box = CGRect.null, held = CGRect.null
        // Under a camera the layer's quads stand on the plane of what it holds, or where that plane cannot be read
        // off the picture, at the depth of the nearest corner of what it holds.
        var near = 0.0
        for op in ops {
            let reach = FramePlan.reach(of: [op])
            if reach.isNull { continue }
            held = held.union(reach)
            box = box.union(plan.pixelBox(reach, through: m.total))
            if plan.deep {
                for corner in [CGPoint(x: reach.minX, y: reach.minY), CGPoint(x: reach.maxX, y: reach.minY), CGPoint(x: reach.minX, y: reach.maxY), CGPoint(x: reach.maxX, y: reach.maxY)] {
                    let h = m.total.homogeneous(Point3(Double(corner.x), Double(corner.y), 0))
                    if h.w > 1e-6 { near = max(near, h.z / h.w) }
                }
            }
        }
        let depth = plan.deep ? (Self.depthPlane(m.total, over: held) ?? SIMD3(0, 0, near)) : nil
        let cast = shadow.flatMap { $0.color.w > 0 ? $0 : nil }
        let sigma = abs(cast?.blur ?? 0) * MetalPainter.shadowSigma
        let margin = sigma > 0 ? Int((3 * sigma).rounded(.up)) : 0
        // What falls outside the picture is kept only as far as its shadow could fall back into it.
        let dx = cast?.dx ?? 0, dy = cast?.dy ?? 0
        let limit = whole.insetBy(dx: -(abs(dx).rounded(.up) + Double(margin)), dy: -(abs(dy).rounded(.up) + Double(margin)))
        guard !box.isNull, box.width.isFinite, box.height.isFinite else { return }
        let rect = box.insetBy(dx: -2, dy: -2).integral.intersection(limit)
        guard !rect.isNull, rect.width >= 1, rect.height >= 1 else { return }
        let w = Int(rect.width) + 2 * margin, h = Int(rect.height) + 2 * margin
        let place = atlas.place(width: w, height: h)
        while layerPages.count <= place.page {
            layerPages.append(Stream())
            softs.append([])
        }
        // Where the marks stand in the page: inside the room left about them for the blur.
        let inner = CGRect(x: Double(place.x + margin), y: Double(place.y + margin), width: rect.width, height: rect.height)
        let shift = SIMD2<Float>(Float(inner.minX - rect.minX), Float(inner.minY - rect.minY))
        try marks(ops, of: source, through: m, tolerance: tolerance, opacity: 1, shift: shift, shadow: nil, scissor: inner, cell: nil, into: layerPages[place.page], flattening: true)

        let scale = Float(by)
        let low = SIMD2<Float>(Float(place.x), Float(place.y)) * scale, high = low + SIMD2<Float>(Float(w), Float(h)) * scale
        let draw = MetalPainter.Draw(texture: blank, first: 0, count: 0, scissor: scissor, stencil: UInt32(level), page: cell?.page, layer: place.page)
        if let cast {
            var slot = MetalPainter.screenSlot()
            // The shadow stands where what casts it stands: the plane's depth read back across its offset.
            if let depth { Self.stand(&slot, on: depth, shifted: (dx, dy)) }
            clip(&slot, cell)
            slot.kind = PaintSlot.shadow
            slot.color = cast.color * Float(opacity)
            slot.g0 = (shift - SIMD2<Float>(Float(dx), Float(dy))) * scale
            slot.g1 = low
            slot.spare = high
            var draw = draw
            if sigma > 0 {
                slot.flags |= PaintSlot.blurred
                draw.blurred = true
                // A glow is light, painted as it is cast; a shadow is counted, by the stencil's bit where it is hard
                // and by its amount where it is soft, but on a layer's page, whose picture is the layer's own, a soft
                // one is painted as it is cast.
                draw.mode = cast.light ? .light : layerPages.contains(where: { $0 === s }) ? .paint : .soft
                // Where the cast's texel takes it to its layer's: the offset in texels, as the shader reads it.
                slot.ramp = (Float(dx) * scale).bitPattern
                slot.pad = (Float(dy) * scale).bitPattern
                softs[place.page].append((CGRect(x: place.x, y: place.y, width: w, height: h), sigma))
            } else {
                draw.mode = cast.light ? .light : .cast
            }
            s.quad(rect.insetBy(dx: -Double(margin), dy: -Double(margin)).offsetBy(dx: dx, dy: dy).insetBy(dx: -1, dy: -1), slot, draw)
        }
        guard body else { return }
        var slot = MetalPainter.screenSlot()
        if let depth { Self.stand(&slot, on: depth, shifted: (0, 0)) }
        clip(&slot, cell)
        slot.kind = PaintSlot.layer
        let o = Float(opacity)
        slot.color = SIMD4(o, o, o, o)
        slot.g0 = shift * scale
        slot.g1 = low
        slot.spare = high
        s.quad(rect, slot, draw)
    }

    /// The depth of the plane `total` takes its shape's z = 0 to, as an affine function of the picture's pixels,
    /// `a x + b y + c`, read off three corners of `box`: a plane's depth is affine across the picture. Nil where the
    /// plane cannot be read so: a corner behind the eye, or the plane seen edge on.
    static func depthPlane(_ total: Transform3, over box: CGRect) -> SIMD3<Double>? {
        guard !box.isNull, box.minX.isFinite, box.minY.isFinite else { return nil }
        let w = max(box.width, 1), h = max(box.height, 1)
        var rows: [SIMD3<Double>] = [], depths: [Double] = []
        for (x, y) in [(box.minX, box.minY), (box.minX + w, box.minY), (box.minX, box.minY + h)] {
            let p = total.homogeneous(Point3(Double(x), Double(y), 0))
            guard p.w > 1e-6 else { return nil }
            rows.append(SIMD3(p.x / p.w, p.y / p.w, 1))
            depths.append(p.z / p.w)
        }
        let a = simd_double3x3(rows: rows)
        guard abs(a.determinant) > 1e-9 else { return nil }
        let plane = a.inverse * SIMD3(depths[0], depths[1], depths[2])
        return plane.x.isFinite && plane.y.isFinite && plane.z.isFinite ? plane : nil
    }

    /// A row already in the picture's pixels set to stand on `plane`, `a x + b y + c`, read at each pixel less
    /// `shifted`: the place's z row, which takes a pixel to its depth.
    static func stand(_ slot: inout PaintSlot, on plane: SIMD3<Double>, shifted: (Double, Double)) {
        slot.place.columns.0.z = Float(plane.x)
        slot.place.columns.1.z = Float(plane.y)
        slot.place.columns.3.z = Float(plane.z - plane.x * shifted.0 - plane.y * shifted.1)
    }

    // MARK: The sequence of groups

    /// Marks that are one color or a picture, with no mask or layer of their own, lie in the arena as they are; a
    /// gradient's ramp, a mask's count and a layer's cell are a picture's own.
    func lies(_ item: FramePlan.Item) -> Bool {
        guard case .direct = item.route else { return false }
        for op in item.ops {
            switch op {
            case .fill(_, _, .color, _), .stroke(_, _, .color, _, _), .image: continue
            default: return false
            }
        }
        return true
    }

    /// The items in the order their groups are painted, each marked where it ends a group whose marks are to write
    /// their depth before the next: under a camera, every group but the last, and the last too where the picture is
    /// blurred about a focus, which reads every depth. Under a camera the wholly opaque
    /// groups go first, far to near, and then the rest, far to near, so what fades or casts a shadow is painted
    /// against everything opaque behind it, which a plane's mean depth alone cannot promise; a group is deferred
    /// whole, so the written order on a plane is kept exactly, and so is a run of groups at one depth, deferred
    /// whole where any of it is not opaque, so planes that lie on one another keep their listed order too.
    func sequence() -> [(index: Int, ends: Bool)] {
        let view = plan.view
        // Nothing before the last item that hides everything under it is painted.
        var firstItem = 0
        for i in plan.items.indices.reversed() where !plan.deep {
            let item = plan.items[i]
            if item.stored ? (item.moved == nil && item.keep.flatMap { view?.kept($0) }?.covers ?? false) : plan.covers(item) {
                firstItem = i
                break
            }
        }
        // A surface kept whole is ordered by the corners of its own box in depth, as one that moves is.
        let reaching = { (item: FramePlan.Item) -> (place: Transform3, corners: [Point3])? in
            guard item.stored else { return (item.place, FramePlan.corners(of: item)) }
            guard let keep = item.keep, let kept = view?.kept(keep) else { return nil }
            let place = (item.moved ?? .identity) * kept.place
            if kept.marks == nil, let whole = kept.item, FramePlan.holdsSurface(whole.ops) { return (place, FramePlan.corners(of: whole)) }
            return (place, FramePlan.corners(of: kept.box))
        }
        let ordered = plan.keyedGroups(world: world, reaching: reaching).map { ($0.key, $0.indices.filter { $0 >= firstItem }) }.filter { !$0.1.isEmpty }
        var groups = ordered.map(\.1)
        if plan.deep {
            // Runs of groups at one depth, in order.
            var runs: [[[Int]]] = []
            for (k, (key, group)) in ordered.enumerated() {
                if k > 0, ordered[k - 1].0 == key { runs[runs.count - 1].append(group) } else { runs.append([group]) }
            }
            let whole = { (run: [[Int]]) in run.allSatisfy { $0.allSatisfy(self.opaque) } }
            groups = runs.filter(whole).flatMap { $0 } + runs.filter { !whole($0) }.flatMap { $0 }
        }
        // Under a camera, what a solid rect holding the whole picture hides is not painted, as flat it is not
        // painted before the last such rect.
        if plan.deep {
            groups = plan.unhidden(groups, rect: { item in
                guard item.stored else { return FramePlan.solidRect(item).map { ($0, item.place) } }
                guard item.opacity == 1, item.clips.isEmpty, item.scissor == nil, let keep = item.keep, let kept = view?.kept(keep), let rect = kept.rect else { return nil }
                return (rect, (item.moved ?? .identity) * kept.place)
            }, reaching: { reaching($0).map { ($0.place, $0.corners) } })
        }
        var sequence: [(index: Int, ends: Bool)] = []
        for (g, group) in groups.enumerated() {
            for (k, i) in group.enumerated() { sequence.append((i, plan.deep && (g < groups.count - 1 || plan.focus != nil || drawsLines) && k == group.count - 1)) }
        }
        return sequence
    }

    /// Whether item `i` is wholly opaque (`FramePlan.opaque(_:)`), a kept one by what the store says of it and the
    /// shadow it is cast with now.
    func opaque(_ i: Int) -> Bool {
        let item = plan.items[i]
        guard item.stored else { return FramePlan.opaque(item) }
        guard let keep = item.keep, let kept = plan.view?.kept(keep) else { return false }
        if kept.marks != nil { return kept.opaque && (item.shadow?.color.w ?? 0) <= 0 }
        guard var whole = kept.item else { return false }
        whole.shadow = item.shadow
        return FramePlan.opaque(whole)
    }

    /// Every item of the sequence into the main pass's stream, each group's marks drawn again after it, writing
    /// their depth where they are opaque: its masks counted and taken back as they were, so each stands at the count
    /// it was painted at.
    func paintItems() throws {
        // Where the group being painted began among the main pass's draws.
        var groupStart = body.draws.count
        // A picture that draws an edge line numbers its surfaces as it paints them, and its last group writes its
        // depth too, so a flat mark in front of a surface is no surface in its numbers.
        drawsLines = asksForLines()
        let order = sequence()
        settleBands(order)
        for (i, ends) in order {
            try paintItem(i)
            if ends {
                joinSurfaces(from: groupStart)
                // A surface wrote its depth as it painted, and is not drawn again; a shadow writes none, nor a glow,
                // light painted as it is cast.
                for var draw in body.draws[groupStart ..< body.draws.count] where draw.surface == nil && draw.mode != .cast && draw.mode != .soft && draw.mode != .light {
                    if draw.mode == .paint { draw.mode = .depth }
                    body.add(draw)
                }
                groupStart = body.draws.count
            }
        }
        joinSurfaces(from: groupStart)
    }

    /// A group of surfaces in as few draws as their rows allow. Where the group's draws from `start` on are all
    /// surfaces, those that paint solid, writing their depth, go first, since the depth buffer settles them whatever
    /// their order and what is laid over them is tested against them, and those under one row are one draw of their
    /// meshes joined (`SurfaceJoins`). The rest keep their order, and a run of them under one row is one draw. A bent
    /// surface is a draw of its own, joined with none, and art is joined only with art on its own host. A group
    /// holding any flat mark is left as it is. A picture painted from nothing and a warm one join alike, so the two
    /// are the same draws; the surfaces of resting things are the same meshes in every picture, joined once.
    func joinSurfaces(from start: Int) {
        let count = body.draws.count - start
        guard count > 1 else { return }
        let draws = Array(body.draws[start...])
        guard draws.allSatisfy({ $0.surface != nil }) else { return }
        func solid(_ d: MetalPainter.Draw) -> Bool {
            d.mode == .solid && !d.surface!.depthOnly && d.surface!.row.flags & PaintSurfaceRow.art == 0
        }
        /// Whether two draws paint alike but for their meshes.
        func alike(_ a: MetalPainter.Draw, _ b: MetalPainter.Draw) -> Bool {
            guard a.surface!.bones == nil, b.surface!.bones == nil, a.surface!.carriers == nil, b.surface!.carriers == nil, a.surface!.morph == nil, b.surface!.morph == nil, a.mode == b.mode, a.stencil == b.stencil, a.scissor == b.scissor, a.page == b.page,
                  a.surface!.depthOnly == b.surface!.depthOnly, a.surface!.host.map(\.id) == b.surface!.host.map(\.id), a.surface!.world == b.surface!.world,
                  a.surface!.fills == b.surface!.fills else { return false }
            var x = a.surface!.row, y = b.surface!.row
            return withUnsafeBytes(of: &x) { p in withUnsafeBytes(of: &y) { q in p.elementsEqual(q) } }
        }
        var runs: [(draw: MetalPainter.Draw, meshes: [SurfaceMesh])] = []
        for d in draws where solid(d) {
            if let k = runs.firstIndex(where: { alike($0.draw, d) }) { runs[k].meshes.append(d.surface!.mesh) } else { runs.append((d, [d.surface!.mesh])) }
        }
        let solids = runs.count
        for d in draws where !solid(d) {
            if runs.count > solids, alike(runs[runs.count - 1].draw, d) { runs[runs.count - 1].meshes.append(d.surface!.mesh) } else { runs.append((d, [d.surface!.mesh])) }
        }
        guard runs.count < count else { return }
        body.draws.removeLast(count)
        for var run in runs {
            run.draw.surface!.mesh = SurfaceJoins.shared.joined(run.meshes)
            body.draws.append(run.draw)
        }
    }

    /// In a flat picture, the depth each band of surfaces is painted at (`SurfacePaint.band`): numbered by where
    /// its first surface comes in `order`, band `k` of `n` takes its share about `(k + 1)/(n + 1)`, its surfaces'
    /// least and greatest z in the frame across it, the nearer greater. A later band stands over every earlier one
    /// and the surfaces of one band settle among themselves by depth; flat marks write none.
    func settleBands(_ order: [(index: Int, ends: Bool)]) {
        guard !plan.deep else { return }
        var ranges: [(lo: Double, hi: Double)] = [], numbered: [Int: Int] = [:]
        for (i, _) in order {
            guard let (place, ops) = resolved(i) else { continue }
            for op in ops {
                guard case let .surface(mesh, paint) = op else { continue }
                let k = numbered[paint.band] ?? ranges.count
                if k == ranges.count {
                    numbered[paint.band] = k
                    ranges.append((.infinity, -.infinity))
                }
                for corner in paint.drawnBounds(of: mesh).corners {
                    let z = place.moved(corner).z
                    ranges[k].lo = min(ranges[k].lo, z)
                    ranges[k].hi = max(ranges[k].hi, z)
                }
            }
        }
        let n = Double(ranges.count)
        for (band, k) in numbered {
            // Short of the share's ends, so two bands never meet.
            let center = (Double(k) + 1) / (n + 1), half = 0.45 / (n + 1)
            let span = ranges[k].hi - ranges[k].lo
            let scale = span > 1e-12 && span.isFinite ? 2 * half / span : 0
            bands[band] = (scale, scale == 0 ? center : center - half - ranges[k].lo * scale)
        }
    }

    /// Item `i`'s place and marks, a stored one's read from what the store keeps of it whole; nil for one kept as
    /// marks, which holds no surface.
    func resolved(_ i: Int) -> (place: Transform3, ops: [PaintOp])? {
        let item = plan.items[i]
        guard item.stored else { return (item.place, item.ops) }
        guard let keep = item.keep, let kept = plan.view?.kept(keep), kept.marks == nil, let whole = kept.item else { return nil }
        return ((item.moved ?? .identity) * whole.place, whole.ops)
    }

    /// One item of the plan into the main pass's stream: from the store where it is kept, kept now where it has
    /// stopped, or made for this picture alone.
    func paintItem(_ i: Int) throws {
        let view = plan.view
        var item = plan.items[i]
        var kept: PaintStore.Kept?
        // Where a fresh item's kept rows stand at another place than the item's own: the difference.
        var keptMove: Transform3?
        if item.stored {
            guard let keep = item.keep, let k = view?.kept(keep) else { throw LivenError("the GPU painter was told \(item.source) is kept, and it is not") }
            kept = k
            if k.marks == nil, var whole = k.item {
                whole.shadow = item.shadow
                whole.scissor = item.scissor
                whole.clipMoment = item.clipMoment
                whole.clips = item.clips
                whole.clipsMoved = item.clipsMoved
                if let moved = item.moved { whole.place = moved * whole.place }
                item = whole
                // Its surfaces are drawn from what the store keeps of it, and counted kept.
                if FramePlan.holdsSurface(whole.ops) { painted.kept += 1 }
            }
        }
        var cell: Cell?
        try MetalPainter.checkClips(item.clips.count, item.source)
        switch enter(item) {
        case .open: break
        case let .cell(c): cell = c
        case .nothing: return
        }
        let m = through(item.place)
        let reach = FramePlan.reach(of: item.ops)
        let tolerance = cutTolerance(item.place, over: plan.deep ? reach : .null)
        if let keep = item.keep, let view, kept == nil {
            var made = PaintStore.Kept(keep: keep, cast: (item.shadow?.color.w ?? 0) > 0, covers: plan.covers(item), clips: item.clips,
                                       tolerance: tolerance, place: item.place, box: reach)
            made.rect = FramePlan.solidRect(item)
            if plan.deep { made.world = world }
            if lies(item) {
                let scratch = Stream()
                castLog = []
                try marks(item.ops, of: item.source, through: m, tolerance: tolerance, opacity: item.opacity, shift: SIMD2(0, 0), shadow: item.shadow, scissor: nil, cell: nil, into: scratch, flattening: false)
                made.opaque = item.opacity >= 1 && FramePlan.opaque(item.ops)
                made.marks = PaintStore.Marks(draws: scratch.draws, slots: 0 ..< scratch.slots.count, casts: castLog ?? [], shadow: item.shadow?.color ?? SIMD4(0, 0, 0, 0), triangles: scratch.vertices.count / 3)
                castLog = nil
                kept = try store.keep(made, vertices: scratch.vertices, lines: scratch.lines, slots: scratch.slots, in: view.set, device: device)
            } else {
                made.item = item
                kept = try store.keep(made, vertices: [], slots: [], in: view.set, device: device)
            }
            // Under a camera another picture may have kept the thing first, at the place its own plan gave it:
            // the kept rows are set down here by the difference, and where that place has no inverse the item is
            // painted from its own marks.
            if plan.deep, let k = kept, let marks = k.marks, !marks.slots.isEmpty, !Self.same(k.place, item.place) {
                if let back = k.place.inverse {
                    keptMove = item.place * back
                } else {
                    kept = nil
                }
            }
        }
        if let marks = kept?.marks {
            // Seen through a camera, a kept thing now drawn at another scale step is the plan's to give afresh
            // (`FramePlan.cutsAnew`). One a plan gives as stored all the same is drawn as kept this once and
            // forgotten, so the next picture cuts it again at its new step.
            if plan.deep, item.stored, let k = kept, let keep = item.keep, let view,
               !k.cutAsKept(moved: item.moved, world: world, cut: { cutTolerance($0, over: k.box) }) {
                store.stale(keep, in: view.set)
            }
            for var draw in marks.draws {
                draw.scissor = item.scissor
                draw.page = cell?.page
                draw.kept = true
                body.add(draw)
            }
            if let cell, !marks.slots.isEmpty { clipPatches.append((marks.slots, cell)) }
            if let moved = keptMove ?? item.moved, !marks.slots.isEmpty {
                if plan.deep {
                    deepMovePatches.append((marks.slots, moved))
                } else {
                    movePatches.append((marks.slots, plan.toPixels.inverted().concatenating(moved.flattened).concatenating(plan.toPixels)))
                }
            }
            let color = item.shadow?.color ?? SIMD4(0, 0, 0, 0)
            if !marks.casts.isEmpty, color != marks.shadow { for c in marks.casts { castPatches.append((c.slot, color * c.alpha)) } }
            keptTriangles += marks.triangles
            keptRows += marks.slots.count
            painted.direct += 1
            painted.kept += 1
            return
        }
        switch item.route {
        case .layered:
            painted.layered += 1
            try layer(item.ops, of: item.source, through: m, tolerance: tolerance, opacity: item.opacity, shadow: item.shadow, scissor: item.scissor, level: 0, cell: cell, into: body)
        case .glow:
            painted.layered += 1
            try layer(item.ops, of: item.source, through: m, tolerance: tolerance, opacity: item.opacity, shadow: item.shadow, scissor: item.scissor, level: 0, cell: cell, into: body, body: false)
        case .direct:
            painted.direct += 1
            try marks(item.ops, of: item.source, through: m, tolerance: tolerance, opacity: item.opacity, shift: SIMD2(0, 0), shadow: item.shadow, scissor: item.scissor, cell: cell, into: body, flattening: false)
        }
    }

    /// Whether two places differ by no more than 1e-9 in any element.
    static func same(_ a: Transform3, _ b: Transform3) -> Bool {
        let d = a.matrix - b.matrix
        return [d.columns.0, d.columns.1, d.columns.2, d.columns.3].allSatisfy { abs($0).max() <= 1e-9 }
    }

    // MARK: The encoding

    /// A run of draws encoded into a pass over a target `w` by `h` pixels of the picture. `deep` says whether the
    /// pass settles what is in front by depth, and `depthWriting` is the pipeline its `.depth` draws use: the main
    /// pass of a picture seen through a camera alone, whatever its pages' frame says.
    func encode(_ draws: [MetalPainter.Draw], in encoder: MTLRenderCommandEncoder, vertices: [PaintVertex], slots: [PaintSlot], lines: [PaintLine] = [], kept: (vertices: MTLBuffer, slots: MTLBuffer, lines: MTLBuffer?)? = nil, w: Int, h: Int, paint: MTLRenderPipelineState, mask: MTLRenderPipelineState,
                deep: Bool = false, depthWriting: MTLRenderPipelineState? = nil, clips: [MTLTexture], rest: [MTLTexture] = [], layers: [MTLTexture] = [], blurs: [MTLTexture?] = [], shaded: Bool = false) throws -> Int {
        if vertices.isEmpty, kept == nil, !draws.contains(where: { $0.surface != nil }) { return 0 }
        var own: (vertices: MTLBuffer, slots: MTLBuffer)?
        if !vertices.isEmpty {
            guard let vertexBuffer = vertices.withUnsafeBytes({ device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared) }),
                  let slotBuffer = slots.withUnsafeBytes({ device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared) }) else {
                throw LivenError("the GPU painter could not make its buffers")
            }
            own = (vertexBuffer, slotBuffer)
        }
        // Every pass, a page's as the picture's, is told the picture's world: a page's rows reach their cell by an
        // offset added in pixels, after the world has laid them on the picture.
        var frame = frameRow(w: w, h: h)
        encoder.setVertexBytes(&frame, length: MemoryLayout<PaintFrame>.stride, index: 2)
        // The lines the pass's own strokes are widened from, or one blank line where it has none.
        var ownLines: MTLBuffer?
        if !lines.isEmpty {
            guard let lineBuffer = lines.withUnsafeBytes({ device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared) }) else {
                throw LivenError("the GPU painter could not make its buffers")
            }
            ownLines = lineBuffer
        }
        func bindLines(_ buffer: MTLBuffer?) {
            if let buffer {
                encoder.setVertexBuffer(buffer, offset: 0, index: 3)
            } else {
                var blankLine = PaintLine(middle: SIMD2(0, 0), along: SIMD2(1, 0), offset: SIMD2(0, 0))
                encoder.setVertexBytes(&blankLine, length: MemoryLayout<PaintLine>.stride, index: 3)
            }
        }
        encoder.setFragmentBytes(&frame, length: MemoryLayout<PaintFrame>.stride, index: 2)
        encoder.setFragmentSamplerState(painter.nearest, index: 0)
        encoder.setFragmentSamplerState(painter.smooth, index: 1)
        encoder.setFragmentSamplerState(painter.detailed, index: 2)
        encoder.setFragmentTexture(rampTexture, index: 1)
        encoder.setFragmentTexture(blank, index: 2)
        encoder.setFragmentTexture(blank, index: 3)
        // The light's picture a lit surface's fragment reads its cast shade from, or a blank and nothing read.
        var lightRead = light?.read ?? PaintLightRead()
        encoder.setFragmentBytes(&lightRead, length: MemoryLayout<PaintLightRead>.stride, index: 3)
        // The fill lights a lit row reads, bound per draw that has any; one zeroed light stands in until then.
        var noFill = PaintFillLight()
        encoder.setFragmentBytes(&noFill, length: MemoryLayout<PaintFillLight>.stride, index: 4)
        encoder.setFragmentTexture(light?.texture ?? painter.lightCasting.blank, index: 5)
        encoder.setFragmentTexture(light?.veil?.share ?? painter.lightCasting.blankVeil, index: 6)
        encoder.setFragmentTexture(light?.veil?.near ?? painter.lightCasting.blank, index: 7)
        let bounds = CGRect(x: 0, y: 0, width: w * by, height: h * by)
        let whole = MTLScissorRect(x: 0, y: 0, width: w * by, height: h * by)
        var mode: MetalPainter.Draw.Mode?, page: Int?, drawn = 0, reading: Bool?
        // The art whose surface's mark stands in the stencil, with the scissor it was set under: a run of art on one
        // surface shares one mark, taken back when the run ends.
        var marked: (draw: MetalPainter.Draw, scissor: MTLScissorRect)?
        func unmark() throws {
            guard let m = marked else { return }
            encoder.setScissorRect(m.scissor)
            try encodeHost(of: m.draw.surface!, stencil: m.draw.stencil, clearing: true, in: encoder, shaded: shaded)
            marked = nil
        }
        for draw in draws {
            if let m = marked, !Self.sharesMark(m.draw, draw) {
                try unmark()
                mode = nil
                reading = nil
            }
            // The store's vertices and rows, or the picture's own.
            if draw.surface == nil, reading != draw.kept {
                guard let from = draw.kept ? kept.map({ ($0.vertices, $0.slots) }) : own else { continue }
                encoder.setVertexBuffer(from.0, offset: 0, index: 0)
                encoder.setVertexBuffer(from.1, offset: 0, index: 1)
                encoder.setFragmentBuffer(from.1, offset: 0, index: 1)
                bindLines(draw.kept ? kept?.lines : ownLines)
                reading = draw.kept
            }
            var scissor = whole
            if let rect = draw.scissor {
                // Outward to whole pixels: what is cut inside a pixel was cut when the item was drawn.
                let r = rect.applying(CGAffineTransform(scaleX: Double(by), y: Double(by))).integral.intersection(bounds)
                if r.isNull || r.width < 1 || r.height < 1 { continue }
                scissor = MTLScissorRect(x: Int(r.minX), y: Int(r.minY), width: Int(r.width), height: Int(r.height))
            }
            encoder.setScissorRect(scissor)
            if let surface = draw.surface {
                // One inside masks reads their page, as a mark does.
                if let p = draw.page, p != page, p >= 0 ? p < clips.count : -p <= rest.count {
                    encoder.setFragmentTexture(p >= 0 ? clips[p] : rest[-p - 1], index: 2)
                    page = p
                }
                if draw.mode == .onSurface, !surface.host.isEmpty, marked == nil {
                    try encodeHost(of: surface, stencil: draw.stencil, clearing: false, in: encoder, shaded: shaded)
                    marked = (draw, scissor)
                }
                try encode(surface, mode: draw.mode, stencil: draw.stencil, in: encoder, deep: deep, shaded: shaded, marked: marked != nil)
                drawn += 1
                // The next ordinary draw binds its own pipeline, state and buffers.
                mode = nil
                reading = nil
                continue
            }
            if mode != draw.mode, let state = painter.stencils[MetalPainter.DepthKey(mode: draw.mode, deep: deep)] {
                switch draw.mode {
                case .paint, .cast, .light:
                    // In a picture that keeps its shadows' amount, a hard shadow is taken into it as a soft one is, so
                    // the two darken a sample once between them.
                    encoder.setRenderPipelineState(shaded && draw.mode == .cast ? painter.shaded.soft : paint)
                    if deep { encoder.setDepthBias(0, slopeScale: 0, clamp: 0) }
                case .soft:
                    guard shaded else { continue }
                    encoder.setRenderPipelineState(painter.shaded.soft)
                    if deep { encoder.setDepthBias(0, slopeScale: 0, clamp: 0) }
                case .push, .pop: encoder.setRenderPipelineState(mask)
                case .solid, .onSurface: continue
                case .depth:
                    guard let depthWriting else { continue }
                    encoder.setRenderPipelineState(depthWriting)
                    // A group's depth is written a sliver farther than it stands, so a later mark on the same plane
                    // passes the test where the two meet: reversed z keeps a float's precision where the two would
                    // otherwise round to one depth, and the rounding of two triangles of one plane differs.
                    encoder.setDepthBias(-MetalPainter.depthBias, slopeScale: -MetalPainter.depthSlopeBias, clamp: 0)
                }
                encoder.setDepthStencilState(state)
                mode = draw.mode
            }
            if let p = draw.page, p != page, p >= 0 ? p < clips.count : -p <= rest.count {
                encoder.setFragmentTexture(p >= 0 ? clips[p] : rest[-p - 1], index: 2)
                page = p
            }
            encoder.setStencilReferenceValue(draw.stencil)
            var read = draw.texture
            if let p = draw.layer, p < layers.count { read = (draw.blurred ? blurs[p] : nil) ?? layers[p] }
            // A soft shadow reads its own layer too, to tell where the layer lies over it.
            if draw.mode == .soft, let p = draw.layer, p < layers.count { encoder.setFragmentTexture(layers[p], index: 3) }
            encoder.setFragmentTexture(read, index: 0)
            encoder.drawPrimitives(type: .triangle, vertexStart: draw.first, vertexCount: draw.count)
            drawn += 1
        }
        try unmark()
        return drawn
    }

    /// Whether `next` is art painted under the mark `first` set: art on the same surfaces, placed, bent, carried,
    /// pressed and clipped as `first` is, under the same count and scissor.
    static func sharesMark(_ first: MetalPainter.Draw, _ next: MetalPainter.Draw) -> Bool {
        guard let a = first.surface, let b = next.surface, next.mode == .onSurface, !b.host.isEmpty, first.stencil == next.stencil,
              first.scissor == next.scissor, first.page == next.page, a.host.map(\.id) == b.host.map(\.id), a.bones == b.bones,
              a.hostCarriers == b.hostCarriers, a.hostMorph === b.hostMorph, a.hostAmounts == b.hostAmounts else { return false }
        var x = a.hostRow, y = b.hostRow
        return withUnsafeBytes(of: &x) { p in withUnsafeBytes(of: &y) { q in p.elementsEqual(q) } }
    }

    /// The surfaces art lies on drawn again by the art's own row, in no color and writing no depth: where they stand
    /// no farther than what has written depth, setting their mark, or with `clearing` wherever the mark is, taking
    /// it back. Each is drawn by the vertex function it was painted by, so it lands on the depth it wrote.
    func encodeHost(of art: MetalPainter.Draw.Surface, stencil: UInt32, clearing: Bool, in encoder: MTLRenderCommandEncoder, shaded: Bool) throws {
        let state = clearing ? painter.hostStencils.clear : painter.hostStencils.mark
        for host in art.host {
            var surface = MetalPainter.Draw.Surface(mesh: host, row: art.hostRow, depthOnly: true, bones: art.bones, carriers: host.carried == nil ? nil : art.hostCarriers)
            // A host blended between its shapes is marked where its blend paints it, not where its mesh rests.
            if let morph = art.hostMorph, morph.base === host { surface.morph = morph; surface.amounts = art.hostAmounts }
            try encode(surface, state: state, bias: false, stencil: stencil | MetalPainter.hostBit, in: encoder, shaded: shaded)
        }
    }

    /// One surface's draw: its pipeline, its state, its buffers and its row, and art laid on a surface drawn a
    /// sliver nearer than it stands, so the two never round to one depth.
    /// `marked` says the mark of the surface it lies on stands in the stencil, and it is drawn only where that is.
    func encode(_ surface: MetalPainter.Draw.Surface, mode: MetalPainter.Draw.Mode, stencil: UInt32, in encoder: MTLRenderCommandEncoder, deep: Bool, shaded: Bool = false, marked: Bool = false) throws {
        guard let state = marked ? painter.hostStencils.art : painter.stencils[MetalPainter.DepthKey(mode: mode, deep: deep)] else { return }
        try encode(surface, state: state, bias: mode == .onSurface && surface.row.flags & PaintSurfaceRow.art != 0,
                   stencil: marked ? stencil | MetalPainter.hostBit : stencil, in: encoder, shaded: shaded)
    }

    /// The vertex function a surface is drawn by, in every pass that draws it.
    enum SurfaceVertex {
        case plain, bent, carried, morph, morphCarried
    }

    /// A surface's vertices and everything its vertex function reads past its row and frame, bound: its bones and
    /// carriers at 3 to 6, and its baked shapes, their amounts and its pulls at 7 to 11. Every buffer the function it
    /// is drawn by names is bound; for a carried one, no joints is one zeroed row and a count of 0. A surface with
    /// shapes and no carriers is drawn by the shapes alone, its bones unread: a cage has none.
    func bindSurface(_ surface: MetalPainter.Draw.Surface, in encoder: MTLRenderCommandEncoder) throws -> (kind: SurfaceVertex, indices: MTLBuffer) {
        let buffers = try surface.mesh.buffers(on: device)
        encoder.setVertexBuffer(buffers.vertices, offset: 0, index: 0)
        let shares = surface.carriers == nil ? nil : try surface.mesh.carriedBuffer(on: device)
        if let shares, var carriers = surface.carriers {
            var bones = surface.bones ?? [PaintSurfaceBone(baseTurn: .zero, baseMove: .zero, bend: .zero, bendMove: .zero, pivot: .zero, span: .zero)]
            var count = UInt32(surface.bones?.count ?? 0)
            encoder.setVertexBytes(&bones, length: MemoryLayout<PaintSurfaceBone>.stride * bones.count, index: 3)
            encoder.setVertexBytes(&count, length: MemoryLayout<UInt32>.stride, index: 4)
            encoder.setVertexBuffer(shares, offset: 0, index: 5)
            encoder.setVertexBytes(&carriers, length: MemoryLayout<PaintSurfaceCarrier>.stride * carriers.count, index: 6)
        } else if surface.morph == nil, var bones = surface.bones {
            var count = UInt32(bones.count)
            encoder.setVertexBytes(&bones, length: MemoryLayout<PaintSurfaceBone>.stride * bones.count, index: 3)
            encoder.setVertexBytes(&count, length: MemoryLayout<UInt32>.stride, index: 4)
        }
        guard let morph = surface.morph else {
            return (shares != nil ? .carried : surface.bones != nil ? .bent : .plain, buffers.indices)
        }
        let baked = try morph.buffers(on: device)
        encoder.setVertexBuffer(baked.rest, offset: 0, index: 7)
        encoder.setVertexBuffer(baked.deltas, offset: 0, index: 8)
        // Every amount the function may read: unused ones zero.
        var amounts = [Float](repeating: 0, count: SurfaceMorph.most)
        for (s, a) in surface.amounts.prefix(morph.count).enumerated() { amounts[s] = a }
        encoder.setVertexBytes(&amounts, length: MemoryLayout<Float>.stride * amounts.count, index: 9)
        var counts = morph.counts
        encoder.setVertexBytes(&counts, length: MemoryLayout<SIMD4<UInt32>>.stride, index: 10)
        // Its pulls, or, for a morph with none, a buffer the function never reads, so every index it names is bound.
        encoder.setVertexBuffer(baked.pull ?? baked.rest, offset: 0, index: 11)
        return (shares != nil ? .morphCarried : .morph, buffers.indices)
    }

    /// A draw's fill lights at the fragment's index 4: as bytes within Metal's 4 KB, else in a buffer of their own,
    /// so a scene may have as many as it likes.
    func bindFills(_ fills: [PaintFillLight], in encoder: MTLRenderCommandEncoder) throws {
        var fills = fills
        let length = MemoryLayout<PaintFillLight>.stride * fills.count
        if length <= 4096 {
            encoder.setFragmentBytes(&fills, length: length, index: 4)
        } else {
            guard let buffer = device.makeBuffer(bytes: &fills, length: length, options: .storageModeShared) else {
                throw LivenError("the GPU painter could not make a buffer for \(fills.count) fill lights")
            }
            encoder.setFragmentBuffer(buffer, offset: 0, index: 4)
        }
    }

    /// A surface drawn under a depth and stencil state, with `bias` a sliver nearer than it stands.
    func encode(_ surface: MetalPainter.Draw.Surface, state: MTLDepthStencilState, bias: Bool, stencil: UInt32, in encoder: MTLRenderCommandEncoder, shaded: Bool) throws {
        let (kind, indices) = try bindSurface(surface, in: encoder)
        encoder.setRenderPipelineState(painter.surfacePipeline(kind, shaded: shaded, depthOnly: surface.depthOnly))
        encoder.setDepthStencilState(state)
        if bias {
            encoder.setDepthBias(MetalPainter.depthBias, slopeScale: MetalPainter.depthSlopeBias, clamp: 0)
        } else {
            encoder.setDepthBias(0, slopeScale: 0, clamp: 0)
        }
        encoder.setStencilReferenceValue(stencil)
        var row = surface.row
        encoder.setVertexBytes(&row, length: MemoryLayout<PaintSurfaceRow>.stride, index: 1)
        encoder.setFragmentBytes(&row, length: MemoryLayout<PaintSurfaceRow>.stride, index: 1)
        if !surface.fills.isEmpty { try bindFills(surface.fills, in: encoder) }
        encoder.drawIndexedPrimitives(type: .triangle, indexCount: surface.mesh.indices.count, indexType: .uint32, indexBuffer: indices, indexBufferOffset: 0)
        encoder.setDepthBias(0, slopeScale: 0, clamp: 0)
        surfaceDraws += 1
        surfaceTriangles += surface.mesh.indices.count / 3
    }

    /// The ramp texture of the picture's gradients, a row a gradient.
    func makeRamps() throws {
        guard !ramps.isEmpty else { return }
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: MetalPainter.rampWidth, height: rampOf.count, mipmapped: false)
        guard let texture = device.makeTexture(descriptor: d) else { throw LivenError("the GPU painter could not make its gradients' ramps") }
        texture.replace(region: MTLRegionMake2D(0, 0, MetalPainter.rampWidth, rampOf.count), mipmapLevel: 0, withBytes: ramps, bytesPerRow: MetalPainter.rampWidth * 4)
        rampTexture = texture
    }

    /// The layer pages, each painted in a pass of its own, and then, for a page with a soft shadow, its cells'
    /// coverage blurred across and then down at the picture's own pixels.
    func paintLayerPages(_ commands: MTLCommandBuffer) throws -> (layers: [MTLTexture], blurs: [MTLTexture?]) {
        var layerTextures: [MTLTexture] = [], blurTextures: [MTLTexture?] = []
        let samples = painter.samples
        let scratch: MTLStorageMode = device.hasUnifiedMemory ? .memoryless : .private
        for (p, page) in atlas.pages.enumerated() {
            let pw = max(page.width, 1), ph = max(page.height, 1)
            let w = pw * by, h = ph * by
            let resolved = try painter.texture(.rgba8Unorm, w, h, usage: [.renderTarget, .shaderRead])
            let color = samples > 1 ? try painter.texture(.rgba8Unorm, w, h, samples: samples, usage: .renderTarget, storage: scratch) : resolved
            let flat = MTLRenderPassDescriptor()
            flat.colorAttachments[0].texture = color
            flat.colorAttachments[0].loadAction = .clear
            flat.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 0)
            if samples > 1 {
                flat.colorAttachments[0].resolveTexture = resolved
                flat.colorAttachments[0].storeAction = .multisampleResolve
            } else {
                flat.colorAttachments[0].storeAction = .store
            }
            let depthStencil = try painter.texture(MetalPainter.depthStencilFormat, w, h, samples: samples, usage: .renderTarget, storage: scratch)
            flat.stencilAttachment.texture = depthStencil
            flat.stencilAttachment.loadAction = .clear
            flat.stencilAttachment.clearStencil = 0
            flat.stencilAttachment.storeAction = .dontCare
            flat.depthAttachment.texture = depthStencil
            flat.depthAttachment.loadAction = .clear
            flat.depthAttachment.clearDepth = 0
            flat.depthAttachment.storeAction = .dontCare
            guard let encoder = commands.makeRenderCommandEncoder(descriptor: flat) else { throw LivenError("the GPU painter could not start its layer pass") }
            if !plan.deep { encoder.setDepthClipMode(.clamp) }
            _ = try encode(layerPages[p].draws, in: encoder, vertices: layerPages[p].vertices, slots: layerPages[p].slots, lines: layerPages[p].lines, w: pw, h: ph, paint: painter.main, mask: painter.masking, clips: [])
            encoder.endEncoding()
            layerTextures.append(resolved)
            if softs[p].isEmpty {
                blurTextures.append(nil)
                continue
            }
            var source = resolved
            for (channel, step) in [SIMD2<Float>(1, 0), SIMD2<Float>(0, 1)].enumerated() {
                let target = try painter.texture(.r8Unorm, pw, ph, usage: [.renderTarget, .shaderRead])
                let soften = MTLRenderPassDescriptor()
                soften.colorAttachments[0].texture = target
                soften.colorAttachments[0].loadAction = .clear
                soften.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 0)
                soften.colorAttachments[0].storeAction = .store
                guard let encoder = commands.makeRenderCommandEncoder(descriptor: soften) else { throw LivenError("the GPU painter could not start its blur pass") }
                encoder.setRenderPipelineState(painter.blur)
                encoder.setFragmentTexture(source, index: 0)
                encoder.setFragmentSamplerState(painter.smooth, index: 0)
                for soft in softs[p] {
                    var told = PaintBlur(rect: SIMD4(Float(soft.cell.minX), Float(soft.cell.minY), Float(soft.cell.width), Float(soft.cell.height)), size: SIMD2(Float(pw), Float(ph)), step: step,
                                         sigma: Float(soft.sigma), radius: UInt32((3 * soft.sigma).rounded(.up)), channel: UInt32(channel), by: UInt32(channel == 0 ? by : 1))
                    encoder.setVertexBytes(&told, length: MemoryLayout<PaintBlur>.stride, index: 0)
                    encoder.setFragmentBytes(&told, length: MemoryLayout<PaintBlur>.stride, index: 0)
                    encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)
                }
                encoder.endEncoding()
                source = target
            }
            blurTextures.append(source)
        }
        return (layerTextures, blurTextures)
    }

    /// The clip texture's pages, each painted in a pass of its own before anything reads it, and each cell painted
    /// to be kept copied to where it lies in the store's page.
    func paintClipPages(_ commands: MTLCommandBuffer) throws -> [MTLTexture] {
        let samples = painter.samples, device = self.device
        let scratch: MTLStorageMode = device.hasUnifiedMemory ? .memoryless : .private
        var clipTextures: [MTLTexture] = []
        for page in pages {
            let w = width * by, h = max(page.height, 1) * by
            func texture(_ format: MTLPixelFormat, samples: Int, usage: MTLTextureUsage, storage: MTLStorageMode) throws -> MTLTexture {
                let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format, width: w, height: h, mipmapped: false)
                if samples > 1 {
                    d.textureType = .type2DMultisample
                    d.sampleCount = samples
                }
                d.usage = usage
                d.storageMode = storage
                guard let t = device.makeTexture(descriptor: d) else { throw LivenError("the GPU painter could not make a \(w) × \(h) page of clips") }
                return t
            }
            let resolved = try texture(.r8Unorm, samples: 1, usage: [.renderTarget, .shaderRead], storage: .private)
            let color = samples > 1 ? try texture(.r8Unorm, samples: samples, usage: .renderTarget, storage: scratch) : resolved
            let stencil = try texture(.stencil8, samples: samples, usage: .renderTarget, storage: scratch)
            let masks = MTLRenderPassDescriptor()
            masks.colorAttachments[0].texture = color
            masks.colorAttachments[0].loadAction = .clear
            masks.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 0)
            if samples > 1 {
                masks.colorAttachments[0].resolveTexture = resolved
                masks.colorAttachments[0].storeAction = .multisampleResolve
            } else {
                masks.colorAttachments[0].storeAction = .store
            }
            masks.stencilAttachment.texture = stencil
            masks.stencilAttachment.loadAction = .clear
            masks.stencilAttachment.clearStencil = 0
            masks.stencilAttachment.storeAction = .dontCare
            guard let encoder = commands.makeRenderCommandEncoder(descriptor: masks) else { throw LivenError("the GPU painter could not start its clip pass") }
            _ = try encode(page.draws, in: encoder, vertices: maskVertices, slots: maskSlots, w: width, h: max(page.height, 1), paint: painter.cover, mask: painter.coverMasking, clips: [])
            encoder.endEncoding()
            clipTextures.append(resolved)
        }
        // Each cell painted to be kept is copied to where it lies in the store's page.
        if !fresh.isEmpty, let blit = commands.makeBlitCommandEncoder() {
            for f in fresh where f.from.page >= 0 && f.from.page < clipTextures.count {
                blit.copy(from: clipTextures[f.from.page], sourceSlice: 0, sourceLevel: 0, sourceOrigin: MTLOrigin(x: f.from.x * by, y: f.from.y * by, z: 0),
                          sourceSize: MTLSize(width: Int(f.from.rect.width) * by, height: Int(f.from.rect.height) * by, depth: 1),
                          to: f.cell.texture, destinationSlice: 0, destinationLevel: 0, destinationOrigin: MTLOrigin(x: f.cell.x * by, y: f.cell.y * by, z: 0))
            }
            blit.endEncoding()
        }
        return clipTextures
    }

    /// The store's arena and this picture's copy of its table, read after the last item was kept, so every kept
    /// item drawn lies in both; nil where the picture draws nothing kept.
    func keptBuffers() throws -> (vertices: MTLBuffer, slots: MTLBuffer, lines: MTLBuffer?)? {
        guard let view = plan.view, keptRows > 0 else { return nil }
        let frame = store.frame(of: view.set)
        var table = frame.slots
        for patch in clipPatches { for row in patch.rows { clip(&table[row], patch.cell) } }
        for patch in movePatches {
            let a = patch.by
            func turned(_ v: SIMD4<Float>) -> SIMD4<Float> { SIMD4(Float(a.a) * v.x + Float(a.c) * v.y, Float(a.b) * v.x + Float(a.d) * v.y, v.z, v.w) }
            for row in patch.rows {
                table[row].place.columns.0 = turned(table[row].place.columns.0)
                table[row].place.columns.1 = turned(table[row].place.columns.1)
                table[row].place.columns.3 = turned(table[row].place.columns.3) + SIMD4(Float(a.tx), Float(a.ty), 0, 0)
            }
        }
        for patch in castPatches { table[patch.row].color = patch.color }
        for patch in deepMovePatches {
            let by = MetalPainter.float(patch.by.matrix), stretch = Float(patch.by.planeStretch)
            for row in patch.rows {
                table[row].place = by * table[row].place
                table[row].lineScale *= stretch
            }
        }
        guard let arena = frame.arena, let rows = table.withUnsafeBytes({ device.makeBuffer(bytes: $0.baseAddress!, length: $0.count, options: .storageModeShared) }) else {
            throw LivenError("the GPU painter could not make its buffers")
        }
        return (arena, rows, frame.lines)
    }

    /// The main pass, into the picture's targets: every draw of the body, reading the clip, kept, layer and blur
    /// textures. The count of draw calls it made.
    func paintMain(_ commands: MTLCommandBuffer, into targets: MetalPainter.Targets, clips clipTextures: [MTLTexture], layers: (layers: [MTLTexture], blurs: [MTLTexture?])) throws -> Int {
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = targets.color
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 0)
        if painter.samples > 1 {
            pass.colorAttachments[0].resolveTexture = targets.resolved
            pass.colorAttachments[0].storeAction = .multisampleResolve
        } else {
            pass.colorAttachments[0].storeAction = .store
        }
        // A picture blurred about a focus or drawing an edge line keeps its depth, which they read after the pass;
        // any other throws it away.
        let depthStencil = keptDepth ?? targets.depthStencil
        pass.stencilAttachment.texture = depthStencil
        pass.stencilAttachment.loadAction = .clear
        pass.stencilAttachment.clearStencil = 0
        pass.stencilAttachment.storeAction = .dontCare
        pass.depthAttachment.texture = depthStencil
        pass.depthAttachment.loadAction = .clear
        pass.depthAttachment.clearDepth = 0
        pass.depthAttachment.storeAction = keptDepth == nil ? .dontCare : .store
        if let shade {
            // The shadows' amount, cleared to none.
            pass.colorAttachments[1].texture = shade.color
            pass.colorAttachments[1].loadAction = .clear
            pass.colorAttachments[1].clearColor = MTLClearColorMake(0, 0, 0, 0)
            if painter.samples > 1 {
                pass.colorAttachments[1].resolveTexture = shade.resolved
                pass.colorAttachments[1].storeAction = .multisampleResolve
            } else {
                pass.colorAttachments[1].storeAction = .store
            }
        }
        guard let encoder = commands.makeRenderCommandEncoder(descriptor: pass) else { throw LivenError("the GPU painter could not start its main pass") }
        if !plan.deep { encoder.setDepthClipMode(.clamp) }
        let kept = try keptBuffers()
        let shaded = shade != nil
        let drawn = try encode(body.draws, in: encoder, vertices: body.vertices, slots: body.slots, lines: body.lines, kept: kept, w: width, h: height,
                               paint: shaded ? painter.shaded.paint : painter.main, mask: shaded ? painter.shaded.masking : painter.masking,
                               deep: plan.deep, depthWriting: shaded ? painter.shaded.depthWriting : painter.depthWriting, clips: clipTextures, rest: restPages, layers: layers.layers, blurs: layers.blurs,
                               shaded: shaded)
        encoder.endEncoding()
        return drawn
    }

    /// The supersampled picture reduced to the picture's own pixels, in its texture or onto the surface.
    func reduce(_ commands: MTLCommandBuffer, from targets: MetalPainter.Targets) throws {
        let down = MTLRenderPassDescriptor()
        var final = targets.picture
        if let surface {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: width, height: height, mipmapped: false)
            d.usage = .renderTarget
            d.storageMode = device.hasUnifiedMemory ? .shared : .managed
            guard let on = device.makeTexture(descriptor: d, iosurface: surface, plane: 0) else {
                throw LivenError("the GPU painter could not paint onto a \(width) × \(height) surface")
            }
            final = on
        }
        // A picture blurred about a focus is reduced first into a texture the focus reads.
        down.colorAttachments[0].texture = focusTargets?.reduced ?? final
        down.colorAttachments[0].loadAction = .dontCare
        down.colorAttachments[0].storeAction = .store
        guard let reducer = commands.makeRenderCommandEncoder(descriptor: down) else { throw LivenError("the GPU painter could not start its reducing pass") }
        var factor = UInt32(by)
        let onSurface = surface != nil && focusTargets == nil
        if let shade {
            reducer.setRenderPipelineState(onSurface ? painter.shaded.reduceSurface : painter.shaded.reduce)
            reducer.setFragmentTexture(shade.resolved, index: 1)
        } else {
            reducer.setRenderPipelineState(onSurface ? painter.reduceSurface : painter.reduce)
        }
        reducer.setFragmentTexture(targets.resolved, index: 0)
        reducer.setFragmentBytes(&factor, length: MemoryLayout<UInt32>.stride, index: 0)
        reducer.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        reducer.endEncoding()
        if let focusTargets, let focus = plan.focus, let camera = plan.camera {
            try blur(commands, focus, camera: camera, from: focusTargets, onto: final)
        }
        if final.storageMode == .managed, let blit = commands.makeBlitCommandEncoder() {
            blit.synchronize(resource: final)
            blit.endEncoding()
        }
    }

    /// The picture blurred about the camera's focus by the depth the main pass kept, onto `final`.
    func blur(_ commands: MTLCommandBuffer, _ focus: FramePlan.Focus, camera: Camera, from kept: MetalPainter.Focusing, onto final: MTLTexture) throws {
        let k = Double(min(width, height)) / FramePlan.Focus.side
        var orthographic: UInt32 = 0
        if case .orthographic = camera.lens { orthographic = 1 }
        var row = PaintFocus(distance: Float(focus.distance), aperture: Float(focus.aperture * k), most: Float(FramePlan.Focus.most * k),
                             near: Float(camera.near), far: Float(camera.far), orthographic: orthographic, by: UInt32(by), count: Self.focusSamples)
        // Each pixel's distance, the nearest its samples hold, read once; then the picture gathered by it.
        for (target, state, source) in [(kept.distances, painter.focusDistance, kept.depthStencil), (final, surface == nil ? painter.focus : painter.focusSurface, kept.reduced)] {
            let pass = MTLRenderPassDescriptor()
            pass.colorAttachments[0].texture = target
            pass.colorAttachments[0].loadAction = .dontCare
            pass.colorAttachments[0].storeAction = .store
            guard let encoder = commands.makeRenderCommandEncoder(descriptor: pass) else { throw LivenError("the GPU painter could not start its focus pass") }
            encoder.setRenderPipelineState(state)
            encoder.setFragmentTexture(source, index: 0)
            if target !== kept.distances { encoder.setFragmentTexture(kept.distances, index: 1) }
            encoder.setFragmentBytes(&row, length: MemoryLayout<PaintFocus>.stride, index: 0)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            encoder.endEncoding()
        }
    }

    /// The row the focus pass reads, as `Focus` in the shaders.
    struct PaintFocus {
        var distance: Float
        var aperture: Float
        var most: Float
        var near: Float
        var far: Float
        var orthographic: UInt32
        var by: UInt32
        var count: UInt32
    }

    /// The samples a pixel blurred about a focus gathers.
    static let focusSamples: UInt32 = 64

    // MARK: The whole picture

    /// The plan's picture, or with a surface the picture painted onto it and nil.
    func paint(timing: inout PaintTiming.Picture) throws -> CGImage? {
        try paintItems()

        let targets = try painter.targets(width, height, by: by)
        // A picture that holds a soft shadow keeps its shadows' amount in a target of its own.
        shade = body.draws.contains(where: { $0.mode == .soft }) ? try painter.shade(of: targets) : nil
        focusTargets = plan.deep && plan.focus != nil ? try painter.focus(of: targets) : nil
        keptDepth = try focusTargets?.depthStencil ?? (drawsLines ? painter.keptDepth(of: targets) : nil)
        try makeRamps()
        guard let commands = painter.queue.makeCommandBuffer() else { throw LivenError("the GPU painter could not start a picture") }
        light = try paintLight(commands)
        let layers = try paintLayerPages(commands)
        let clipTextures = try paintClipPages(commands)
        let drawn = try paintMain(commands, into: targets, clips: clipTextures, layers: layers)
        try paintNumbers(commands, into: targets)
        try paintLines(commands, into: targets)
        try reduce(commands, from: targets)

        timing.tessellate = tessellating
        timing.meshes = asked.total
        timing.cut = asked.cut
        timing.found = asked.found
        timing.encode = PaintTiming.since(start) - tessellating
        let committed = PaintTiming.now()
        commands.commit()
        // Committed, so a picture committed after this one finds the cells painted, and the light's picture.
        if let keeping { store.publish(fresh.map { ($0.key, $0.cell) }, in: keeping.set) }
        if let freshLight { store.keepLight(freshLight.seen, freshLight.picture) }
        commands.waitUntilCompleted()
        timing.gpu = PaintTiming.since(committed)
        if let error = commands.error {
            throw LivenError("the GPU painter's picture failed: \(error.localizedDescription)")
        }
        takeNumbers()

        let read = PaintTiming.now()
        var image: CGImage?
        if surface == nil {
            var data = Data(count: width * height * 4)
            data.withUnsafeMutableBytes { bytes in
                targets.picture.getBytes(bytes.baseAddress!, bytesPerRow: width * 4, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
            }
            guard let provider = CGDataProvider(data: data as CFData),
                  let made = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent) else {
                throw LivenError("could not make a \(width) × \(height) picture")
            }
            image = made
        }
        painter.give(back: targets)
        timing.readback = PaintTiming.since(read)
        timing.direct = painted.direct
        timing.layered = painted.layered
        timing.kept = painted.kept
        timing.layerPages = atlas.pages.count
        timing.clipPages = pages.count
        timing.draws = drawn
        timing.clips = cells
        timing.slots = keptRows + body.slots.count + layerPages.reduce(0) { $0 + $1.slots.count }
        timing.triangles = keptTriangles + (body.vertices.count + layerPages.reduce(0) { $0 + $1.vertices.count }) / 3
        timing.surfaces = surfaceDraws
        timing.lightCasters = lightDraws
        timing.edgeSurfaces = numberDraws
        timing.surfaceTriangles = surfaceTriangles
        return image
    }
}
