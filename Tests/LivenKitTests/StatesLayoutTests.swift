import AppKit
import XCTest
@testable import LivenKit

/// The `states` form laid out across the frame: Tug's golden `states-diff-store.json` rewritten as a Liven entry and
/// laid out inside its box with nothing noted, the main line in a row in the order written, a side state under its
/// own, each transition placed by its move, the start's dot before its state, the layout halving with its box, and the
/// floor's note; and in a scene, each state a group a thing can stand `on`.
final class StatesLayoutTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    func env() throws -> Env {
        Env(width: 1080, height: 1920, fps: 30, style: try Style.load(name: "tug", dir: nil, overrides: [:]), bindings: Bindings(),
            folder: FileManager.default.temporaryDirectory, lenient: false)
    }

    /// Tug's golden spec, rewritten by rote, its keyed table left out; `extra` added to its last state. Its `orient` is
    /// written across unless given, so these tests read the across layout whatever the box would choose.
    func diffStore(extra: String = "", orient: String? = "horizontal") -> String {
        """
        [[diagram]]
        form = "states"
        title = "The diff store only shows a reply to the request it last sent"
        \(orient.map { "orient = \"\($0)\"" } ?? "")
        start = "idle"
        states = [
          { id = "idle", name = "idle", sub = "nothing asked for yet" },
          { id = "loading", name = "loading", sub = "one request in flight" },
          { id = "ready", name = "ready", sub = "a payload to show", tone = "good"\(extra) },
          { id = "error", name = "error", sub = "a message, no payload", tone = "bad", under = "idle" },
        ]
        transitions = [
          { from = "idle", to = "loading", label = "requestDiff()" },
          { from = "loading", to = "ready", label = "the reply whose id matches", tone = "good" },
          { from = "ready", to = "loading", label = "Refresh: the old payload stays up meanwhile" },
          { from = "idle", to = "error", label = "asked with no connection", tone = "bad" },
          { from = "error", to = "loading", label = "asked again" },
        ]

        """
    }

    func lay(_ text: String, _ size: (w: Double, h: Double), limits: ClosedRange<Double>? = 1...1000) throws -> (parts: [Pen.Part], notes: [String]) {
        let values = try TOML.parse(text)
        let entry = Table(try XCTUnwrap((values["diagram"] as? [Any])?.first as? [String: Any]), path: "diagram[0]")
        var notes: [String] = []
        let figure = try StatesForm.read(entry, notes: &notes)
        let parts = figure.layout(in: size, title: try entry.string("title"), id: "d", path: "diagram[0]", env: try env(), limits: limits, notes: &notes)
        return (parts, notes)
    }

    func part(_ parts: [Pen.Part], _ id: String) throws -> Pen.Part { try XCTUnwrap(parts.first { $0.id == id }, id) }

    func box(_ parts: [Pen.Part], _ state: Int) throws -> CGRect {
        guard case let .state(r, _, _) = try part(parts, "d/state-\(state)/box").mark else { XCTFail("not a state"); return .zero }
        return r
    }

    func route(_ parts: [Pen.Part], _ id: String) throws -> [CGPoint] {
        guard case let .route(points, _, _, _, _) = try part(parts, "\(id)/line").mark else { XCTFail("\(id) has no line"); return [] }
        return points
    }

    func head(_ parts: [Pen.Part], _ id: String) throws -> (tip: CGPoint, direction: Pen.Direction) {
        guard case let .head(tip, direction, _, _, _, _) = try part(parts, "\(id)/head").mark else { XCTFail("\(id) has no head"); return (.zero, .up) }
        return (tip, direction)
    }

    /// What a part covers.
    func extent(_ part: Pen.Part, _ env: Env) -> CGRect {
        switch part.mark {
        case let .band(r, _, _), let .cell(r, _), let .chip(r), let .state(r, _, _), let .ring(r, _, _): return r
        case let .text(string, at, size, align, _, mono):
            let w = Fit.width(string, font: Fit.font(env, size: size, mono: mono))
            let x = align == .left ? Double(at.x) : align == .right ? Double(at.x) - w : Double(at.x) - w / 2
            return CGRect(x: x, y: Double(at.y) - size / 2, width: w, height: size)
        case let .rule(from, to, _), let .arrow(from, to, _):
            return CGRect(x: min(from.x, to.x), y: min(from.y, to.y), width: abs(from.x - to.x), height: abs(from.y - to.y))
        case let .route(points, _, _, _, _):
            let xs = points.map(\.x), ys = points.map(\.y)
            return CGRect(x: xs.min()!, y: ys.min()!, width: xs.max()! - xs.min()!, height: ys.max()! - ys.min()!)
        case let .dot(c, radius, _):
            return CGRect(x: Double(c.x) - radius, y: Double(c.y) - radius, width: 2 * radius, height: 2 * radius)
        case let .head(tip, direction, length, half, _, _):
            switch direction {
            case .up: return CGRect(x: Double(tip.x) - half, y: Double(tip.y), width: 2 * half, height: length)
            case .down: return CGRect(x: Double(tip.x) - half, y: Double(tip.y) - length, width: 2 * half, height: length)
            case .left: return CGRect(x: Double(tip.x), y: Double(tip.y) - half, width: length, height: 2 * half)
            case .right: return CGRect(x: Double(tip.x) - length, y: Double(tip.y) - half, width: length, height: 2 * half)
            }
        }
    }

    func testTheDiffStoreLaysOutInsideItsBoxWithNothingNoted() throws {
        let (parts, notes) = try lay(diffStore(), (960, 600))
        XCTAssertEqual(notes, [])
        let e = try env()
        let bounds = CGRect(x: -480, y: -300, width: 960, height: 600).insetBy(dx: -0.5, dy: -0.5)
        for p in parts { XCTAssertTrue(bounds.contains(extent(p, e)), "\(p.id) \(extent(p, e))") }
        // The figure fills its box one way.
        let all = parts.map { extent($0, e) }.reduce(CGRect.null) { $0.union($1) }
        XCTAssertTrue(all.width > 955 || all.height > 595, "\(all)")
        XCTAssertEqual(parts.first?.id, "d/title")
        for i in 1...4 {
            XCTAssertEqual(try part(parts, "d/state-\(i)/box").group, "d/state-\(i)")
            XCTAssertEqual(try part(parts, "d/state-\(i)/name").group, "d/state-\(i)")
        }
        XCTAssertTrue(parts.filter { $0.id.hasPrefix("d/transition-") || $0.id.hasPrefix("d/start") }.allSatisfy { $0.group == "d" })
        // Every label is drawn after every line, so no line crosses a chip.
        let lastLine = try XCTUnwrap(parts.lastIndex { $0.id.hasSuffix("/line") })
        let firstChip = try XCTUnwrap(parts.firstIndex { $0.id.hasSuffix("/chip") })
        XCTAssertLessThan(lastLine, firstChip)
    }

    func testTheMainLineStandsInARowAndTheSideStateUnderItsOwn() throws {
        let parts = try lay(diffStore(), (960, 600)).parts
        let (idle, loading, ready, error) = (try box(parts, 1), try box(parts, 2), try box(parts, 3), try box(parts, 4))
        XCTAssertEqual(idle.midY, loading.midY, accuracy: 1e-9)
        XCTAssertEqual(loading.midY, ready.midY, accuracy: 1e-9)
        XCTAssertLessThan(idle.maxX, loading.minX)
        XCTAssertLessThan(loading.maxX, ready.minX)
        XCTAssertEqual(idle.height, error.height, accuracy: 1e-9, "every state is one depth")
        XCTAssertGreaterThan(error.minY, idle.maxY, "the side state hangs beneath")
        XCTAssertEqual(error.midX, idle.midX, accuracy: 1e-9, "under the state it hangs beside")
        // A state's text is centered in its box.
        guard case let .text(name, at, _, align, role, _) = try part(parts, "d/state-2/name").mark else { return XCTFail() }
        XCTAssertEqual(name, "loading")
        XCTAssertEqual(at.x, loading.midX, accuracy: 1e-9)
        XCTAssertEqual(align, .center)
        XCTAssertEqual(role, .text)
        guard case let .state(_, _, tone) = try part(parts, "d/state-3/box").mark else { return XCTFail() }
        XCTAssertEqual(tone, .good)
    }

    func testEachTransitionIsPlacedByItsMove() throws {
        let parts = try lay(diffStore(), (960, 600)).parts
        let (idle, loading, ready, error) = (try box(parts, 1), try box(parts, 2), try box(parts, 3), try box(parts, 4))
        // A step: straight across from one state's end to the next's start, its head at the next.
        let step = try route(parts, "d/transition-1")
        XCTAssertEqual(step.count, 2)
        XCTAssertEqual(step[0].x, idle.maxX, accuracy: 1e-9)
        XCTAssertEqual(step[0].y, idle.midY, accuracy: 1e-9)
        XCTAssertEqual(step[1].y, idle.midY, accuracy: 1e-9)
        let stepHead = try head(parts, "d/transition-1")
        XCTAssertEqual(stepHead.direction, .right)
        XCTAssertEqual(stepHead.tip.x, loading.minX, accuracy: 1e-9)
        XCTAssertLessThan(step[1].x, stepHead.tip.x, "the line stops inside its head")
        // An over: up from the source's top, along a lane above the line, and down into the target's top.
        let over = try route(parts, "d/transition-3")
        XCTAssertEqual(over.count, 4)
        XCTAssertEqual(over[0].y, ready.minY, accuracy: 1e-9)
        XCTAssertLessThan(over[1].y, ready.minY)
        XCTAssertEqual(over[1].y, over[2].y, accuracy: 1e-9)
        XCTAssertTrue((loading.minX...loading.maxX).contains(over[3].x))
        XCTAssertEqual(try head(parts, "d/transition-3").direction, .down)
        XCTAssertEqual(try head(parts, "d/transition-3").tip.y, loading.minY, accuracy: 1e-9)
        // A drop: straight down from the state to the side state beneath it.
        let drop = try route(parts, "d/transition-4")
        XCTAssertEqual(drop[0].y, idle.maxY, accuracy: 1e-9)
        XCTAssertEqual(try head(parts, "d/transition-4").tip.y, error.minY, accuracy: 1e-9)
        XCTAssertEqual(try head(parts, "d/transition-4").direction, .down)
        // A back: out of the side state's flank, along the side row and up into the target's bottom.
        let back = try route(parts, "d/transition-5")
        XCTAssertEqual(back[0].x, error.maxX, accuracy: 1e-9)
        XCTAssertTrue((error.minY...error.maxY).contains(back[0].y))
        XCTAssertEqual(try head(parts, "d/transition-5").direction, .up)
        XCTAssertEqual(try head(parts, "d/transition-5").tip.y, loading.maxY, accuracy: 1e-9)
        // Each transition leaves its state from a dot, in its tone.
        guard case let .dot(origin, _, tone) = try part(parts, "d/transition-4/dot").mark else { return XCTFail() }
        XCTAssertEqual(origin, drop[0])
        XCTAssertEqual(tone, .bad)
        // Its label sits on it in a chip.
        guard case let .chip(chip) = try part(parts, "d/transition-1/chip").mark else { return XCTFail() }
        XCTAssertEqual(chip.midY, idle.midY, accuracy: 1e-9)
        XCTAssertTrue(chip.minX > idle.maxX && chip.maxX < loading.minX, "a step's label stands in the gap it crosses")
    }

    func testTheStartIsADotBeforeItsStateWithAnArrowIn() throws {
        let parts = try lay(diffStore(), (960, 600)).parts
        let idle = try box(parts, 1)
        guard case let .dot(c, _, _) = try part(parts, "d/start/dot").mark else { return XCTFail() }
        XCTAssertLessThan(c.x, idle.minX)
        XCTAssertEqual(c.y, idle.midY, accuracy: 1e-9)
        let h = try head(parts, "d/start")
        XCTAssertEqual(h.direction, .right)
        XCTAssertEqual(h.tip.x, idle.minX, accuracy: 1e-9)

        // A start on the line past its first state comes in from above, over the lanes' side.
        let later = try lay(diffStore().replacingOccurrences(of: "start = \"idle\"", with: "start = \"loading\""), (960, 600)).parts
        XCTAssertEqual(try head(later, "d/start").direction, .down)
        XCTAssertEqual(try head(later, "d/start").tip.y, try box(later, 2).minY, accuracy: 1e-9)
    }

    func testAnEndStateWearsASecondOutlineInsideItsFirst() throws {
        let parts = try lay(diffStore(extra: ", end = true"), (960, 600)).parts
        guard case let .ring(ring, _, tone) = try part(parts, "d/state-3/ring").mark else { return XCTFail() }
        let ready = try box(parts, 3)
        XCTAssertTrue(ready.contains(ring) && ring.width < ready.width)
        XCTAssertEqual(tone, .good)
        XCTAssertNil(parts.first { $0.id == "d/state-1/ring" })
    }

    func testTheLayoutHalvesWithItsBox() throws {
        let whole = try lay(diffStore(), (960, 600)).parts
        let half = try lay(diffStore(), (480, 300)).parts
        XCTAssertEqual(whole.map(\.id), half.map(\.id))
        for (a, b) in zip(whole, half) {
            let (ra, rb) = (extent(a, try env()), extent(b, try env()))
            XCTAssertEqual(rb.midX, ra.midX / 2, accuracy: 1e-6, a.id)
            XCTAssertEqual(rb.midY, ra.midY / 2, accuracy: 1e-6, a.id)
        }
    }

    func testATinyBoxIsNotedAtTheFloor() throws {
        let notes = try lay(diffStore(), (200, 100), limits: nil).notes
        // The figure is wider than its title here, so the title is not cut.
        XCTAssertEqual(notes, ["`diagram[0]` is drawn at its least type, 23.8 px", "`diagram[0]` runs past its box at its least type"])
    }

    func testInASceneEachStateIsAGroupAThingCanStandOn() throws {
        let url = package.appendingPathComponent("Examples/hello.toml")
        // A row of states wants a wide frame: the frame's floor is a share of its shorter side, the same here as on
        // the tall frame the other tests lay out on.
        let entry = diffStore().replacingOccurrences(of: "form = \"states\"\n", with: "form = \"states\"\nid = \"store\"\nsize = [1800, 900]\nat = [960, 540]\n")
        let text = "size = [1920, 1080]\n\n" + entry + "\n[[shape]]\nkind = \"rect\"\nid = \"marker\"\non = \"store/state-2/box\"\nsize = [20, 20]\n"
        let s = try XCTUnwrap(try loadDrawing(text: text, at: url) as? Scene)
        XCTAssertEqual(s.diagramNotes, [])
        XCTAssertNoThrow(try s.image(at: 0, panels: []))
        let store = try XCTUnwrap(s.groups.first { $0.name == "store" })
        XCTAssertEqual(store.address, SceneFile.Address([.key("diagram"), .index(0)]))
        for i in 1...4 {
            let g = try XCTUnwrap(s.groups.first { $0.name == "store/state-\(i)" })
            XCTAssertNil(g.address)
            XCTAssertEqual(g.parent.map { s.groups[$0].name }, "store")
        }
        let parts = s.actors.filter { s.diagramThings.contains($0.name) }
        XCTAssertFalse(parts.isEmpty)
        for p in parts { XCTAssertNil(p.address) }
        XCTAssertEqual(s.diagrams.first?.parts, parts.count, parts.map(\.name).joined(separator: " "))

        let rest = try XCTUnwrap(s.rest(at: SceneFile.Address([.key("shape"), .index(0)])))
        let loading = try box(try lay(diffStore(), (1800, 900), limits: nil).parts, 2)
        XCTAssertEqual(rest.x, 960 + Double(loading.midX), accuracy: 1e-6)
        XCTAssertEqual(rest.y, 540 + Double(loading.midY), accuracy: 1e-6)
    }
}
