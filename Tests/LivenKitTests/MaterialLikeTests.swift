import XCTest
import CoreGraphics
import LivenEngine
@testable import LivenKit

/// A material as one table of data: the lit finish's look keys, `color` and `opacity` beside its physics, its family
/// named by `like` and every key it leaves out found up the chain, the refusals of a `like` that names nothing or
/// comes back to itself, and a lit mesh painted in its material's color and opacity where it writes neither.
final class MaterialLikeTests: XCTestCase {
    override func setUpWithError() throws { try requireCarried("neomod") }

    private func style(_ text: String) throws -> Style {
        try Style(Table(try TOML.parse(text), path: "style"), source: "look.toml")
    }

    private func refusal(_ text: String) -> String {
        do {
            _ = try style(text)
            return ""
        } catch {
            return "\(error)"
        }
    }

    // MARK: The look keys

    func testATableReadsTheLookKeys() throws {
        let s = try style("""
        [material.oak]
        bounce = 0.4
        color = "#a07040"
        opacity = 0.9
        highlight = 0.2
        highlight_size = 0.5
        scatter = 0.1
        scatter_color = "#ff8800"
        mottle = 0.3
        mottle_size = 6
        grain = 0.7
        grain_size = 40
        sheen = 0.2
        sheen_color = "#ffffff"
        wet = 0.1
        """)
        let oak = try XCTUnwrap(s.material("oak"))
        XCTAssertEqual(oak.bounce, 0.4)
        XCTAssertEqual(oak.look.color, "#a07040")
        XCTAssertEqual(oak.look.opacity, 0.9)
        XCTAssertEqual(oak.look.highlight, 0.2)
        XCTAssertEqual(oak.look.highlightSize, 0.5)
        XCTAssertEqual(oak.look.scatter, 0.1)
        XCTAssertEqual(oak.look.scatterColor, "#ff8800")
        XCTAssertEqual(oak.look.mottle, 0.3)
        XCTAssertEqual(oak.look.mottleSize, 6)
        XCTAssertEqual(oak.look.grain, 0.7)
        XCTAssertEqual(oak.look.grainSize, 40)
        XCTAssertEqual(oak.look.sheen, 0.2)
        XCTAssertEqual(oak.look.sheenColor, "#ffffff")
        XCTAssertEqual(oak.look.wet, 0.1)
        XCTAssertEqual(Material.neutral.look, Material.Look(), "a material that writes no look has none")
    }

    /// Wear and its color are look keys, chained by `like` and moved by the dial from the caricature's to the real
    /// end's; a wear past 1 is refused.
    func testWearIsALookKeyTheDialMoves() throws {
        let s = try style("""
        [material.step]
        wear = 0.2
        wear_color = "#ffffff"

        [material.step.real]
        wear = 0.8

        [material.tread]
        like = "step"
        """)
        let tread = try XCTUnwrap(s.material("tread"))
        XCTAssertEqual(tread.look.wear, 0.2)
        XCTAssertEqual(tread.look.wearColor, "#ffffff")
        XCTAssertEqual(try XCTUnwrap(tread.dialed(0.5, style: s).look.wear), 0.5, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(tread.dialed(1, style: s).look.wear), 0.8, accuracy: 1e-9)
        XCTAssertTrue(refusal("[material.step]\nwear = 1.5").contains("from 0 to 1"))
    }

    func testTheLookKeysAreHeldToTheirRanges() {
        for key in ["opacity", "highlight", "highlight_size", "scatter", "mottle", "grain", "sheen", "wet"] {
            let why = refusal("[material.odd]\n\(key) = 1.5\n")
            XCTAssertTrue(why.hasPrefix("look.toml: "), why)
            XCTAssertTrue(why.contains("`style.material.odd.\(key)` is from 0 to 1"), why)
        }
        for key in ["mottle_size", "grain_size"] {
            let why = refusal("[material.odd]\n\(key) = 0\n")
            XCTAssertTrue(why.contains("`style.material.odd.\(key)` is a length, px of its member's own space, more than 0"), why)
        }
        XCTAssertTrue(refusal("[material.odd]\ncolor = 3\n").contains("`style.material.odd.color`"))
        XCTAssertTrue(refusal("[material.odd]\nfinish = \"lit\"\n").contains("look.toml: `style.material.odd.finish` is not a key here"))
    }

    // MARK: The chain

    func testAKeyLeftOutIsItsFamilysThenItsFamilysFamilysThenNeutral() throws {
        let s = try style("""
        [material.timber]
        bounce = 0.6
        give = 0.05
        mottle = 0.2
        [material.oak]
        like = "timber"
        give = 0.1
        grain = 0.7
        [material.bog-oak]
        like = "oak"
        color = "#302010"
        """)
        let bog = try XCTUnwrap(s.material("bog-oak"))
        XCTAssertEqual(bog.like, "oak")
        XCTAssertEqual(bog.look.color, "#302010", "its own")
        XCTAssertEqual(bog.give, 0.1, "its family's, written there")
        XCTAssertEqual(bog.look.grain, 0.7)
        XCTAssertEqual(bog.bounce, 0.6, "its family's family's")
        XCTAssertEqual(bog.look.mottle, 0.2)
        XCTAssertEqual(bog.weight, Material.neutral.weight, "neutral, written nowhere up the chain")
        XCTAssertNil(bog.look.sheen)
        XCTAssertEqual(s.material("oak")?.give, 0.1, "a key written wins over the family's")
    }

    func testAFamilyIsFoundAmongTheLentMaterials() throws {
        let s = try style("[material.oak]\nlike = \"wood\"\ncolor = \"#a07040\"\n")
        let oak = try XCTUnwrap(s.material("oak")), wood = try XCTUnwrap(Style.underlayMaterials["wood"])
        XCTAssertEqual(oak.weight, wood.weight)
        XCTAssertEqual(oak.friction, wood.friction)
        XCTAssertEqual(oak.look.color, "#a07040")
    }

    /// A `like` naming its own name is the material of that name lent under it, so a style or a movie changes one
    /// key of a lent material and keeps the rest.
    func testALikeOfItsOwnNameIsTheLentOne() throws {
        let s = try style("[material.wood]\nlike = \"wood\"\nbounce = 0.1\n")
        let wood = try XCTUnwrap(s.material("wood")), lent = try XCTUnwrap(Style.underlayMaterials["wood"])
        XCTAssertEqual(wood.bounce, 0.1)
        XCTAssertEqual(wood.weight, lent.weight)
        XCTAssertEqual(wood.friction, lent.friction)
        let why = refusal("[material.quartz]\nlike = \"quartz\"\n")
        XCTAssertTrue(why.contains("`style.material.quartz.like` names `quartz`, and none of that name is lent under it: quartz ← quartz"), why)
    }

    /// A family the style changes is the one every material `like` it reads.
    func testAChangedFamilyCarriesIntoItsMembers() throws {
        let s = try style("[material.wood]\nweight = 7\n[material.oak]\nlike = \"wood\"\n")
        XCTAssertEqual(s.material("oak")?.weight, 7)
    }

    func testALikeOfNoMaterialIsRefusedWithTheChain() {
        let why = refusal("[material.oak]\nlike = \"timber\"\n[material.timber]\nlike = \"lumber\"\n")
        XCTAssertTrue(why.hasPrefix("look.toml: "), why)
        XCTAssertTrue(why.contains("`style.material.timber.like` names `lumber`, which no material is"), why)
        XCTAssertTrue(refusal("[material.oak]\nlike = \"lumber\"\n").contains("oak ← lumber"))
        XCTAssertTrue(refusal("[material.oak]\nlike = \"\"\n").contains("`style.material.oak.like` names the material it is like"))
    }

    func testAChainThatComesBackIsRefusedWithTheChain() {
        let why = refusal("[material.a]\nlike = \"b\"\n[material.b]\nlike = \"c\"\n[material.c]\nlike = \"a\"\n")
        XCTAssertTrue(why.contains("its chain comes back to itself: a ← b ← c ← a"), why)
    }

    /// A movie's own table may be like its style's or a lent material, and its refusal names the movie.
    func testAMoviesTableIsLikeAnother() throws {
        let movie = FileManager.default.temporaryDirectory.appendingPathComponent("like-\(UUID().uuidString).liven")
        let good = try TOML.parse("[style]\nname = \"neomod\"\n[material.oak]\nlike = \"wood\"\ngive = 0.2\n")
        let s = try sceneStyle(Table(good, path: ""), at: movie, style: nil, styles: nil)
        XCTAssertEqual(s.material("oak")?.give, 0.2)
        XCTAssertEqual(s.material("oak")?.weight, s.material("wood")?.weight)
        let bad = try TOML.parse("[style]\nname = \"neomod\"\n[material.oak]\nlike = \"lumber\"\n")
        XCTAssertThrowsError(try sceneStyle(Table(bad, path: ""), at: movie, style: nil, styles: nil)) { error in
            XCTAssertTrue("\(error)".hasPrefix("\(movie.path): `material.oak.like` names `lumber`"), "\(error)")
        }
    }

    /// `liven style` prints the keys a table writes and its `like`, and they read back as the same material.
    func testTheStyleTextCarriesTheLikeAndTheLook() throws {
        let s = try style("[material.oak]\nlike = \"wood\"\ngive = 0.2\ncolor = \"#a07040\"\ngrain = 0.7\n")
        let text = s.toml
        XCTAssertTrue(text.contains("[material.oak]\nlike = \"wood\"\ngive = 0.2\ncolor = \"#a07040\"\ngrain = 0.7\n"), text)
        XCTAssertEqual(try style(text).material("oak"), s.material("oak"))
    }

    // MARK: A lit mesh takes its material's color and opacity

    private func load(_ shape: String, materials: String = "[material.oak]\nlike = \"wood\"\ncolor = \"#a07040\"\nopacity = 0.5\n") throws -> (Scene, Int) {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("lit-material-\(UUID().uuidString)")
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        try """
        material = "oak"

        [group.body]
        joint = [0, 0, 0]

        [[shape]]
        in = "body"
        id = "ball"
        kind = "mesh"
        axis = [[0, -50, 0], [0, 50, 0]]
        rings = [{ at = 0, size = [10, 10] }, { at = 0.5, size = [100, 100] }, { at = 1, size = [10, 10] }]
        \(shape)
        """.write(to: folder.appendingPathComponent("props/orb.toml"), atomically: true, encoding: .utf8)
        let url = folder.appendingPathComponent("orb.liven")
        try """
        size = [400, 300]
        fps = 2
        end = 1

        [style]
        name = "neomod"

        \(materials)

        [[shape]]
        cast-member = "orb"
        id = "o"
        at = [200, 150]
        """.write(to: url, atomically: true, encoding: .utf8)
        guard let s = try loadDrawing(scene: url) as? Scene else { throw LivenError("not a scene") }
        let n = try XCTUnwrap(s.actors.indices.first { s.actors[$0].shape is MeshShape })
        return (s, n)
    }

    private func rgb(_ s: Scene, _ n: Int) throws -> [Double] {
        guard case .color(let c)? = try XCTUnwrap(s.actors[n].shape as? MeshShape).paint.fill else { throw LivenError("no color") }
        return Ink.components(c).prefix(3).map { ($0 * 255).rounded() }
    }

    func testALitMeshTakesItsMaterialsColorAndOpacity() throws {
        let (s, n) = try load("finish = \"lit\"")
        XCTAssertEqual(try rgb(s, n), [160, 112, 64])
        XCTAssertEqual(s.actors[n].opacity, 0.5)
    }

    func testItsOwnColorAndOpacityWin() throws {
        let (s, n) = try load("finish = \"lit\"\ncolor = \"#102030\"\nopacity = 0.8")
        XCTAssertEqual(try rgb(s, n), [16, 32, 48])
        XCTAssertEqual(s.actors[n].opacity, 0.8)
    }

    func testAMeshInItsTonesTakesNeither() throws {
        let (s, n) = try load("color = \"#102030\"")
        XCTAssertEqual(try rgb(s, n), [16, 32, 48])
        XCTAssertEqual(s.actors[n].opacity, 1)
        let (bare, m) = try load("")
        XCTAssertNotEqual(try rgb(bare, m), [160, 112, 64], "a toned mesh with no color is painted as it always was")
    }

    func testAColorTheStyleCannotReadIsRefusedNamingTheMaterial() {
        XCTAssertThrowsError(try load("finish = \"lit\"", materials: "[material.oak]\ncolor = \"no-such-role\"\n")) { error in
            XCTAssertTrue("\(error)".contains("is made of `oak`, whose `color` is `no-such-role`"), "\(error)")
        }
    }

    func testAMaterialsScatterOrSheenColorTheStyleCannotReadIsRefused() {
        for key in ["scatter_color", "sheen_color"] {
            XCTAssertThrowsError(try load("finish = \"lit\"", materials: "[material.oak]\nlike = \"wood\"\n\(key) = \"no-such-role\"\n")) { error in
                XCTAssertTrue("\(error)".contains("is made of `oak`, whose `\(key)` is `no-such-role`"), "\(error)")
            }
        }
    }

    // MARK: The library's file

    /// Neomod's materials are a file of their own beside its look, the sixteen and the new families, each with its
    /// look, and its look's file writes none, only its `real` dial.
    func testNeomodsMaterialsAreAFileOfTheirOwn() throws {
        let neomod = try XCTUnwrap(StyleFolder.carried.first { $0.name == "neomod" })
        let tables = try neomod.materialTables()
        let sixteen = ["metal", "glass", "stone", "plastic", "wood", "paper", "cloth", "rubber", "flesh", "bone", "cartilage",
                       "muscle", "leaf", "clay", "jelly", "air"]
        for name in sixteen + ["liquid", "ceramic", "hide", "keratin"] {
            XCTAssertNotNil(tables[name], name)
            let m = try XCTUnwrap(Style.underlayMaterials[name], name)
            XCTAssertNotNil(m.look.highlight, "\(name) has a look")
        }
        let look = try TOML.parse(String(contentsOf: try XCTUnwrap(neomod.file(ofLook: "neomod")), encoding: .utf8))
        let written = look["material"] as? [String: Any] ?? [:]
        XCTAssertEqual(written.keys.sorted(), ["real"], "neomod's style.toml writes no material, only its `real` dial")
        XCTAssertEqual(try XCTUnwrap(Style.underlayMaterials["bone"]).weight, 1.9, "the physics came with them")
    }

    private func libraryFolder(materials: String, look: String = "") throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("material-styles-\(UUID().uuidString)")
        addTeardownBlock { try? FileManager.default.removeItem(at: dir) }
        let house = dir.appendingPathComponent("house")
        try FileManager.default.createDirectory(at: house, withIntermediateDirectories: true)
        try look.write(to: house.appendingPathComponent("style.toml"), atomically: true, encoding: .utf8)
        try materials.write(to: house.appendingPathComponent("materials.toml"), atomically: true, encoding: .utf8)
        return dir
    }

    /// A library's style folder may hold its own `materials.toml`, which its looks take, a look's own table of a
    /// name winning over the file's.
    func testALibraryStyleFoldersMaterialsAreItsLooks() throws {
        let dir = try libraryFolder(materials: "[material.oak]\nlike = \"wood\"\ncolor = \"#a07040\"\n\n[material.tin]\nlike = \"metal\"\nweight = 2\n",
                                    look: "[material.tin]\nlike = \"metal\"\nweight = 3\n")
        let s = try Style.load(name: "house", dir: dir, overrides: [:])
        XCTAssertEqual(try XCTUnwrap(s.material("oak")).look.color, "#a07040")
        XCTAssertEqual(try XCTUnwrap(s.material("oak")).look.grain, try XCTUnwrap(Style.underlayMaterials["wood"]).look.grain)
        XCTAssertEqual(try XCTUnwrap(s.material("tin")).weight, 3, "the look's own table wins")
    }

    func testAMaterialsFileHoldsMaterialsAlone() throws {
        let dir = try libraryFolder(materials: "[ground]\ncolor = \"#000000\"\n")
        XCTAssertThrowsError(try Style.load(name: "house", dir: dir, overrides: [:])) { error in
            XCTAssertTrue("\(error)".contains("holds `[material.<name>]` tables alone, not `ground`"), "\(error)")
        }
    }

    /// A library folder's material that writes a key no table takes is refused naming `materials.toml`, the file it
    /// is written in, and not the look it is merged under.
    func testALibraryMaterialsRefusalNamesItsFile() throws {
        let dir = try libraryFolder(materials: "[material.oak]\nlike = \"wood\"\nshine = 0.5\n")
        XCTAssertThrowsError(try Style.load(name: "house", dir: dir, overrides: [:])) { error in
            XCTAssertTrue("\(error)".contains("materials.toml"), "\(error)")
            XCTAssertTrue("\(error)".contains("shine"), "\(error)")
        }
    }
}
