import CoreGraphics
import Foundation
import Metal

/// What the GPU painter keeps of one drawing between its pictures. A shape that has stopped is the same marks in
/// every later picture, so its triangles are written once into an arena of vertices and its rows into a table of
/// slots, and a later picture draws them where they lie: it copies the table, changes the few rows a frame alone
/// decides (which cell of masks a row reads, how dark a shadow is over the ground at that moment) and names the
/// arena's ranges in painter's order.
///
/// Everything kept is only ever a shortcut to the picture painted from nothing: `empty()` drops it all, and the
/// next picture is the same bytes (`GPUFrameIndependenceTests`).
///
/// What is kept is kept for one size of picture (`Config`), since an outline is cut into triangles for the pixels
/// it is drawn at. The store holds the last `setsMost` sizes asked.
package final class PaintStore {
    /// The picture a set is kept for: its pixels and the scale from the frame's space to them.
    package struct Config: Hashable {
        package var width: Int, height: Int
        package var a: Double, d: Double
        /// Whether the picture is seen through a camera: a deep plan's rows take a shape into the plan's space and
        /// a flat one's into the picture's pixels, so the two never share what is kept.
        package var deep: Bool

        package init(_ plan: FramePlan) {
            width = plan.pixels.width
            height = plan.pixels.height
            a = Double(plan.toPixels.a)
            d = Double(plan.toPixels.d)
            deep = plan.deep
        }
    }

    /// A kept item's marks in the arena.
    package struct Marks {
        /// Its calls, in order, over the arena's vertices, with no scissor and no page of masks: a frame's own.
        package var draws: [MetalPainter.Draw]
        /// Its rows of the set's slot table.
        package var slots: Range<Int>
        /// Each row that is a mark's shadow, with how solid its mark is: its color is the frame's shadow's
        /// times that.
        package var casts: [(slot: Int, alpha: Float)]
        /// The shadow's color the rows were written with.
        package var shadow: SIMD4<Float>
        package var triangles: Int
    }

    /// What is kept of one item.
    package struct Kept {
        package var keep: FramePlan.Keep
        /// Whether it was made casting a shadow. One made without is not the item where the ground has come up
        /// under it since, and the other way round.
        package var cast: Bool
        /// Whether it hides everything painted before it (`FramePlan.covers`).
        package var covers: Bool
        package var clips: [FramePlan.Mask]
        /// Its marks in the arena; nil for an item that is painted again in each picture from `item`: one
        /// flattened in a layer, or painted in a gradient, whose ramp is a picture's own.
        package var marks: Marks?
        /// The item as planned, for one with no marks in the arena.
        package var item: FramePlan.Item?
        /// How finely its outlines were cut, which a picture that would cut them otherwise compares.
        package var tolerance: Double = 0
        /// Its place and the reach of its marks in its own space, when it was kept: what a picture seen through a
        /// camera orders it by and works its tolerance from.
        package var place: Transform3 = .identity
        package var box: CGRect = .null
        /// The world it was cut under, seen through a camera: where a picture's is the same and the thing is not
        /// moved, it is cut at the step it was kept at, with nothing to work out.
        package var world: Transform3?

        /// Whether it would be cut at the step it was kept at, set down by `moved` in a picture whose world is
        /// `world`: known at once where nothing has changed, else worked out by `cut`, the tolerance at a place.
        package func cutAsKept(moved: Transform3?, world: Transform3, cut: (Transform3) -> Double) -> Bool {
            if moved == nil, let under = self.world, under.matrix == world.matrix { return true }
            return cut((moved ?? .identity) * place) == tolerance
        }
        /// Whether its marks in the arena were made wholly opaque, at an opacity of 1 (`FramePlan.opaque(_:)` of
        /// its operations); its shadow is the picture's to judge.
        package var opaque = false
        /// The rect it paints solid in its own space, where it is one (`FramePlan.solidRect(_:)`): what a picture
        /// seen through a camera asks of it to know whether it covers.
        package var rect: CGRect?
    }

    /// The masks a run of items is drawn inside: their shapes and, for a traced line, its width.
    package struct ClipKey: Hashable {
        package var shapes: [Int]
        package var widths: [Double?]
    }

    /// A kept cell of masks' coverage: where in which page it lies, and the rect of the picture it holds, all in
    /// the picture's pixels.
    package struct ClipCell {
        package var texture: MTLTexture
        package var x: Int, y: Int
        package var rect: CGRect
        /// Which filling of the set's pages it was given room in.
        package var filling = 0
    }

    /// Everything kept for one size of picture. Written only under the store's lock.
    package final class Set {
        package let config: Config
        fileprivate(set) var arena: MTLBuffer?
        /// How many vertices the arena holds.
        fileprivate(set) var count = 0
        /// The lines the arena's strokes widened on the picture are laid out from, and how many it holds.
        fileprivate(set) var lineArena: MTLBuffer?
        fileprivate(set) var lineCount = 0
        fileprivate(set) var slots: [PaintSlot] = []
        fileprivate(set) var shapes: [Kept?]
        fileprivate(set) var edges: [Kept?]
        /// The shapes whose kept items hide everything painted before them.
        fileprivate(set) var covers: [Int] = []
        /// The pages kept cells of masks lie in, each with where its next cell goes along its shelf.
        fileprivate var clipPages: [(texture: MTLTexture, x: Int, y: Int, shelf: Int)] = []
        fileprivate var clipCells: [ClipKey: ClipCell] = [:]
        /// The `world` a deep set's cells were painted under: a cell is masks' coverage in the picture's pixels, so it
        /// holds only for the camera it was seen through. Nil for a flat set, whose world its config fixes.
        fileprivate var clipWorld: Transform3?
        /// How many times the pages have been dropped and begun again.
        fileprivate var filling = 0
        fileprivate var used: UInt64 = 0

        fileprivate init(config: Config, things: Int) {
            self.config = config
            shapes = Array(repeating: nil, count: things)
            edges = Array(repeating: nil, count: things)
        }
    }

    /// A set as it stood at one moment: what a plan was told is kept, which the painter then reads, so the two
    /// agree whatever other pictures add or drop meanwhile.
    package struct View {
        package let set: Set
        package let shapes: [Kept?]
        package let edges: [Kept?]
        package let covers: [Int]

        package func kept(_ keep: FramePlan.Keep) -> Kept? {
            let all = keep.edge ? edges : shapes
            return keep.shape < all.count ? all[keep.shape] : nil
        }
    }

    /// The most sizes of picture kept for at once; past it the one asked longest ago goes.
    package static let setsMost = 2
    /// The most bytes of vertices a set keeps; past it the set is dropped whole and kept again from nothing.
    package static let arenaMost = 2 << 30

    private let lock = NSLock()
    private var sets: [Set] = []
    private var uses: UInt64 = 0
    /// What whoever plans this drawing's pictures keeps here, worked out once: the store holds it and reads none
    /// of it.
    private var facts: Any?
    /// The light's picture last drawn and committed, with what it saw (`LightShade.Seen`): the light does not move,
    /// so in a quiet span every picture sees the same and draws it once. One for the drawing, whatever the size of
    /// its pictures, since the light's picture is built in the world.
    private var light: (seen: LightShade.Seen, picture: LightShade.Picture)?

    package init() {}

    /// The planner's facts, from `make` the first time. A drawing's planner asks for one type throughout.
    package func facts<Facts>(_ make: () -> Facts) -> Facts {
        lock.lock()
        defer { lock.unlock() }
        if let facts = facts as? Facts { return facts }
        let made = make()
        facts = made
        return made
    }

    /// What is kept for pictures of `config`, of a drawing of `things` shapes, as it stands now.
    package func view(_ config: Config, things: Int) -> View {
        lock.lock()
        defer { lock.unlock() }
        uses += 1
        let set: Set
        if let found = sets.first(where: { $0.config == config && $0.shapes.count == things }) {
            set = found
        } else {
            set = Set(config: config, things: things)
            sets.append(set)
            set.used = uses
            if sets.count > Self.setsMost, let oldest = sets.min(by: { $0.used < $1.used }) { sets.removeAll { $0 === oldest } }
        }
        set.used = uses
        return View(set: set, shapes: set.shapes, edges: set.edges, covers: set.covers)
    }

    /// Drops everything kept: the next picture is made from nothing.
    package func empty() {
        lock.lock()
        sets = []
        facts = nil
        light = nil
        lock.unlock()
    }

    /// Keeps an item in `set`, with its marks' `vertices`, `lines` and `slots` where it has them, their calls,
    /// lines and rows counted from 0: what is now kept of it, with its calls and rows where they lie in the set.
    /// Where another picture kept the item first, that one's is the answer and nothing is written. Nil where the
    /// set is full: it is dropped from the store, and the item is painted as one not kept.
    package func keep(_ kept: Kept, vertices: [PaintVertex], lines: [PaintLine] = [], slots: [PaintSlot], in set: Set, device: MTLDevice) throws -> Kept? {
        lock.lock()
        defer { lock.unlock() }
        let n = kept.keep.shape
        guard n < set.shapes.count else { return nil }
        if let there = kept.keep.edge ? set.edges[n] : set.shapes[n] { return there }
        var kept = kept
        if var marks = kept.marks {
            let stride = MemoryLayout<PaintVertex>.stride
            let needed = set.count + vertices.count
            if needed * stride > Self.arenaMost {
                sets.removeAll { $0 === set }
                return nil
            }
            if needed * stride > set.arena?.length ?? 0 {
                var room = max(set.arena?.length ?? 0, 1 << 20)
                while room < needed * stride { room *= 2 }
                guard let grown = device.makeBuffer(length: room, options: .storageModeShared) else {
                    throw LivenError("the GPU painter could not keep \(needed) vertices")
                }
                if let arena = set.arena, set.count > 0 { grown.contents().copyMemory(from: arena.contents(), byteCount: set.count * stride) }
                // A picture being painted holds the arena it read, whose vertices stay where they were.
                set.arena = grown
            }
            if !lines.isEmpty {
                let lineStride = MemoryLayout<PaintLine>.stride
                let wanted = set.lineCount + lines.count
                if wanted * lineStride > set.lineArena?.length ?? 0 {
                    var room = max(set.lineArena?.length ?? 0, 1 << 20)
                    while room < wanted * lineStride { room *= 2 }
                    guard let grown = device.makeBuffer(length: room, options: .storageModeShared) else {
                        throw LivenError("the GPU painter could not keep \(wanted) lines")
                    }
                    if let lineArena = set.lineArena, set.lineCount > 0 { grown.contents().copyMemory(from: lineArena.contents(), byteCount: set.lineCount * lineStride) }
                    set.lineArena = grown
                }
            }
            let first = set.count, row = set.slots.count, lineFirst = set.lineCount
            if let lineArena = set.lineArena, !lines.isEmpty {
                let to = (lineArena.contents() + lineFirst * MemoryLayout<PaintLine>.stride).bindMemory(to: PaintLine.self, capacity: lines.count)
                for (i, l) in lines.enumerated() { to[i] = l }
            }
            set.lineCount += lines.count
            if let arena = set.arena, !vertices.isEmpty {
                let to = (arena.contents() + first * stride).bindMemory(to: PaintVertex.self, capacity: vertices.count)
                for (i, v) in vertices.enumerated() { to[i] = PaintVertex(x: v.x, y: v.y, slot: v.slot + UInt32(row)) }
            }
            set.count = needed
            // A line row's lines lie as far on in the line arena as its vertices do in the vertex arena.
            set.slots += slots.map { slot in
                var slot = slot
                if slot.flags & PaintSlot.line != 0 { slot.lineDelta += Int32(lineFirst - first) }
                return slot
            }
            for i in marks.draws.indices { marks.draws[i].first += first }
            marks.slots = row ..< row + slots.count
            marks.casts = marks.casts.map { ($0.slot + row, $0.alpha) }
            kept.marks = marks
        }
        if kept.keep.edge {
            set.edges[n] = kept
        } else {
            set.shapes[n] = kept
            if kept.covers { set.covers.append(n) }
        }
        return kept
    }

    /// The most bytes of masks' pages a set keeps; past it they are dropped whole and kept again from nothing,
    /// so what is kept is what the pictures now painted read.
    package static let clipsMost = 1 << 30

    /// Says a picture seen under `world` is about to read and paint `set`'s cells of masks. A deep set whose cells
    /// were painted under another world drops its cells and pages and begins again, so a camera at rest keeps
    /// them all and a camera that moved paints them again; nil, a flat picture's, changes nothing.
    package func settleClips(world: Transform3?, in set: Set) {
        lock.lock()
        defer { lock.unlock() }
        guard let world, set.clipWorld != world else { return }
        if set.clipWorld != nil {
            // A picture being painted holds the pages it reads.
            set.clipPages = []
            set.clipCells = [:]
            set.filling += 1
        }
        set.clipWorld = world
    }

    /// The kept cell of the masks `key` names, where a picture that painted one has since been committed, and the
    /// set's cells are still of the picture's `world`.
    package func clipCell(_ key: ClipKey, in set: Set, world: Transform3? = nil) -> ClipCell? {
        lock.lock()
        defer { lock.unlock() }
        guard set.clipWorld == world else { return nil }
        return set.clipCells[key]
    }

    /// Room for a cell `w` by `h` in a page of `set`, `pageWidth` by `pageHeight`, all in the picture's pixels,
    /// each `by` texels a side: the picture that takes it copies the cell's coverage there and then says so
    /// with `publish`. Nil for a cell larger than a page, or where the set's cells are of another `world` than the
    /// picture's, as when a picture under another camera settled it meanwhile.
    package func reserveClip(width w: Int, height h: Int, pageWidth: Int, pageHeight: Int, by: Int, in set: Set, world: Transform3? = nil, device: MTLDevice) -> ClipCell? {
        lock.lock()
        defer { lock.unlock() }
        guard w <= pageWidth, h <= pageHeight, set.clipWorld == world else { return nil }
        if var page = set.clipPages.last {
            if page.x + w > pageWidth {
                page.y += page.shelf
                page.x = 0
                page.shelf = 0
            }
            if page.y + h <= pageHeight {
                let cell = ClipCell(texture: page.texture, x: page.x, y: page.y, rect: .zero, filling: set.filling)
                page.x += w
                page.shelf = max(page.shelf, h)
                set.clipPages[set.clipPages.count - 1] = page
                return cell
            }
        }
        if (set.clipPages.count + 1) * pageWidth * by * pageHeight * by > Self.clipsMost, !set.clipPages.isEmpty {
            // A picture being painted holds the pages it reads.
            set.clipPages = []
            set.clipCells = [:]
            set.filling += 1
        }
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .r8Unorm, width: pageWidth * by, height: pageHeight * by, mipmapped: false)
        d.usage = .shaderRead
        d.storageMode = .private
        guard let texture = device.makeTexture(descriptor: d) else { return nil }
        set.clipPages.append((texture, w, 0, h))
        return ClipCell(texture: texture, x: 0, y: 0, rect: .zero, filling: set.filling)
    }

    /// Says the cells are painted: a picture committed after this one reads them where they lie.
    package func publish(_ cells: [(key: ClipKey, cell: ClipCell)], in set: Set) {
        if cells.isEmpty { return }
        lock.lock()
        defer { lock.unlock() }
        for c in cells where c.cell.filling == set.filling && set.clipCells[c.key] == nil { set.clipCells[c.key] = c.cell }
    }

    /// Forgets what is kept of the item `keep` names, so the next view leaves it out and the next plan gives its
    /// marks, to be cut again: what a picture does to one it would now cut at another tolerance. Its marks stay in
    /// the arena unread, where a picture already painting reads them.
    package func stale(_ keep: FramePlan.Keep, in set: Set) {
        lock.lock()
        defer { lock.unlock() }
        let n = keep.shape
        if keep.edge {
            if n < set.edges.count { set.edges[n] = nil }
        } else if n < set.shapes.count {
            set.shapes[n] = nil
            set.covers.removeAll { $0 == n }
        }
    }

    /// The light's picture kept for casters that stand as `seen` does, where a picture committed before now drew it.
    func keptLight(_ seen: LightShade.Seen) -> LightShade.Picture? {
        lock.lock()
        defer { lock.unlock() }
        guard let light, light.seen == seen else { return nil }
        return light.picture
    }

    /// Says the light's picture of `seen` is drawn and committed: a picture committed after this one that sees the
    /// same reads it where it lies.
    func keepLight(_ seen: LightShade.Seen, _ picture: LightShade.Picture) {
        lock.lock()
        light = (seen, picture)
        lock.unlock()
    }

    /// The arena, its lines and the slot table of `set` as they stand: every item kept before now lies in them.
    package func frame(of set: Set) -> (arena: MTLBuffer?, lines: MTLBuffer?, slots: [PaintSlot]) {
        lock.lock()
        defer { lock.unlock() }
        return (set.arena, set.lineArena, set.slots)
    }
}
