import XCTest
@testable import LivenKit

/// A style's and a movie's `[material.<name>]` tables: the five keys, their ranges and refusals, Neomod's sixteen
/// lent to every style, a movie's own over its style's, and what `liven materials` and `liven style` print.
final class MaterialTableTests: XCTestCase {
    override func setUpWithError() throws { try requireCarried("neomod") }

    private func temporary() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("materials-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: dir) }
        return dir
    }

    private func style(_ text: String) throws -> Style {
        try Style(Table(try TOML.parse(text), path: "style"), source: "look.toml")
    }

    /// Neomod's library holds the sixteen and the families added beside them, each with the numbers the brief
    /// starts it at, in its `materials.toml`; its look writes none, so neomod draws from the library as every style does.
    func testNeomodsLibraryHoldsTheSixteenAndTheFamilies() throws {
        let neomod = try Style.load(name: "neomod", dir: nil, overrides: [:])
        XCTAssertTrue(neomod.materials.isEmpty, "its look writes none")
        XCTAssertEqual(neomod.allMaterials.keys.sorted(), Self.library)
        func physics(_ m: Material?) -> [Double]? { m.map { m in Material.keys.map { m[$0]! } } }
        XCTAssertEqual(physics(neomod.material("rubber")), [0.85, 0.9, 0.06, 0.4, 1])
        XCTAssertEqual(physics(neomod.material("metal")), [0.9, 0.3, 0, 0, 4])
        XCTAssertEqual(neomod.material("jelly")?.ring, 1)
    }

    /// The materials lent to every style, in name order.
    static let library = ["air", "aluminum", "birch", "blood", "bone", "brass", "brick", "bronze", "canvas", "cardboard", "cartilage",
                          "ceramic", "chrome", "clay", "cloth", "coffee", "copper", "cotton", "denim", "ebony", "enamel", "fat",
                          "felt", "flesh", "glass", "glaze", "gloss-plastic", "gold", "granite", "hair", "hide", "honey", "ice",
                          "iron", "jelly", "keratin", "lacquer", "leaf", "leather", "limestone", "linen", "lip", "liquid",
                          "mahogany", "marble", "matte-plastic", "mercury", "metal", "milk", "muscle", "nail", "nylon", "oak",
                          "oil", "olive-oil", "paper", "pewter", "pine", "plaster", "plastic", "porcelain", "rubber", "rust",
                          "sandstone", "satin", "sclera", "seawater", "silk", "silver", "skin-deep", "skin-fair", "slate", "steel",
                          "stone", "suede", "tendon", "terracotta", "titanium", "velvet", "walnut", "water", "wax", "wine", "wood",
                          "wool"]

    /// The twenty a library material may be like: the sixteen and the families added beside them.
    static let families = ["air", "bone", "cartilage", "ceramic", "clay", "cloth", "flesh", "glass", "hide", "jelly", "keratin", "leaf",
                           "liquid", "metal", "muscle", "paper", "plastic", "rubber", "stone", "wood"]

    /// Every material of the library past the twenty is like one of them and gives its own color, and reads back
    /// the `materials-library` spike's numbers through its chain, with physics of its own only where it writes some.
    func testTheLibraryIsWrittenByFamily() throws {
        let neomod = try Style.load(name: "neomod", dir: nil, overrides: [:])
        for name in Self.library where !Self.families.contains(name) {
            let m = try XCTUnwrap(neomod.material(name), name)
            XCTAssertTrue(Self.families.contains(m.like ?? ""), "\(name) is like \(m.like ?? "nothing")")
            XCTAssertNotNil(m.look.color, name)
        }
        for name in Self.families { XCTAssertNil(neomod.material(name)?.like, name) }
        let oak = try XCTUnwrap(neomod.material("oak")), wood = try XCTUnwrap(neomod.material("wood"))
        XCTAssertEqual(oak.like, "wood")
        XCTAssertEqual(oak.look.color, "#b08050")
        XCTAssertEqual(oak.look.grain, 0.7)
        XCTAssertEqual(oak.look.grainSize, 40)
        XCTAssertEqual(oak.look.mottle, 0.2)
        XCTAssertEqual(oak.look.highlight, wood.look.highlight, "what oak leaves out is wood's")
        XCTAssertEqual(oak.weight, wood.weight)
        let gold = try XCTUnwrap(neomod.material("gold"))
        XCTAssertEqual(gold.like, "metal")
        XCTAssertEqual(gold.weight, 7, "gold is heavier than its family")
        XCTAssertEqual(gold.bounce, neomod.material("metal")?.bounce)
        let water = try XCTUnwrap(neomod.material("water"))
        XCTAssertEqual(water.look.opacity, 0.35)
        XCTAssertEqual(water.bounce, 0)
    }

    /// A key a table leaves out is the neutral value, today's behavior.
    func testAKeyLeftOutIsNeutral() throws {
        let s = try style("[material.soft]\ngive = 0.3\n")
        XCTAssertEqual(s.materials["soft"], Material(bounce: 0.5, friction: 0.2, give: 0.3, ring: 0, weight: 1))
        XCTAssertEqual(Material.neutral, Material(bounce: 0.5, friction: 0.2, give: 0, ring: 0, weight: 1))
    }

    /// Each key is held to its range, and a refusal names the file, the table and the key.
    func testEachKeyIsHeldToItsRange() throws {
        for key in ["bounce", "friction", "give", "ring"] {
            for bad in ["-0.1", "1.5"] {
                XCTAssertThrowsError(try style("[material.odd]\n\(key) = \(bad)\n")) { error in
                    let said = "\(error)"
                    XCTAssertTrue(said.hasPrefix("look.toml: "), said)
                    XCTAssertTrue(said.contains("`style.material.odd.\(key)` is from 0 to 1"), said)
                }
            }
            XCTAssertNoThrow(try style("[material.edge]\n\(key) = 1\n"))
            XCTAssertNoThrow(try style("[material.edge]\n\(key) = 0\n"))
        }
        for bad in ["0", "-2"] {
            XCTAssertThrowsError(try style("[material.odd]\nweight = \(bad)\n")) { error in
                XCTAssertTrue("\(error)".contains("`style.material.odd.weight` is a number more than 0"), "\(error)")
            }
        }
        XCTAssertThrowsError(try style("[material.odd]\nshine = 1\n")) { error in
            XCTAssertTrue("\(error)".contains("look.toml: `style.material.odd.shine` is not a key here"), "\(error)")
        }
        XCTAssertThrowsError(try style("[material.odd]\nbounce = \"high\"\n")) { error in
            XCTAssertTrue("\(error)".contains("look.toml: `style.material.odd.bounce` must be a number"), "\(error)")
        }
    }

    /// A style that writes no materials is lent the fallback's, as its colors are; one that writes a name keeps its own.
    func testTheFallbacksMaterialsAreLent() throws {
        let tug = try Style.load(name: "tug", dir: nil, overrides: [:])
        XCTAssertTrue(tug.materials.isEmpty)
        XCTAssertEqual(tug.material("rubber")?.bounce, 0.85)
        XCTAssertEqual(tug.allMaterials.count, Self.library.count)
        XCTAssertNil(tug.material("unobtainium"))
        XCTAssertTrue("\(tug.unknownMaterial("unobtainium"))".contains("it has: air, aluminum, birch, blood, bone, brass"))

        let dir = try temporary()
        try "name = \"mine\"\n[palette]\nink = \"#000000\"\n[material.rubber]\nbounce = 0.2\n".write(to: dir.appendingPathComponent("mine.toml"), atomically: true, encoding: .utf8)
        let mine = try Style.load(name: "mine", dir: dir, overrides: [:])
        XCTAssertEqual(mine.material("rubber")?.bounce, 0.2, "a style's own wins")
        XCTAssertEqual(mine.material("rubber")?.give, 0, "and is replaced whole, its key left out neutral")
        XCTAssertEqual(mine.material("metal")?.weight, 4, "the rest are lent")
    }

    /// A refusal in a style file names that file.
    func testAStyleFilesRefusalNamesIt() throws {
        let dir = try temporary()
        let file = dir.appendingPathComponent("bad.toml")
        try "[material.rubber]\ngive = 2\n".write(to: file, atomically: true, encoding: .utf8)
        XCTAssertThrowsError(try Style.load(name: "bad", dir: dir, overrides: [:])) { error in
            XCTAssertTrue("\(error)".hasPrefix("\(file.path): "), "\(error)")
        }
    }

    /// A movie's own `[material.<name>]` stands over its style's by name, whole, and its refusal names the movie.
    func testAMoviesTableStandsOverItsStyles() throws {
        let dir = try temporary()
        let movie = dir.appendingPathComponent("movie.liven")
        let text = """
        size = [100, 100]
        [style]
        name = "neomod"
        [material.rubber]
        bounce = 0.3
        [material.foam]
        give = 0.4
        """
        let values = try TOML.parse(text)
        let s = try sceneStyle(Table(values, path: ""), at: movie, style: nil, styles: nil)
        XCTAssertEqual(s.material("rubber"), Material(bounce: 0.3))
        XCTAssertEqual(s.material("foam")?.give, 0.4)
        XCTAssertEqual(s.material("metal")?.weight, 4)

        let under = try TOML.parse("[style]\nname = \"neomod\"\n[style.material.metal]\nweight = 9\n")
        XCTAssertEqual(try sceneStyle(Table(under, path: ""), at: movie, style: nil, styles: nil).material("metal")?.weight, 9)

        let bad = try TOML.parse("[style]\nname = \"neomod\"\n[material.rubber]\nring = 3\n")
        XCTAssertThrowsError(try sceneStyle(Table(bad, path: ""), at: movie, style: nil, styles: nil)) { error in
            XCTAssertTrue("\(error)".hasPrefix("\(movie.path): `material.rubber.ring` is from 0 to 1"), "\(error)")
        }

        // The movie loads with its tables.
        try text.write(to: movie, atomically: true, encoding: .utf8)
        XCTAssertNoThrow(try loadDrawing(scene: movie))
    }

    /// `liven materials`' lines: each family in name order with its members indented under it, each line its five
    /// numbers as found and the look keys its own table writes, then what the keys say.
    func testTheListing() throws {
        let lines = try Style.load(name: "neomod", dir: nil, overrides: [:]).materialsText
        XCTAssertEqual(lines[0], "air             bounce 0  friction 0  give 0  ring 0  weight 0.05  look highlight, highlight_size")
        XCTAssertEqual(lines[1], "bone            bounce 0.55  friction 0.5  give 0.01  ring 0.3  weight 1.9  look highlight, highlight_size, scatter, scatter_color, mottle, mottle_size")
        XCTAssertEqual(lines[2], "  enamel        bounce 0.55  friction 0.5  give 0.01  ring 0.3  weight 1.9  look color, highlight, highlight_size, scatter, scatter_color, mottle, mottle_size, wet")
        XCTAssertEqual(lines[78], "wood            bounce 0.6  friction 0.5  give 0  ring 0  weight 1.5  look highlight, highlight_size, grain, grain_size")
        XCTAssertEqual(lines[82], "  oak           bounce 0.6  friction 0.5  give 0  ring 0  weight 1.5  look color, mottle, mottle_size, grain_size")
        XCTAssertEqual(lines[85], "")
        // Every material once, each family at the margin with its members under it.
        let named = lines[..<85].map { $0.split(separator: " ").first.map(String.init)! }
        XCTAssertEqual(named.sorted(), Self.library)
        XCTAssertEqual(lines[..<85].filter { !$0.hasPrefix(" ") }.map { String($0.split(separator: " ")[0]) }, Self.families)
        XCTAssertTrue(lines.contains("give: how far it deforms, as a share of its size, 0 where a table leaves it out"))
    }

    /// A material's chain is its name and each it is like in turn; its family the last; the families are the twenty.
    func testTheChainsAndTheFamilies() throws {
        let neomod = try Style.load(name: "neomod", dir: nil, overrides: [:])
        XCTAssertEqual(neomod.materialChain("oak"), ["oak", "wood"])
        XCTAssertEqual(neomod.materialChain("wood"), ["wood"])
        XCTAssertEqual(neomod.materialFamilies.map(\.family), Self.families)
        XCTAssertEqual(Style.underlayMaterialFamilies.map(\.family), Self.families)
        XCTAssertTrue(neomod.materialFamilies.first { $0.family == "wood" }!.members.contains("oak"))
        // A movie's own wood like the lent wood is still the family wood; its own oak like it stands under it.
        let own = try style("[material.wood]\nlike = \"wood\"\nweight = 2\n[material.crate]\nlike = \"oak\"\n")
        XCTAssertEqual(own.materialChain("wood"), ["wood"])
        XCTAssertEqual(own.materialChain("crate"), ["crate", "oak", "wood"])
        XCTAssertTrue(own.materialFamilies.first { $0.family == "wood" }!.members.contains("crate"))
    }

    /// `liven style` prints the tables, and what it prints reads back as the same materials.
    func testTheStyleTextCarriesTheTables() throws {
        let own = try style("[material.rubber]\nbounce = 0.85\nfriction = 0.9\ngive = 0.06\nring = 0.4\nweight = 1\n")
        let text = own.toml
        XCTAssertTrue(text.contains("[material.rubber]\nbounce = 0.85\nfriction = 0.9\ngive = 0.06\nring = 0.4\nweight = 1.0\n"), text)
        XCTAssertEqual(try style(text).materials, own.materials)
    }
}
