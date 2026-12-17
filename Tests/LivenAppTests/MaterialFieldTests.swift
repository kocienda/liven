import LivenAppCore
import LivenKit
import XCTest

/// The inspector's Material pop-up: declared once beside the glow, for every kind `ShapeKinds.all` lists and for a
/// group or a use; its items the materials the style may name; its one edit writing the key and "None" taking it out;
/// and the paragraph both connections tell of materials, with `liven materials` on Claude Code's allowlist.
final class MaterialFieldTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    let movie = "size = [400, 400]\nend = 1\n\n[[shape]]\nkind = \"rect\"\nat = [200, 200]\nsize = [100, 100]\n\n[group.box]\nat = [100, 100]\n"
    let shape = SceneFile.Address([.key("shape"), .index(0)])
    let group = SceneFile.Address([.key("group"), .key("box")])

    private func made(_ edit: Edit, on text: String) throws -> String {
        try Editing.preview(edit, on: try SceneFile(text: text)).text
    }

    /// Every kind the engine knows takes a material, as a group and a use do; a kind that is none takes none.
    func testEveryKindAndEveryGroupTakesAMaterial() {
        for kind in ShapeKinds.all { XCTAssertTrue(ShapeFields.takesMaterial(kind: kind.name), kind.name) }
        XCTAssertTrue(ShapeFields.takesMaterial(kind: nil))
        XCTAssertFalse(ShapeFields.takesMaterial(kind: "hexagon"))
        XCTAssertEqual(ShapeFields.material.key, "material")
        XCTAssertEqual(ShapeFields.material.label, "Material")
    }

    /// The items are the materials the style may name, in name order: with no style read, the library's laid under
    /// every style; in `neomod`, the same.
    func testTheItemsAreTheStylesMaterials() throws {
        let laid = ShapeFields.materials(in: nil)
        XCTAssertEqual(laid, ["air", "aluminum", "birch", "blood", "bone", "brass", "brick", "bronze", "canvas", "cardboard", "cartilage",
                              "ceramic", "chrome", "clay", "cloth", "coffee", "copper", "cotton", "denim", "ebony", "enamel", "fat",
                              "felt", "flesh", "glass", "glaze", "gloss-plastic", "gold", "granite", "hair", "hide", "honey", "ice",
                              "iron", "jelly", "keratin", "lacquer", "leaf", "leather", "limestone", "linen", "lip", "liquid",
                              "mahogany", "marble", "matte-plastic", "mercury", "metal", "milk", "muscle", "nail", "nylon", "oak",
                              "oil", "olive-oil", "paper", "pewter", "pine", "plaster", "plastic", "porcelain", "rubber", "rust",
                              "sandstone", "satin", "sclera", "seawater", "silk", "silver", "skin-deep", "skin-fair", "slate", "steel",
                              "stone", "suede", "tendon", "terracotta", "titanium", "velvet", "walnut", "water", "wax", "wine", "wood",
                              "wool"])
        XCTAssertEqual(ShapeFields.materials(in: try Style.load(name: "neomod", dir: nil, overrides: [:])), laid)
        // By family, as the pop-up lays them out: every name once, a family before its members.
        let families = ShapeFields.materialFamilies(in: nil)
        XCTAssertEqual(families.count, 20)
        XCTAssertEqual(families.flatMap { [$0.family] + $0.members }.sorted(), laid)
        XCTAssertEqual(families.first { $0.family == "metal" }?.members, ["aluminum", "brass", "bronze", "chrome", "copper", "gold", "iron", "pewter", "rust", "silver", "steel", "titanium"])
        XCTAssertEqual(families.first { $0.family == "air" }?.members, [])
    }

    /// One choice is one edit on the thing; "None" takes the key out, and on a thing with none changes nothing; the
    /// movie with a material written still loads.
    func testTheChoiceWritesTheKeyAndNoneTakesItOut() throws {
        let rubber = try made(ShapeFields.setMaterial("rubber", of: shape), on: movie)
        XCTAssertEqual(FieldValue.written("material", of: shape, in: try SceneFile(text: rubber)) as? String, "rubber")
        XCTAssertEqual(ShapeFields.setMaterial("rubber", of: shape).name, "Material")
        let metal = try made(ShapeFields.setMaterial("metal", of: group), on: rubber)
        XCTAssertEqual(FieldValue.written("material", of: group, in: try SceneFile(text: metal)) as? String, "metal")
        XCTAssertNoThrow(try loadDrawing(text: metal, at: package.appendingPathComponent("Examples/hello.toml")))
        let none = try made(ShapeFields.setMaterial(nil, of: shape), on: metal)
        XCTAssertNil(FieldValue.written("material", of: shape, in: try SceneFile(text: none)))
        XCTAssertEqual(try made(ShapeFields.setMaterial(nil, of: shape), on: movie), movie)
    }

    /// Both connections tell the same paragraph: what a material is, that a cast member names one, and the list.
    func testBothConnectionsTellOfMaterials() throws {
        let paragraph = ClaudeCode.materials
        for name in ShapeFields.materials(in: nil) { XCTAssertTrue(paragraph.contains("`\(name)`"), name) }
        XCTAssertTrue(paragraph.contains("A cast member you make names one"))
        let scene = URL(fileURLWithPath: "/fixed/card.liven"), liven = URL(fileURLWithPath: "/fixed/liven")
        let code = ClaudeCode.systemPrompt(scene: scene, reference: nil, checker: liven)
        XCTAssertTrue(code.contains(paragraph))
        XCTAssertTrue(code.contains("`\(liven.path) materials "))
        let api = AnthropicAPI.system(reference: nil).compactMap { $0["text"] as? String }.joined(separator: "\n")
        XCTAssertTrue(api.contains(paragraph))
        let run = ClaudeCode.arguments(session: UUID(), resuming: false, systemPrompt: "S", checker: liven)
        let allowed = run[run.firstIndex(of: "--allowedTools")! + 1]
        XCTAssertTrue(allowed.contains("Bash(\(liven.path) curves),Bash(\(liven.path) materials),Bash(\(liven.path) materials *)"), allowed)
    }
}
