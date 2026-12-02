import AppKit
import XCTest
@testable import LivenKit

/// The `layers` form laid out inside its box: Tug's golden suite read and laid out with no notes, every part inside
/// the box, the bands and cells in order and even, the crossings between their bands, the layout halving with its
/// box, and the floor, the cap and the notes of a slip.
final class LayersLayoutTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    func env() throws -> Env {
        Env(width: 1080, height: 1920, fps: 30, style: try Style.load(name: "tug", dir: nil, overrides: [:]), bindings: Bindings(),
            folder: FileManager.default.temporaryDirectory, lenient: false)
    }

    /// The golden fixture's one diagram entry.
    func golden() throws -> Table {
        let url = package.appendingPathComponent("Tests/LivenKitTests/Fixtures/diagrams/layers-suite.liven")
        let values = try TOML.parse(String(contentsOf: url, encoding: .utf8))
        let entry = try XCTUnwrap((values["diagram"] as? [Any])?.first as? [String: Any])
        return Table(entry, path: "diagram[0]")
    }

    func lay(_ t: Table, _ size: (w: Double, h: Double), limits: ClosedRange<Double>? = nil) throws -> (parts: [Pen.Part], notes: [String]) {
        var notes: [String] = []
        let layers = try Layers.read(t, notes: &notes)
        let parts = layers.layout(in: size, title: try t.string("title"), id: "d", path: t.path, env: try env(), limits: limits, notes: &notes)
        return (parts, notes)
    }

    /// What a part covers: a box's rect, a text's line by its measured width and type size, a line's span and a
    /// head's triangle.
    func rect(_ part: Pen.Part, _ env: Env) -> CGRect {
        switch part.mark {
        case let .band(r, _, _), let .cell(r, _), let .chip(r): return r
        case let .text(string, at, size, align, _, mono):
            let w = Fit.width(string, font: Fit.font(env, size: size, mono: mono))
            let x = align == .left ? Double(at.x) : align == .right ? Double(at.x) - w : Double(at.x) - w / 2
            return CGRect(x: x, y: Double(at.y) - size / 2, width: w, height: size)
        case let .rule(from, to, _), let .arrow(from, to, _):
            return CGRect(x: min(from.x, to.x), y: min(from.y, to.y), width: abs(from.x - to.x), height: abs(from.y - to.y))
        case let .head(tip, direction, length, half, _, _):
            switch direction {
            case .up, .down:
                return CGRect(x: Double(tip.x) - half, y: direction == .up ? Double(tip.y) : Double(tip.y) - length, width: 2 * half, height: length)
            case .left, .right:
                return CGRect(x: direction == .left ? Double(tip.x) : Double(tip.x) - length, y: Double(tip.y) - half, width: length, height: 2 * half)
            }
        case let .route(points, _, _, _, _):
            let xs = points.map(\.x), ys = points.map(\.y)
            return CGRect(x: xs.min() ?? 0, y: ys.min() ?? 0, width: (xs.max() ?? 0) - (xs.min() ?? 0), height: (ys.max() ?? 0) - (ys.min() ?? 0))
        case let .dot(center, radius, _):
            return CGRect(x: Double(center.x) - radius, y: Double(center.y) - radius, width: 2 * radius, height: 2 * radius)
        case let .state(r, _, _), let .ring(r, _, _):
            return r
        }
    }

    func box(_ parts: [Pen.Part], _ id: String) throws -> CGRect {
        let part = try XCTUnwrap(parts.first { $0.id == id }, id)
        switch part.mark {
        case let .band(r, _, _), let .cell(r, _), let .chip(r): return r
        default: XCTFail("\(id) is not a box"); return .zero
        }
    }

    func testTheGoldenSuiteLaysOutInsideItsBoxInOrder() throws {
        let (parts, notes) = try lay(try golden(), (960, 1500), limits: 1...1000)
        XCTAssertEqual(notes, [])
        let e = try env()
        let bounds = CGRect(x: -480, y: -750, width: 960, height: 1500).insetBy(dx: -0.5, dy: -0.5)
        for p in parts { XCTAssertTrue(bounds.contains(rect(p, e)), "\(p.id) \(rect(p, e))") }

        let bands = try (1...5).map { try box(parts, "d/layer-\($0)/band") }
        var cellHeights: Set<Double> = []
        for (i, band) in bands.enumerated() {
            if i > 0 { XCTAssertGreaterThan(band.minY, bands[i - 1].maxY, "bands in order, none overlapping") }
            let cells = parts.filter { $0.id.hasPrefix("d/layer-\(i + 1)/cell-") && !$0.id.dropFirst("d/layer-1/cell-".count).contains("/") }
                .map { p -> CGRect in if case let .cell(r, _) = p.mark { return r }; return .null }
            XCTAssertFalse(cells.isEmpty)
            for (k, c) in cells.enumerated() {
                XCTAssertTrue(band.contains(c), "cell inside its band")
                XCTAssertEqual(Double(c.width), Double(cells[0].width), accuracy: 1e-6, "cells of a layer equal in width")
                if k > 0 { XCTAssertGreaterThan(c.minX, cells[k - 1].maxX, "left to right, not overlapping") }
                cellHeights.insert((Double(c.height) * 1e6).rounded() / 1e6)
            }
        }
        XCTAssertEqual(cellHeights.count, 1, "every cell of the diagram the same height")

        for (n, part) in parts.enumerated() where part.id.hasSuffix("/band") {
            if case let .band(_, _, outside) = part.mark { XCTAssertEqual(outside, part.id == "d/layer-5/band", "\(n)") }
        }
        for n in 1...4 {
            let crossing = parts.filter { $0.id.hasPrefix("d/layer-\(n)/below/") }
            XCTAssertFalse(crossing.isEmpty, "layer \(n) has a crossing")
            for p in crossing {
                let r = rect(p, e)
                XCTAssertGreaterThanOrEqual(r.minY, bands[n - 1].maxY - 0.5, p.id)
                XCTAssertLessThanOrEqual(r.maxY, bands[n].minY + 0.5, p.id)
            }
            for id in ["down", "up", "down-head", "up-head", "via-chip", "via", "down-label-1", "up-label-1"] {
                XCTAssertTrue(crossing.contains { $0.id == "d/layer-\(n)/below/\(id)" }, "layer \(n) \(id)")
            }
        }
        XCTAssertFalse(parts.contains { $0.id.hasPrefix("d/layer-5/below") })
        XCTAssertEqual(parts.first?.id, "d/title")
        XCTAssertEqual(parts.first?.group, "d")
        XCTAssertTrue(parts.dropFirst().allSatisfy { $0.group.hasPrefix("d/layer-") })
    }

    func testTheLayoutHalvesWithItsBox() throws {
        let whole = try lay(try golden(), (960, 1500), limits: 1...1000).parts
        let half = try lay(try golden(), (480, 750), limits: 1...1000).parts
        XCTAssertEqual(whole.map(\.id), half.map(\.id))
        func numbers(_ m: Pen.Mark) -> [Double] {
            switch m {
            case let .band(r, radius, _), let .cell(r, radius): return [r.minX, r.minY, r.width, r.height].map(Double.init) + [radius]
            case let .chip(r): return [r.minX, r.minY, r.width, r.height].map(Double.init)
            case let .text(_, at, size, _, _, _): return [Double(at.x), Double(at.y), size]
            case let .rule(f, t, w), let .arrow(f, t, w): return [f.x, f.y, t.x, t.y].map(Double.init) + [w]
            case let .head(tip, _, l, h, w, _): return [Double(tip.x), Double(tip.y), l, h, w]
            case let .route(points, radius, w, _, _): return points.flatMap { [Double($0.x), Double($0.y)] } + [radius, w]
            case let .dot(c, radius, _): return [Double(c.x), Double(c.y), radius]
            case let .state(r, radius, _), let .ring(r, radius, _): return [r.minX, r.minY, r.width, r.height].map(Double.init) + [radius]
            }
        }
        for (a, b) in zip(whole, half) {
            if case let .text(s1, _, _, _, _, _) = a.mark, case let .text(s2, _, _, _, _, _) = b.mark { XCTAssertEqual(s1, s2, a.id) }
            for (x, y) in zip(numbers(a.mark), numbers(b.mark)) { XCTAssertEqual(y, x / 2, accuracy: 0.5, a.id) }
        }
    }

    func twoLayers(below: Any) -> Table {
        Table(["layers": [
            ["name": "Server", "below": below, "cells": [["name": "Save handler"], ["name": "Auth"]]],
            ["name": "Storage", "cells": [["name": "documents", "mono": true]]],
        ] as [Any]], path: "diagram[0]")
    }

    func testAStringCrossingIsOneArrowBothWaysWithItsLabelInAChip() throws {
        let e = try env()
        let (parts, notes) = try lay(twoLayers(below: "one transaction"), (960, 900), limits: 1...1000)
        XCTAssertEqual(notes, [])
        let top = try box(parts, "d/layer-1/band"), bottom = try box(parts, "d/layer-2/band")
        let crossing = parts.filter { $0.id.hasPrefix("d/layer-1/below/") }
        XCTAssertEqual(crossing.map(\.id), ["arrow", "head-down", "head-up", "chip", "label-1"].map { "d/layer-1/below/\($0)" })
        for p in crossing {
            let r = rect(p, e)
            XCTAssertGreaterThanOrEqual(r.minY, top.maxY - 0.5, p.id)
            XCTAssertLessThanOrEqual(r.maxY, bottom.minY + 0.5, p.id)
        }
        if case let .text(label, _, _, align, _, _) = try XCTUnwrap(crossing.last).mark {
            XCTAssertEqual(label, "one transaction")
            XCTAssertEqual(align, .center)
        }

        let long = "the patch as JSON with its revision and the user's selection and every change made since the last save was sent"
        let pair = try lay(twoLayers(below: ["down": long, "up": "the new revision"]), (960, 900), limits: 1...1000).parts
        let downLabels = pair.filter { $0.id.hasPrefix("d/layer-1/below/down-label-") }
        XCTAssertEqual(downLabels.count, 2, "a crossing's label wraps to two lines")
        if case let .text(second, _, _, align, _, _) = try XCTUnwrap(downLabels.last).mark {
            XCTAssertTrue(second.hasSuffix("…"))
            XCTAssertEqual(align, .right)
        }
        XCTAssertNil(pair.first { $0.id.contains("via") }, "no channel, no via chip")
    }

    func testASmallBoxHoldsItsTypeAtTheFloorAndCutsItsNames() throws {
        let e = try env()
        let layers: [Any] = (1...5).map { i in
            ["name": "Layer number \(i) with a long name", "cells": [["name": "A cell with a very long name indeed"], ["name": "Another long cell name"]]]
        }
        let (parts, notes) = try lay(Table(["layers": layers], path: "diagram[0]"), (300, 300))
        let floor = 0.022 * 1080
        guard case let .text(_, _, size, _, _, _) = try XCTUnwrap(parts.first { $0.id == "d/layer-1/name" }).mark else { return XCTFail() }
        XCTAssertEqual(size, floor, accuracy: 1e-9)
        XCTAssertTrue(notes.contains { $0.contains("least type") && $0.hasPrefix("`diagram[0]`") }, "\(notes)")
        XCTAssertTrue(notes.contains { $0.contains("runs past its box's height") }, "\(notes)")
        let cellName = try XCTUnwrap(parts.first { $0.id == "d/layer-1/cell-1/name" })
        if case let .text(shown, _, _, _, _, _) = cellName.mark { XCTAssertTrue(shown.hasSuffix("…"), shown) }
        _ = e
    }

    func testOneShortLayerIsHeldAtTheCapAndCenteredInItsBox() throws {
        let t = Table(["layers": [["name": "Disk", "cells": [["name": "File"]]]] as [Any]], path: "diagram[0]")
        let (parts, notes) = try lay(t, (960, 1500))
        XCTAssertEqual(notes, [])
        guard case let .text(_, _, size, _, _, _) = try XCTUnwrap(parts.first { $0.id == "d/layer-1/name" }).mark else { return XCTFail() }
        XCTAssertEqual(size, 0.05 * 1080, accuracy: 1e-9)
        XCTAssertEqual(Double(try box(parts, "d/layer-1/band").midY), 0, accuracy: 1e-9, "the stack centered in its box")
    }

    func notes(_ layers: [Any]) throws -> [String] {
        var notes: [String] = []
        _ = try Layers.read(Table(["layers": layers], path: "diagram[0]"), notes: &notes)
        return notes
    }

    func testEachSlipIsOneNoteNamingItsPlace() throws {
        let plain: [String: Any] = ["name": "L", "cells": [["name": "c"]]]
        let seven = try notes(Array(repeating: plain, count: 7))
        XCTAssertEqual(seven.count, 1)
        XCTAssertTrue(seven[0].hasPrefix("`diagram[0].layers`"), seven[0])

        let five = try notes([["name": "L", "cells": Array(repeating: ["name": "c"], count: 5)]])
        XCTAssertEqual(five, [five.first!])
        XCTAssertTrue(five[0].hasPrefix("`diagram[0].layers[0].cells`"), five[0])

        let tone = try notes([["name": "L", "tone": "good", "cells": [["name": "c"]]], plain])
        XCTAssertEqual(tone.count, 1)
        XCTAssertTrue(tone[0].hasPrefix("`diagram[0].layers[0].tone`"), tone[0])

        let last = try notes([plain, ["name": "L", "below": "x", "cells": [["name": "c"]]]])
        XCTAssertEqual(last.count, 1)
        XCTAssertTrue(last[0].hasPrefix("`diagram[0].layers[1].below`"), last[0])

        let key = try notes([["name": "L", "cells": [["name": "c", "key": 1]]]])
        XCTAssertEqual(key.count, 1)
        XCTAssertTrue(key[0].hasPrefix("`diagram[0].layers[0].cells[0].key`"), key[0])

        XCTAssertThrowsError(try notes([["name": "L"]])) { XCTAssertTrue("\($0)".contains("`diagram[0].layers[0].cells` is missing")) }
        XCTAssertThrowsError(try notes([]))
        XCTAssertThrowsError(try notes([["name": "L", "cells": [["sub": "no name"]]]]))
    }
}
