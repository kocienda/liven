import CoreGraphics

/// One picture as a list of things to paint, in painter's order: what `Scene.paint` walks, said as data, so a
/// painter that is not Core Graphics can make the same picture. It holds no Metal.
struct FramePlan {
    /// The frame's space.
    var width: Double, height: Double
    /// The picture's pixels, before any supersampling.
    var pixels: (width: Int, height: Int)
    /// The frame's space to the picture's pixels, top left origin: what `makeCanvas` scales a picture by.
    var toPixels: CGAffineTransform = .identity
    /// Painter's order: each over everything before it.
    var items: [Item] = []

    /// What an item is of.
    enum Source: Hashable {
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
    enum Route {
        /// Its meshes go straight into the main pass.
        case direct
        /// Its operations are flattened into a layer, which is then set down as one quad.
        case layered
    }

    /// How an item with operations reaches the picture.
    enum Way: Equatable {
        case direct, layered
    }

    /// The way of an item with these operations, at this alpha, under this shadow. Core Graphics flattens every
    /// shape in a transparency layer, so its marks fade as one and cast one shadow; the direct way is the cases
    /// where that layer changes nothing. One mark fades as a layer of it would, and a hard shadow of a mark in
    /// one color is the mark again, moved. Several marks at an alpha of 1 with no shadow are themselves.
    /// Everything else is flattened: several marks that fade or cast a shadow, any soft shadow, and a hard
    /// shadow of a gradient or a picture, whose alpha the shadow must follow.
    static func way(_ ops: [PaintOp], opacity: Double, shadow: PaintShadow?) -> Way {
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
    struct Mask: Hashable {
        var shape: Int
        /// A traced line's width; nil for an outline's inside.
        var width: Double?
        /// What the mask covers: where any part covers, each filled by its own rule. One part for a shape's own
        /// outline or a traced line; a union read only as a clip gives each operand as it stands
        /// (`Scene.clipParts`), so its coverage needs no boolean operation.
        var parts: [Part]

        struct Part: Hashable {
            var path: CGPath
            var rule: CGPathFillRule
            /// The shape the part is the outline of: the mask's own, or an operand of a union.
            var shape: Int
        }

        init(shape: Int, width: Double? = nil, path: CGPath, rule: CGPathFillRule) {
            self.init(shape: shape, width: width, parts: [Part(path: path, rule: rule, shape: shape)])
        }

        init(shape: Int, width: Double? = nil, parts: [Part]) {
            self.shape = shape
            self.width = width
            self.parts = parts
        }

        /// The box that holds every part.
        var box: CGRect { parts.reduce(CGRect.null) { $0.union($1.path.boundingBoxOfPath) } }
    }

    /// What makes an item one that may be kept and used again: the shape it is of, whether it is the shape or
    /// its light edge, and the moment its shape and every shape it is drawn inside have stopped by. At any
    /// time past `from` the item is the same marks under the same transform, at the same alpha, inside the same
    /// masks.
    struct Keep: Hashable {
        var shape: Int
        var edge = false
        var from: Double
    }

    struct Item {
        var source: Source
        /// The shape's space to the frame's; the identity for operations already in the frame.
        var transform: CGAffineTransform = .identity
        var ops: [PaintOp] = []
        /// The item's alpha after any fade.
        var opacity: Double = 1
        /// The style's shadow, in the picture's pixels.
        var shadow: PaintShadow?
        /// As `Scene.clip` narrows by them: the outlines, the item's own first and then each group's above it,
        /// then the lines in the same order.
        var clips: [Mask] = []
        /// The moment the masks stand as, and the space they are in: a panel's transform, the identity for a
        /// whole frame. Two items whose masks are of the same shapes at one moment in one space share them.
        var clipMoment: Double = 0
        var clipSpace: CGAffineTransform = .identity
        /// A split shot's half in the picture's pixels, through a panel's transform where there is one.
        var scissor: CGRect?
        var route: Route
        /// Nil for a transient item.
        var keep: Keep?
        /// Whether the drawing's store already holds the item, so the plan did not pose it or ask its kind for
        /// its marks: it carries what a frame alone decides, its shadow, its scissor and its masks' moment.
        var stored = false
        /// For a stored item under a thing the Stage is moving: the affine, in the frame's space, its marks take
        /// after their own transform. An item planned afresh carries the affine in its transform.
        var moved: CGAffineTransform?
        /// Whether a mask stands otherwise than it rests, moved with a thing the Stage is moving: its coverage
        /// is this picture's own, neither read from the store nor kept in it.
        var clipsMoved = false
    }

    /// What the plan was told the drawing's store holds, which the painter reads the stored items from.
    var view: PaintStore.View?

    /// Whether an item with its marks hides everything painted before it: one solid rect in one color at an
    /// alpha of 1, inside no mask and no scissor, that holds the whole picture. A page's ground is one.
    func covers(_ item: Item) -> Bool {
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
    static func sameClips(_ a: Item, _ b: Item) -> Bool {
        a.clips.count == b.clips.count && a.scissor == b.scissor
            && (a.clips.isEmpty || (a.clipMoment == b.clipMoment && a.clipSpace == b.clipSpace
                && zip(a.clips, b.clips).allSatisfy { $0.shape == $1.shape && $0.width == $1.width }))
    }

    /// How many items go by each route.
    var routes: (direct: Int, layered: Int) {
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
