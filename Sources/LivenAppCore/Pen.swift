// What the pen's presses write. Insert ▸ Path starts drawing on the canvas: a click places a corner, a press and drag
// places a smooth point and pulls its handles, a click on the first point closes the path, Return or Escape ends it
// open, and a double-click places the last point and ends it. The finished path is one `[[shape]]`, its `box` its
// bounds, so its `d` is written in the box at one unit to a pixel and draws exactly where it was drawn, stroked in
// `ink`, written as one undo step; the window then selects it in point editing (`PointEditing`).

import CoreGraphics
import Foundation
import LivenKit

public struct Pen: Equatable {
    /// The points placed, in the frame's pixels, with the handles a drag pulled.
    public private(set) var points: [Guides.Point] = []
    /// Whether a click on the first point closed the path.
    public private(set) var closed = false

    public init() {}

    /// What a press did: placed a point, or closed the path, or ended it, either of which finishes it.
    public enum Press: Equatable { case placed, closed, ended }

    /// A press at a point of the frame. With two or more points placed, one within `radius` of the first closes the
    /// path; a double-click ends it, its first click having placed the last point.
    public mutating func press(x: Double, y: Double, clicks: Int, radius: Double) -> Press {
        if clicks >= 2 { return .ended }
        if points.count >= 2, hypot(Double(points[0].anchor.x) - x, Double(points[0].anchor.y) - y) <= radius {
            closed = true
            return .closed
        }
        points.append(Guides.Point(anchor: CGPoint(x: x, y: y)))
        return .placed
    }

    /// A drag from the point just placed: its outgoing handle follows the pointer and its incoming one stands opposite,
    /// so the point is smooth.
    public mutating func pull(x: Double, y: Double) {
        guard var p = points.last else { return }
        let q = CGPoint(x: x, y: y)
        p.outgoing = q
        p.incoming = CGPoint(x: 2 * p.anchor.x - q.x, y: 2 * p.anchor.y - q.y)
        points[points.count - 1] = p
    }

    /// The path as it stands, for the canvas to draw while drawing: an open path's ends have nothing past them.
    public var outline: PointEditing.Outline {
        var p = points
        if !closed, !p.isEmpty {
            p[0].incoming = nil
            p[p.count - 1].outgoing = nil
        }
        return PointEditing.Outline(subs: [.init(points: p, closed: closed)])
    }

    /// The shape's keys, in the space `origin` measures from (the frame's for a scene, the cast member's for a cast member drawn
    /// alone): `d` in a box of the outline's bounds, whole pixels, at least one each way, centered where the outline
    /// is; nil for fewer than two points.
    public func keys(in origin: SceneLayout.Origin = .frame) -> [(String, Any)]? {
        guard points.count >= 2 else { return nil }
        let scale = origin.scale == 0 ? 1 : origin.scale
        let r = -origin.tilt * .pi / 180
        let toOwn = CGAffineTransform(translationX: -origin.x, y: -origin.y)
            .concatenating(CGAffineTransform(rotationAngle: r))
            .concatenating(CGAffineTransform(scaleX: 1 / scale, y: 1 / scale))
        let own = outline.subs.map { sub in
            sub.points.map { Guides.Point(anchor: $0.anchor.applying(toOwn), incoming: $0.incoming?.applying(toOwn), outgoing: $0.outgoing?.applying(toOwn)) }
        }
        let placed = PointEditing.Outline(subs: [.init(points: own[0], closed: closed)])
        let bounds = placed.data.cgPath().boundingBoxOfPath
        let w = max(1, Int(Double(bounds.width).rounded(.up))), h = max(1, Int(Double(bounds.height).rounded(.up)))
        let at = [Int(Double(bounds.midX).rounded()), Int(Double(bounds.midY).rounded())]
        // The box's top left, so the box is the size and a unit of it is a pixel.
        let shift = CGAffineTransform(translationX: -(Double(at[0]) - Double(w) / 2), y: -(Double(at[1]) - Double(h) / 2))
        let boxed = PointEditing.Outline(subs: [.init(points: own[0].map {
            Guides.Point(anchor: $0.anchor.applying(shift), incoming: $0.incoming?.applying(shift), outgoing: $0.outgoing?.applying(shift))
        }, closed: closed)])
        return [("kind", "path"), ("d", boxed.d), ("box", [w, h]), ("stroke", "ink"), ("at", at), ("size", [w, h])]
    }

    /// The edit that writes the finished path as the last `[[shape]]`, named "Draw Path", and where it is written; nil
    /// for fewer than two points. `end`, where the file says none and the scene is not a still, is as Insert writes it;
    /// a cast member writes none, its time being the scene's, and neither does a shot's `list`, a breakdown's end being its
    /// shots'.
    public func edit(in file: SceneFile, origin: SceneLayout.Origin = .frame, until: Double, frames: Int, still: Bool, writesEnd: Bool = true,
                     list: ShapeList = .root) -> (Edit, SceneFile.Address)? {
        guard let keys = keys(in: origin) else { return nil }
        let count = list.count(in: file)
        let end = Inserting.end(until: until, frames: frames)
        let setsEnd = writesEnd && !still && list.shot == nil
        let edit = Edit("Draw Path") { file in
            if setsEnd, file.value(at: "end") == nil { try file.set(end, at: "end") }
            try file.append(keys, to: list.address)
        }
        return (edit, list.entry(count))
    }
}
