import LivenAppCore
import LivenKit
import XCTest

/// The inspector's glow fields: offered for every kind the engine lets glow and no other, held against
/// `ShapeKinds.all`; each written into the shape's `glow` table, the color starting it and taken away with it; and
/// each default the one the engine draws with.
final class GlowFieldsTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    let movie = "size = [400, 400]\nend = 1\n\n[[shape]]\nkind = \"rect\"\nat = [200, 200]\nsize = [100, 100]\n"
    let shape = SceneFile.Address([.key("shape"), .index(0)])

    private func made(_ edit: Edit, on text: String) throws -> String {
        try Editing.preview(edit, on: try SceneFile(text: text)).text
    }

    private func load(_ text: String) -> Error? {
        do {
            _ = try loadDrawing(text: text, at: package.appendingPathComponent("Examples/hello.toml"))
            return nil
        } catch {
            return error
        }
    }

    /// Every kind Insert places takes a glow, and is offered the fields; the forms of a member in depth and a route
    /// take none, and are offered none.
    func testTheGlowIsOfferedForEveryKindThatTakesOne() {
        let glow = "glow = { color = \"#ffcc00\", blur = 12 }\n"
        let needs = ["mark": "state = \"working\"\n", "symbol": "name = \"star.fill\"\n", "text": "text = \"A\"\n", "path": "d = \"M 0 0 L 20 10\"\n",
                     "polygon": "sides = 5\n", "star": "points = 5\n", "arc": "angles = [0, 180]\n", "line": "from = [100, 120]\nto = [300, 260]\n",
                     "limb": "from = [100, 120]\nto = [300, 260]\nwidth = [60, 30]\n", "crop": "crop = [0, 0, 10, 10]\nspan = [0, 1]\n", "picture": "path = \"nowhere.png\"\n"]
        for kind in ShapeKinds.all {
            XCTAssertEqual(ShapeFields.glows(kind.name), !ShapeKinds.uninserted.contains(kind.name), kind.name)
            guard ShapeFields.glows(kind.name), kind.name != "crop", kind.name != "picture" else { continue }
            let placed = TwoEndedKinds.names.contains(kind.name) ? "" : "at = [200, 200]\nsize = [240, 200]\n"
            let text = "size = [400, 400]\nend = 1\n\n[[shape]]\nkind = \"\(kind.name)\"\n\(needs[kind.name] ?? "")\(placed)\(glow)"
            XCTAssertNil(load(text), "a \(kind.name) glows")
        }
        XCTAssertFalse(ShapeFields.glows("hexagon"))
        XCTAssertEqual(ShapeFields.glow.map(\.key), ["glow.color", "glow.blur", "glow.amount"])
    }

    func testTheFieldsWriteTheGlowTable() throws {
        let color = ShapeFields.glow[0], blur = ShapeFields.glow[1], amount = ShapeFields.glow[2]
        // A blur or an amount on a shape with no glow writes nothing: a glow with no color is refused, and the
        // movie would stop drawing.
        XCTAssertEqual(try made(FieldValue.set(blur.key, named: blur.label, to: 30, of: shape), on: movie), movie)
        XCTAssertEqual(try made(FieldValue.set(amount.key, named: amount.label, to: 0.5, of: shape), on: movie), movie)
        let lit = try made(FieldValue.set(color.key, named: color.label, to: "amber", of: shape), on: movie)
        XCTAssertTrue(lit.contains("glow = { color = \"amber\" }"), lit)
        XCTAssertEqual(FieldValue.written("glow.color", of: shape, in: try SceneFile(text: lit)) as? String, "amber")
        let wider = try made(FieldValue.set(blur.key, named: blur.label, to: 30, of: shape), on: lit)
        XCTAssertTrue(wider.contains("glow = { color = \"amber\", blur = 30 }"), wider)
        // The color taken away takes the glow, which is nothing without it.
        let dark = try made(FieldValue.set(color.key, named: color.label, to: nil, of: shape), on: wider)
        XCTAssertFalse(dark.contains("glow"), dark)
    }

    /// A glow with its blur or its amount written as the field's default is the glow with neither written.
    func testEveryDefaultIsTheOneTheEngineDrawsWith() throws {
        func frame(_ keys: String) throws -> Data {
            let text = "size = [400, 400]\nend = 1\n\n[[shape]]\nkind = \"disc\"\nat = [200, 200]\nsize = [100, 100]\nglow = { color = \"#ffcc00\"\(keys) }\n"
            let drawing = try loadDrawing(text: text, at: package.appendingPathComponent("Examples/hello.toml"))
            return try XCTUnwrap(drawing.image(at: 0.5, panels: []).dataProvider?.data as Data?)
        }
        let plain = try frame("")
        for field in ShapeFields.glow.dropFirst() {
            let fallback = try XCTUnwrap(field.fallback, field.key)
            let key = field.key.split(separator: ".").last!
            XCTAssertEqual(try frame(", \(key) = \(fallback)"), plain, field.key)
        }
    }
}
