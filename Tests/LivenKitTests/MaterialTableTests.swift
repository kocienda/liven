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

    /// Neomod writes the sixteen, each with the numbers the brief starts them at.
    func testNeomodWritesTheThirteen() throws {
        let neomod = try Style.load(name: "neomod", dir: nil, overrides: [:])
        XCTAssertEqual(neomod.materials.keys.sorted(), ["air", "bone", "cartilage", "clay", "cloth", "flesh", "glass", "jelly", "leaf", "metal", "muscle", "paper", "plastic", "rubber", "stone", "wood"])
        XCTAssertEqual(neomod.materials["rubber"], Material(bounce: 0.85, friction: 0.9, give: 0.06, ring: 0.4, weight: 1))
        XCTAssertEqual(neomod.materials["metal"], Material(bounce: 0.9, friction: 0.3, give: 0, ring: 0, weight: 4))
        XCTAssertEqual(neomod.materials["jelly"]?.ring, 1)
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
        XCTAssertEqual(tug.allMaterials.count, 16)
        XCTAssertNil(tug.material("unobtainium"))
        XCTAssertTrue("\(tug.unknownMaterial("unobtainium"))".contains("it has: air, bone, cartilage, clay, cloth"))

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

    /// `liven materials`' lines: each material with its five numbers in name order, then what the keys say.
    func testTheListing() throws {
        let lines = try Style.load(name: "neomod", dir: nil, overrides: [:]).materialsText
        XCTAssertEqual(lines.first, "air        bounce 0  friction 0  give 0  ring 0  weight 0.05")
        XCTAssertEqual(lines[2], "cartilage  bounce 0.6  friction 0.6  give 0.1  ring 0.5  weight 1.1")
        XCTAssertEqual(lines[14], "stone      bounce 0.6  friction 0.6  give 0  ring 0  weight 3")
        XCTAssertEqual(lines[15], "wood       bounce 0.6  friction 0.5  give 0  ring 0  weight 1.5")
        XCTAssertEqual(lines[16], "")
        XCTAssertTrue(lines.contains("give: how far it deforms, as a share of its size, 0 where a table leaves it out"))
    }

    /// `liven style` prints the tables, and what it prints reads back as the same materials.
    func testTheStyleTextCarriesTheTables() throws {
        let neomod = try Style.load(name: "neomod", dir: nil, overrides: [:])
        let text = neomod.toml
        XCTAssertTrue(text.contains("[material.rubber]\nbounce = 0.85\nfriction = 0.9\ngive = 0.06\nring = 0.4\nweight = 1.0\n"))
        XCTAssertEqual(try style(text).materials, neomod.materials)
    }
}
