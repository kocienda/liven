import AppKit
import XCTest
@testable import LivenKit

/// A `[[diagram]]` in a scene: it loads and draws in each built-in look, is addressed at its entry alone, draws
/// beneath the scene's own shapes, lets a thing land `on` one of its parts, survives a slot's reordering, and refuses
/// or notes as its entry asks.
final class DiagramSceneTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    var url: URL { package.appendingPathComponent("Examples/hello.toml") }

    /// The golden fixture's text, its diagram given `id` and any extra lines after `form`, and `tail` after it all.
    func fixture(id: String? = "stack", entry: String = "", tail: String = "") throws -> String {
        var text = try String(contentsOf: package.appendingPathComponent("Tests/LivenKitTests/Fixtures/diagrams/layers-suite.liven"), encoding: .utf8)
        let lines = (id.map { "id = \"\($0)\"\n" } ?? "") + entry
        text = text.replacingOccurrences(of: "form = \"layers\"\n", with: "form = \"layers\"\n" + lines)
        return text + tail
    }

    func scene(_ text: String, style: String? = nil) throws -> Scene {
        try XCTUnwrap(try loadDrawing(text: text, at: url, style: style) as? Scene)
    }

    func refusal(_ text: String) -> String {
        do { _ = try loadDrawing(text: text, at: url); return "" } catch { return "\(error)" }
    }

    func testTheFixtureDrawsInEveryLookAndIsAddressedAtItsEntryAlone() throws {
        for style in ["tug", "neomod", TooledPreset.name] {
            let s = try scene(try fixture(tail: "\n[[shape]]\nkind = \"rect\"\nid = \"marker\"\nat = [540, 100]\nsize = [40, 40]\n"), style: style)
            XCTAssertNoThrow(try s.image(at: 0, panels: []), style)
            let stack = try XCTUnwrap(s.groups.first { $0.name == "stack" })
            XCTAssertEqual(stack.address, SceneFile.Address([.key("diagram"), .index(0)]))
            for g in s.groups where g.name.hasPrefix("stack/") { XCTAssertNil(g.address, g.name) }
            let parts = s.actors.indices.filter { s.diagramThings.contains(s.actors[$0].name) }
            XCTAssertFalse(parts.isEmpty)
            for n in parts { XCTAssertNil(s.actors[n].address) }
            let marker = try XCTUnwrap(s.actors.firstIndex { $0.address == SceneFile.Address([.key("shape"), .index(0)]) })
            XCTAssertTrue(parts.allSatisfy { $0 < marker }, "a diagram draws beneath the movie's own shapes")
            XCTAssertEqual(s.diagrams.first?.parts, parts.count)
            XCTAssertTrue(s.summary.contains { $0.hasPrefix("  diagram stack (layers, \(parts.count) parts)") }, "\(s.summary)")
            XCTAssertFalse(s.summary.contains { $0.contains("stack/layer-") })
        }
    }

    func testAThingPlacedOnACellRestsAtThatCellsCenter() throws {
        let s = try scene(try fixture(tail: "\n[[shape]]\nkind = \"rect\"\nid = \"marker\"\non = \"stack/layer-2/cell-1\"\nsize = [20, 20]\n"))
        let rest = try XCTUnwrap(s.rest(at: SceneFile.Address([.key("shape"), .index(0)])))

        let values = try TOML.parse(try fixture())
        let entry = Table(try XCTUnwrap((values["diagram"] as? [Any])?.first as? [String: Any]), path: "diagram[0]")
        var notes: [String] = []
        let parts = try Layers.read(entry, notes: &notes)
            .layout(in: (960, 1500), title: try entry.string("title"), id: "stack", path: "diagram[0]", env: s.env, notes: &notes)
        guard case let .cell(cell, _) = try XCTUnwrap(parts.first { $0.id == "stack/layer-2/cell-1" }).mark else { return XCTFail() }
        XCTAssertEqual(rest.x, 540 + Double(cell.midX), accuracy: 1e-6)
        XCTAssertEqual(rest.y, 960 + Double(cell.midY), accuracy: 1e-6)
    }

    func testASlotFillLeavesTheDiagramsPartsAndTheFillsAddressWhereTheyWere() throws {
        let tail = """

        [[shape]]
        cast-member = "rig-folder"
        id = "folder"
        at = [540, 1700]

        [[shape]]
        kind = "rect"
        id = "letter"
        in = "folder/inside"
        at = [0, 0]
        size = [60, 80]

        """
        let s = try scene(try fixture(tail: tail), style: TooledPreset.name)
        let letter = try XCTUnwrap(s.actors.first { $0.address == SceneFile.Address([.key("shape"), .index(1)]) })
        XCTAssertFalse(s.diagramThings.contains(letter.name))
        let parts = s.actors.filter { s.diagramThings.contains($0.name) }
        XCTAssertEqual(parts.count, s.diagrams.first?.parts)
        for p in parts { XCTAssertNil(p.address) }
        for g in s.groups where g.name.hasPrefix("stack/") { XCTAssertNil(g.address, g.name) }
        XCTAssertNotNil(s.groups.first { $0.name == "folder" }?.address)
    }

    func testAnEntryThatLeavesNothingToDrawIsRefused() throws {
        let base = "size = [1080, 1920]\n[[diagram]]\nat = [540, 960]\n"
        let layers = "[[diagram.layers]]\nname = \"A\"\ncells = [{ name = \"c\" }]\n"
        func with(_ lines: String) -> String { base + lines + layers }
        XCTAssertTrue(refusal(with("size = [960, 900]\n")).contains("`diagram[0].form` is missing"))
        XCTAssertTrue(refusal(with("form = \"pie\"\nsize = [960, 900]\n")).contains("which is no form"))
        XCTAssertTrue(refusal(with("form = \"flow\"\nsize = [960, 900]\n")).contains("which Liven does not draw yet"))
        XCTAssertTrue(refusal(with("form = \"layers\"\n")).contains("`diagram[0].size`"))
        XCTAssertTrue(refusal(with("form = \"layers\"\nsize = [0, 10]\n")).contains("two numbers above 0"))
        XCTAssertTrue(refusal(with("form = \"layers\"\nsize = [960, 900]\neach = \"rows\"\n")).contains("takes no `each`"))
        XCTAssertTrue(refusal(with("form = \"layers\"\nsize = [960, 900]\ntitle = \"= join('a', 'b')\"\n")).contains("written as it stands"))
        XCTAssertTrue(refusal(with("form = \"layers\"\nsize = [960, 900]\nid = \"a.b\"\n")).contains("cannot have a dot"))
        let twice = with("form = \"layers\"\nsize = [960, 900]\nid = \"chart\"\n") + "\n[[shape]]\nkind = \"rect\"\nid = \"chart\"\nat = [0, 0]\nsize = [10, 10]\n"
        XCTAssertTrue(refusal(twice).contains("already a group's name"), refusal(twice))
    }

    /// The golden fixture's diagram moved into a movie's one shot, `intro`, of kind `kind`.
    func shotFixture(kind: String = "scene", entry: String = "") throws -> String {
        var text = try fixture(entry: entry)
        text = text.replacingOccurrences(of: "size = [1080, 1920]\n", with: "size = [1080, 1920]\n\n[shots]\nshoot = \"camera\"\n\n[shot.intro]\nkind = \"\(kind)\"\nlength = 3\n")
        text = text.replacingOccurrences(of: "[[diagram]]", with: "[[shot.intro.diagram]]")
        return text.replacingOccurrences(of: "[[diagram.layers]]", with: "[[shot.intro.diagram.layers]]")
    }

    func testADiagramInAShotIsLiftedIntoTheShotsGroupAndAddressedWhereTheFileWritesIt() throws {
        let s = try scene(try shotFixture())
        let stack = try XCTUnwrap(s.groups.first { $0.name == "intro/stack" })
        XCTAssertEqual(stack.address, SceneFile.Address([.key("shot"), .key("intro"), .key("diagram"), .index(0)]))
        XCTAssertEqual(stack.parent.map { s.groups[$0].name }, "intro")
        XCTAssertTrue(s.groups.contains { $0.name == "intro/stack/layer-1" })
        XCTAssertTrue(s.summary.contains { $0.hasPrefix("  diagram intro/stack (layers, ") }, "\(s.summary)")
        XCTAssertNoThrow(try s.image(at: 1, panels: []))
    }

    func testADiagramAShotsCannotHoldIsRefused() throws {
        let outside = try fixture().replacingOccurrences(of: "size = [1080, 1920]\n", with: "size = [1080, 1920]\n\n[shots]\nshoot = \"camera\"\n\n[shot.intro]\nkind = \"graphic\"\nlength = 3\n")
        XCTAssertTrue(refusal(outside).contains("`[[shot.<name>.diagram]]`"), refusal(outside))
        XCTAssertTrue(refusal(try shotFixture(kind: "camera")).contains("which Liven draws nothing for"))
        let on = refusal(try shotFixture(entry: "on = \"somewhere\"\n"))
        XCTAssertTrue(on.contains("stands a thing on an anchor"), on)
    }

    func testTheExampleDrawsInEveryLookWithNothingNoted() throws {
        let example = package.appendingPathComponent("Examples/layers.liven")
        for style in ["tug", "neomod", TooledPreset.name] {
            let s = try XCTUnwrap(try loadDrawing(text: String(contentsOf: example, encoding: .utf8), at: example, style: style) as? Scene)
            XCTAssertEqual(s.diagramNotes, [], style)
            XCTAssertEqual(s.diagrams.map(\.id), ["save"], style)
            XCTAssertNoThrow(try s.image(at: 1, panels: []), style)
        }
    }

    func testTheStatesExampleDrawsDownTheFrameInEveryLookWithNothingNoted() throws {
        let example = package.appendingPathComponent("Examples/states-diagram.liven")
        for style in ["tug", "neomod", TooledPreset.name] {
            let s = try XCTUnwrap(try loadDrawing(text: String(contentsOf: example, encoding: .utf8), at: example, style: style) as? Scene)
            XCTAssertEqual(s.diagramNotes, [], style)
            XCTAssertEqual(s.diagrams.map(\.id), ["link"], style)
            XCTAssertEqual(s.groups.map(\.name).filter { $0.hasPrefix("link/state-") }.sorted(), (1...5).map { "link/state-\($0)" }, style)
            XCTAssertNoThrow(try s.image(at: 1, panels: []), style)
        }
    }

    func testASlipIsNotedAndTheSceneStillLoads() throws {
        let colour = try scene(try fixture(entry: "colour = \"red\"\n"))
        XCTAssertTrue(colour.summary.contains("note: diagrams drawn with something left out, cut or over their budget (the movie draws as it is):"))
        XCTAssertTrue(colour.summary.contains { $0.contains("`diagram[0].colour`") }, "\(colour.summary)")

        let extra = (1...2).map { _ in "\n[[diagram.layers]]\nname = \"more\"\ncells = [{ name = \"c\" }]\n" }.joined()
        let seven = try scene(try fixture() + extra)
        XCTAssertTrue(seven.summary.contains { $0.contains("`diagram[0].layers` holds 7 layers") }, "\(seven.summary)")
    }
}
