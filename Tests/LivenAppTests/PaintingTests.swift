import LivenAppCore
import LivenKit
import XCTest

/// What a paint field reads and writes, a gradient's stops as typed, and the names a Clip or a move's `along` offers.
final class PaintingTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    private func made(_ edit: Edit, on text: String) throws -> String {
        try Editing.preview(edit, on: try SceneFile(text: text)).text
    }

    private let scene = "size = [400, 300]\n\n[style.gradient.dusk]\nfrom = \"blue\"\nto = \"violet\"\n\n[[shape]]\nkind = \"rect\"\nat = [200, 150]\nsize = [100, 100]\n"

    private var style: Style { get throws { try XCTUnwrap(loadDrawing(text: scene, at: package.appendingPathComponent("Examples/new.toml")).env.style) } }

    /// A paint or a word key whose formula gives a word reads as written in its field, and an edit of another key
    /// leaves it as written rather than flattened to the word it gives.
    func testAWordFormulaReadsAsWrittenAndIsKeptByAnotherEdit() throws {
        let formula = "= mix('ink', 'blue', i / (n - 1))"
        let font = "= if i == 0 then 'IBM Plex Mono' else 'IBM Plex Serif'"
        let text = scene.replacingOccurrences(of: "kind = \"rect\"\n", with: "kind = \"rect\"\neach = 3\ncolor = \"\(formula)\"\nfont = \"\(font)\"\n")
        let file = try SceneFile(text: text)
        XCTAssertEqual(Painting.read(file.value(at: "shape[0].color"), style: try style), .color(formula))
        XCTAssertEqual(FieldValue.text(file.value(at: "shape[0].font")), font)
        let moved = try SceneFile(text: try made(Painting.set("stroke", named: "Stroke", to: .color("teal"), of: "shape[0]"), on: text))
        XCTAssertEqual(moved.value(at: "shape[0].color") as? String, formula)
        XCTAssertEqual(moved.value(at: "shape[0].font") as? String, font)
        XCTAssertEqual(moved.value(at: "shape[0].stroke") as? String, "teal")
    }

    func testAPaintIsAColorAGradientsNameOrAGradientWrittenInPlace() throws {
        let style = try style
        XCTAssertEqual(Painting.read(nil, style: style), .none)
        XCTAssertEqual(Painting.read("teal", style: style), .color("teal"))
        XCTAssertEqual(Painting.read("#ff8800", style: style), .color("#ff8800"))
        XCTAssertEqual(Painting.read("dusk", style: style), .gradient("dusk"))
        XCTAssertEqual(Painting.gradients(in: style), ["dusk"])
        let table: [String: Any] = ["stops": [[0, "blue"], [0.5, "white"], [1, "violet"]], "angle": 45]
        let inline = Gradient(stops: [.init(at: 0, color: "blue"), .init(at: 0.5, color: "white"), .init(at: 1, color: "violet")], angle: 45)
        XCTAssertEqual(Painting.read(table, style: style), .inline(inline))
        // A table that is no gradient is shown as one with no stops, to be written again.
        XCTAssertEqual(Painting.read(["stops": 3], style: style), .inline(Gradient(stops: [])))
    }

    func testEachPaintIsWrittenAsTheEngineReadsIt() throws {
        let url = package.appendingPathComponent("Examples/new.toml")
        let named = try made(Painting.set("color", named: "Color", to: .gradient("dusk"), of: "shape[0]"), on: scene)
        XCTAssertTrue(named.hasSuffix("color = \"dusk\"\n"), named)
        XCTAssertNoThrow(try loadDrawing(text: named, at: url))
        let two = Gradient(stops: [.init(at: 0, color: "blue"), .init(at: 1, color: "white")], angle: 90)
        let inline = try made(Painting.set("stroke", named: "Stroke", to: .inline(two), of: "shape[0]"), on: scene)
        XCTAssertTrue(inline.hasSuffix("stroke = { from = \"blue\", to = \"white\", angle = 90 }\n"), inline)
        XCTAssertNoThrow(try loadDrawing(text: inline, at: url))
        let three = Gradient(stops: [.init(at: 0, color: "blue"), .init(at: 0.5, color: "white"), .init(at: 1, color: "violet")], radial: true)
        let radial = try made(Painting.set("color", named: "Color", to: .inline(three), of: "shape[0]"), on: inline)
        XCTAssertTrue(radial.hasSuffix("stroke = { from = \"blue\", to = \"white\", angle = 90 }\ncolor = { stops = [[0, \"blue\"], [0.5, \"white\"], [1, \"violet\"]], radial = true }\n"), radial)
        XCTAssertEqual(Painting.read(try SceneFile(text: radial).value(at: "shape[0].color"), style: try style), .inline(three))
        XCTAssertNoThrow(try loadDrawing(text: radial, at: url))
        // A color over a gradient replaces it, and None takes the key away.
        let flat = try made(Painting.set("color", named: "Color", to: .color("teal"), of: "shape[0]"), on: radial)
        XCTAssertTrue(flat.hasSuffix("color = \"teal\"\n"), flat)
        XCTAssertEqual(try made(Painting.set("stroke", named: "Stroke", to: .none, of: "shape[0]"), on: inline), scene)
    }

    func testAGradientWrittenInPlaceStartsFromWhatTheKeyHolds() throws {
        let style = try style
        XCTAssertEqual(Painting.starting(from: .color("teal"), fallback: "blue", style: style),
                       Gradient(stops: [.init(at: 0, color: "teal"), .init(at: 1, color: "white")], angle: 90))
        XCTAssertEqual(Painting.starting(from: .gradient("dusk"), fallback: nil, style: style), style.gradients["dusk"])
        XCTAssertEqual(Painting.starting(from: .none, fallback: nil, style: style),
                       Gradient(stops: [.init(at: 0, color: "blue"), .init(at: 1, color: "white")], angle: 90))
    }

    func testStopsAreTypedAsPlacesAndColors() {
        let g = Gradient(stops: [.init(at: 0, color: "blue"), .init(at: 0.25, color: "white"), .init(at: 1, color: "#ff0000")])
        XCTAssertEqual(Painting.stopsText(g), "0 blue, 0.25 white, 1 #ff0000")
        XCTAssertEqual(Painting.stops("0 blue, 0.25 white, 1 #ff0000"), g.stops)
        // Colors alone are spread evenly.
        XCTAssertEqual(Painting.stops("blue, white, violet"), [.init(at: 0, color: "blue"), .init(at: 0.5, color: "white"), .init(at: 1, color: "violet")])
        for wrong in ["blue", "", "2 blue, 1 white", "0.5 blue, 0.2 white", "0 blue white, 1 red"] {
            XCTAssertNil(Painting.stops(wrong), wrong)
        }
    }

    func testTheOutlinesAKeyMayNameAreTheScenesNamedPathsRectsDiscsAndTexts() throws {
        let text = "size = [400, 300]\n\n[[shape]]\nkind = \"path\"\nid = \"road\"\nd = \"M 0 0 H 9\"\n\n[[shape]]\nkind = \"text\"\nid = \"word\"\ntext = \"hi\"\n\n[[shape]]\nkind = \"symbol\"\nid = \"star\"\nname = \"star.fill\"\n\n[[shape]]\nkind = \"rect\"\nid = \"card\"\n\n[[shape]]\nkind = \"disc\"\n\n[template.round]\nkind = \"disc\"\n\n[[shape]]\nlike = \"round\"\nid = \"coin\"\n"
        let file = try SceneFile(text: text)
        XCTAssertEqual(FieldValue.outlines(in: file), ["road", "word", "card", "coin"])
        XCTAssertEqual(FieldValue.outlines(in: file, except: "shape[3]"), ["road", "word", "coin"])
        XCTAssertEqual(FieldValue.outlines(in: file, kinds: ["path"]), ["road"])
        // A clip chosen is the `id` written, and None takes it away.
        let clipped = try made(FieldValue.set("clip", named: "Clip", to: "card", of: "shape[0]"), on: text)
        XCTAssertEqual(try SceneFile(text: clipped).value(at: "shape[0].clip") as? String, "card")
        XCTAssertEqual(try made(FieldValue.set("clip", named: "Clip", to: nil, of: "shape[0]"), on: clipped), text)
    }

    func testThePaintFieldsAreThePaintKeys() {
        // The fill's paint, the stroke's and the core's.
        for kind in ["path", "rect", "disc", "arc", "polygon", "star"] {
            XCTAssertEqual(ShapeFields.of(kind).filter { $0.control == .paint }.map(\.key), ["color", "stroke", "core"], kind)
        }
        // A line has no fill.
        XCTAssertEqual(ShapeFields.of("line").filter { $0.control == .paint }.map(\.key), ["stroke", "core"])
        XCTAssertNil(ShapeFields.of("path").first { $0.key == "color" }?.fallback)
        XCTAssertEqual(ShapeFields.of("rect").first { $0.key == "color" }?.fallback, "blue")
    }
}
