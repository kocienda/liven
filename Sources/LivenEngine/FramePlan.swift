import CoreGraphics

/// One picture as a list of things to paint, in painter's order: what a frame draws and in what order, said as
/// data, which the painter paints. It holds no Metal.
package struct FramePlan {
    /// The frame's space.
    package var width: Double, height: Double
    /// The picture's pixels, before any supersampling.
    package var pixels: (width: Int, height: Int)
    /// The frame's space to the picture's pixels, top left origin: what `makeCanvas` scales a picture by.
    package var toPixels: CGAffineTransform = .identity
    /// Painter's order: each over everything before it.
    package var items: [Item] = []

    package init(width: Double, height: Double, pixels: (width: Int, height: Int), toPixels: CGAffineTransform = .identity, items: [Item] = [], view: PaintStore.View? = nil) {
        self.width = width
        self.height = height
        self.pixels = pixels
        self.toPixels = toPixels
        self.items = items
        self.view = view
    }

    /// What an item is of.
    package enum Source: Hashable {
        /// Shape `n`.
        case shape(Int)
        /// Shape `n`'s light edge.
        case edge(Int)
        /// Shape `n` as it stood `j` gaps of its echo ago.
        case echo(Int, Int)
        /// The ground, and with shots whatever stands in its place: a card, a scrim.
        case ground
        case card
        /// The light of shape `n`'s cell.
        case light(Int)
        /// The `j`th contact shadow drawn before shape `n`.
        case contact(Int, Int)
        /// The `j`th step of the lamp tinting shape `n`, drawn right after it.
        case lamp(Int, Int)
        /// A pip's window.
        case window
        /// A pile's window `i`.
        case pile(Int)
        /// A pile's tray.
        case tray
    }

    /// How an item reaches the picture.
    package enum Route {
        /// Its meshes go straight into the main pass.
        case direct
        /// Its operations are flattened into a layer, which is then set down as one quad.
        case layered
    }

    /// How an item with operations reaches the picture.
    package enum Way: Equatable {
        case direct, layered
    }

    /// The way of an item with these operations, at this alpha, under this shadow. Core Graphics flattens every
    /// shape in a transparency layer, so its marks fade as one and cast one shadow; the direct way is the cases
    /// where that layer changes nothing. One mark fades as a layer of it would, and a hard shadow of a mark in
    /// one color is the mark again, moved. Several marks at an alpha of 1 with no shadow are themselves.
    /// Everything else is flattened: several marks that fade or cast a shadow, any soft shadow, and a hard
    /// shadow of a gradient or a picture, whose alpha the shadow must follow.
    package static func way(_ ops: [PaintOp], opacity: Double, shadow: PaintShadow?) -> Way {
        let cast = shadow.flatMap { $0.color.w > 0 ? $0 : nil }
        var layers = false, pictures = false
        for op in ops {
            switch op {
            case .image: pictures = true
            case .beginLayer: layers = true
            default: break
            }
        }
        // A layer of its own inside its marks is set down among them, which a flattened item's cannot be: no
        // kind asks for both, and the painter refuses one that would.
        if layers { return opacity == 1 && cast == nil ? .direct : .layered }
        guard let cast else { return ops.count > 1 && opacity < 1 ? .layered : .direct }
        if cast.blur != 0 || ops.count > 1 || pictures { return .layered }
        if let ink = ops.first?.ink, case .gradient = ink { return .layered }
        return .direct
    }

    /// A shape whose outline an item is drawn inside, or under whose line it is, in the frame's space.
    package struct Mask: Hashable {
        package var shape: Int
        /// A traced line's width; nil for an outline's inside.
        package var width: Double?
        /// What the mask covers: where any part covers, each filled by its own rule. One part for a shape's own
        /// outline or a traced line; a union read only as a clip gives each operand as it stands
        /// so its coverage needs no boolean operation.
        package var parts: [Part]

        package struct Part: Hashable {
            package var path: CGPath
            package var rule: CGPathFillRule
            package init(path: CGPath, rule: CGPathFillRule, shape: Int) {
                self.path = path
                self.rule = rule
                self.shape = shape
            }

            /// The shape the part is the outline of: the mask's own, or an operand of a union.
            package var shape: Int
        }

        package init(shape: Int, width: Double? = nil, path: CGPath, rule: CGPathFillRule) {
            self.init(shape: shape, width: width, parts: [Part(path: path, rule: rule, shape: shape)])
        }

        package init(shape: Int, width: Double? = nil, parts: [Part]) {
            self.shape = shape
            self.width = width
            self.parts = parts
        }

        /// The box that holds every part.
        package var box: CGRect { parts.reduce(CGRect.null) { $0.union($1.path.boundingBoxOfPath) } }
    }

    /// What makes an item one that may be kept and used again: the shape it is of, whether it is the shape or
    /// its light edge, and the moment its shape and every shape it is drawn inside have stopped by. At any
    /// time past `from` the item is the same marks under the same transform, at the same alpha, inside the same
    /// masks.
    package struct Keep: Hashable {
        package var shape: Int
        package var edge = false
        package var from: Double

        package init(shape: Int, edge: Bool = false, from: Double) {
            self.shape = shape
            self.edge = edge
            self.from = from
        }
    }

    package struct Item {
        package var source: Source
        /// The shape's space to the frame's; the identity for operations already in the frame.
        package var transform: CGAffineTransform = .identity
        package var ops: [PaintOp] = []
        /// The item's alpha after any fade.
        package var opacity: Double = 1
        /// The style's shadow, in the picture's pixels.
        package var shadow: PaintShadow?
        /// In the order a clip narrows by them: the outlines, the item's own first and then each group's above it,
        /// then the lines in the same order.
        package var clips: [Mask] = []
        /// The moment the masks stand as, and the space they are in: a panel's transform, the identity for a
        /// whole frame. Two items whose masks are of the same shapes at one moment in one space share them.
        package var clipMoment: Double = 0
        package var clipSpace: CGAffineTransform = .identity
        /// A split shot's half in the picture's pixels, through a panel's transform where there is one.
        package var scissor: CGRect?
        package var route: Route
        /// Nil for a transient item.
        package var keep: Keep?
        /// Whether the drawing's store already holds the item, so the plan did not pose it or ask its kind for
        /// its marks: it carries what a frame alone decides, its shadow, its scissor and its masks' moment.
        package var stored = false
        /// For a stored item under a thing the Stage is moving: the affine, in the frame's space, its marks take
        /// after their own transform. An item planned afresh carries the affine in its transform.
        package var moved: CGAffineTransform?
        /// Whether a mask stands otherwise than it rests, moved with a thing the Stage is moving: its coverage
        /// is this picture's own, neither read from the store nor kept in it.
        package var clipsMoved = false

        package init(source: Source, transform: CGAffineTransform = .identity, ops: [PaintOp] = [], opacity: Double = 1, shadow: PaintShadow? = nil,
                     clips: [Mask] = [], clipMoment: Double = 0, clipSpace: CGAffineTransform = .identity, scissor: CGRect? = nil, route: Route,
                     keep: Keep? = nil, stored: Bool = false, moved: CGAffineTransform? = nil, clipsMoved: Bool = false) {
            self.source = source
            self.transform = transform
            self.ops = ops
            self.opacity = opacity
            self.shadow = shadow
            self.clips = clips
            self.clipMoment = clipMoment
            self.clipSpace = clipSpace
            self.scissor = scissor
            self.route = route
            self.keep = keep
            self.stored = stored
            self.moved = moved
            self.clipsMoved = clipsMoved
        }
    }

    /// What the plan was told the drawing's store holds, which the painter reads the stored items from.
    package var view: PaintStore.View?

    /// Whether an item with its marks hides everything painted before it: one solid rect in one color at an
    /// alpha of 1, inside no mask and no scissor, that holds the whole picture. A page's ground is one.
    package func covers(_ item: Item) -> Bool {
        guard item.opacity == 1, item.clips.isEmpty, item.scissor == nil, item.ops.count == 1, case .direct = item.route,
              case let .fill(path, _, .color(color), _) = item.ops[0], color.alpha == 1 else { return false }
        var rect = CGRect.zero
        guard path.isRect(&rect) else { return false }
        let m = item.transform.concatenating(toPixels)
        guard m.b == 0, m.c == 0 else { return false }
        return rect.applying(m).contains(CGRect(x: 0, y: 0, width: pixels.width, height: pixels.height))
    }

    /// Whether two items are drawn inside the same masks, under the same scissor: one after the other, they are
    /// one run under one set of masks.
    package static func sameClips(_ a: Item, _ b: Item) -> Bool {
        a.clips.count == b.clips.count && a.scissor == b.scissor
            && (a.clips.isEmpty || (a.clipMoment == b.clipMoment && a.clipSpace == b.clipSpace
                && zip(a.clips, b.clips).allSatisfy { $0.shape == $1.shape && $0.width == $1.width }))
    }

    /// How many items go by each route.
    package var routes: (direct: Int, layered: Int) {
        var out = (direct: 0, layered: 0)
        for item in items {
            switch item.route {
            case .direct: out.direct += 1
            case .layered: out.layered += 1
            }
        }
        return out
    }
}
