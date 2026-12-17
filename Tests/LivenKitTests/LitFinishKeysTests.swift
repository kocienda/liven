import XCTest
import CoreGraphics
import LivenEngine
@testable import LivenKit
import simd

/// A mesh's `finish`: the lit finish read with its keys and its refusals, its highlight falling back by the material
/// it is made of, and a mesh that writes none painted in its tones as it always was.
final class LitFinishKeysTests: XCTestCase {
    let path = "props/lit.toml.shape[0]"

    /// The style a finish's material is found in: one that writes none, so every material is the one lent to all.
    let lent = try! Style.load(name: "tug", dir: nil, overrides: [:])

    /// A material lent to every style, its look as `materials.toml` writes it.
    func look(_ name: String) throws -> Material.Look { try XCTUnwrap(Style.underlayMaterials[name]).look }

    func env() throws -> Env {
        Env(width: 1080, height: 1920, fps: 30, style: try Style.load(name: "tug", dir: nil, overrides: [:]), bindings: Bindings(),
            folder: FileManager.default.temporaryDirectory, lenient: false)
    }

    func read(_ v: [String: Any]) throws -> MeshShape {
        let t = Table(v, path: path)
        let mesh = try MeshShape(t, try env())
        try Scene.checkMesh(t)
        return mesh
    }

    /// A tube lofted from rings, with `more` laid over it.
    func tube(_ more: [String: Any] = [:]) -> [String: Any] {
        var v: [String: Any] = [
            "kind": "mesh", "id": "tube", "in": "body", "color": "#cc8866", "shade": "#884433",
            "axis": [[0, 0, 0], [0, 100, 0]] as [Any],
            "rings": [["at": 0, "size": [40, 40]], ["at": 1, "size": [40, 40]]] as [Any],
        ]
        for (k, x) in more { v[k] = x }
        return v
    }

    func refusal(_ v: [String: Any]) -> String {
        do {
            _ = try read(v)
            return ""
        } catch {
            return "\(error)"
        }
    }

    let light = SceneLight(sky: "#336699", from: SceneLight.defaultFrom, amount: 0.6, shine: 0.5, isScene: true)

    // MARK: Absent, it is the stepped tones

    func testAMeshThatWritesNoFinishHasNone() throws {
        XCTAssertNil(try read(tube()).finish)
        XCTAssertNil(try read(tube(["finish": "toned", "tones": 4, "shine": 0.3])).finish)
    }

    // MARK: Read

    func testTheLitFinishReadsItsKeys() throws {
        let finish = try XCTUnwrap(try read(tube(["finish": "lit", "highlight": 0.4, "highlight_size": 0.2, "scatter": 0.3, "scatter_color": "#ff3300"])).finish)
        XCTAssertEqual(finish.strength, 0.4)
        XCTAssertEqual(finish.size, 0.2)
        XCTAssertEqual(finish.scatter, 0.3)
        XCTAssertEqual(Ink.components(try XCTUnwrap(finish.scatterColor)).prefix(3).map { ($0 * 255).rounded() }, [255, 51, 0])
    }

    func testWrittenNumbersWinOverTheMaterial() throws {
        let lit = try XCTUnwrap(try read(tube(["finish": "lit", "highlight": 0.4, "highlight_size": 0.2])).finish).lit(material: "metal", style: lent, light: light)
        XCTAssertEqual(lit.size, 0.2)
        XCTAssertEqual(lit.strength, 0.4)
    }

    func testAHighlightLeftOutIsItsMaterials() throws {
        let finish = try XCTUnwrap(try read(tube(["finish": "lit"])).finish)
        let metal = finish.lit(material: "metal", style: lent, light: light), cloth = finish.lit(material: "cloth", style: lent, light: light)
        XCTAssertEqual(metal.size, try look("metal").highlightSize)
        XCTAssertEqual(metal.strength, try look("metal").highlight)
        XCTAssertLessThan(metal.size, cloth.size, "metal's highlight is tighter than cloth's")
        XCTAssertGreaterThan(metal.strength, cloth.strength, "and brighter")
        XCTAssertEqual(finish.lit(material: nil, style: lent, light: light).size, MeshShape.Finish.plain.size)
        XCTAssertEqual(finish.lit(material: "no such", style: lent, light: light).strength, MeshShape.Finish.plain.strength)
    }

    /// Every material the fallback cast is made of has a highlight of its own, through its chain.
    func testEveryCarriedMaterialHasAHighlight() throws {
        for name in Style.underlayMaterials.keys {
            XCTAssertNotNil(try look(name).highlight, "\(name) has no highlight")
            XCTAssertNotNil(try look(name).highlightSize, "\(name) has no highlight size")
        }
    }

    /// The sixteen keep the lit look they were settled at on the lit skull and the Lit reel, now that it is data:
    /// each highlight, scatter, variation and gloss exactly as the finish once held it in code.
    func testTheSixteenKeepTheirSettledLook() throws {
        let highlights: [String: (size: Double, strength: Double)] = [
            "metal": (0.15, 0.9), "glass": (0.08, 1), "plastic": (0.3, 0.5), "jelly": (0.2, 0.7),
            "rubber": (0.5, 0.15), "flesh": (0.45, 0.25), "stone": (0.6, 0.1), "wood": (0.5, 0.15),
            "clay": (0.7, 0.05), "paper": (0.8, 0.03), "cloth": (0.8, 0.03), "leaf": (0.4, 0.2), "air": (1, 0),
            "bone": (0.55, 0.12), "cartilage": (0.3, 0.4), "muscle": (0.3, 0.35),
        ]
        let scatters: [String: (amount: Double, color: String)] = [
            "flesh": (0.3, "#b5463a"), "muscle": (0.45, "#5a0f14"), "cartilage": (0.35, "#c46a6a"), "bone": (0.15, "#c89a6a"),
        ]
        let variations: [String: (mottle: Double, mottleSize: Double?, grain: Double, grainSize: Double?)] = [
            "bone": (0.5, 6, 0, nil), "muscle": (0, nil, 0.6, 40), "flesh": (0.2, 10, 0, nil),
            "cartilage": (0.2, 8, 0, nil), "stone": (0.6, 12, 0, nil), "wood": (0, nil, 0.7, 60),
        ]
        let glosses: [String: (sheen: Double, wet: Double)] = [
            "muscle": (0, 0.5), "cartilage": (0, 0.4), "flesh": (0.15, 0), "cloth": (0.5, 0),
        ]
        for (name, h) in highlights {
            let l = try look(name)
            XCTAssertEqual(l.highlightSize, h.size, name)
            XCTAssertEqual(l.highlight, h.strength, name)
            XCTAssertEqual(l.scatter, scatters[name]?.amount, name)
            XCTAssertEqual(l.scatterColor, scatters[name]?.color, name)
            XCTAssertEqual(l.mottle ?? 0, variations[name]?.mottle ?? 0, name)
            XCTAssertEqual(l.mottleSize, variations[name]?.mottleSize, name)
            XCTAssertEqual(l.grain ?? 0, variations[name]?.grain ?? 0, name)
            XCTAssertEqual(l.grainSize, variations[name]?.grainSize, name)
            XCTAssertEqual(l.sheen ?? 0, glosses[name]?.sheen ?? 0, name)
            XCTAssertEqual(l.wet ?? 0, glosses[name]?.wet ?? 0, name)
            XCTAssertNil(l.color, "\(name) keeps the color of the thing made of it")
            XCTAssertNil(l.opacity, name)
        }
    }

    func testTheSkyIsTheLightsAndFillsLessUnderADeeperShade() throws {
        let finish = try XCTUnwrap(try read(tube(["finish": "lit"])).finish)
        let lit = finish.lit(material: nil, style: lent, light: light)
        XCTAssertEqual(Ink.components(lit.sky).prefix(3).map { ($0 * 255).rounded() }, [51, 102, 153])
        XCTAssertEqual(lit.ambient, MeshShape.Finish.skyShare * 0.4, accuracy: 1e-9)
        var deep = light
        deep.amount = 1
        XCTAssertEqual(finish.lit(material: nil, style: lent, light: deep).ambient, 0)
        XCTAssertEqual(lit.scatter, 0)
        XCTAssertNil(lit.scatterColor)
    }

    func testAShellAndASlabTakeIt() throws {
        XCTAssertNotNil(try read(["kind": "mesh", "id": "slab", "in": "body", "color": "#cc8866", "shade": "#884433", "d": "M0,0 L40,0 L40,40 Z", "thick": 4,
                                  "finish": "lit"]).finish)
        XCTAssertNotNil(try read(["kind": "mesh", "id": "cap", "in": "body", "color": "#cc8866", "shade": "#884433", "over": "tube", "address": [0.5, 0] as [Any],
                                  "d": "M-10,-10 L10,-10 L10,10 L-10,10 Z", "rise": 2, "finish": "lit"]).finish)
    }

    // MARK: Refused

    func testAFinishThatIsNeitherIsRefused() {
        XCTAssertTrue(refusal(tube(["finish": "matte"])).contains("`toned`, its stepped tones, or `lit`"))
    }

    // MARK: Set aside

    /// A member may offer both finishes by a param, so each finish sets the other's keys aside rather than refusing
    /// them: the skull's skin writes `tones = "$tones"` on every mesh and is shown lit beside toned by `finish` alone.
    func testTheLitKeysAreSetAsideInTheTones() throws {
        XCTAssertNil(try read(tube(["highlight": 0.5, "highlight_size": 0.5, "scatter": 0.5, "scatter_color": "#ff0000"])).finish)
        XCTAssertNil(try read(tube(["finish": "toned", "scatter": 0.5])).finish, "a scatter with no color is not read in the tones")
    }

    func testTheToneKeysAreSetAsideUnderTheLitFinish() throws {
        let finish = try XCTUnwrap(try read(tube(["finish": "lit", "tones": 3, "smooth": true, "shine": 0.3])).finish)
        XCTAssertNil(finish.scatter)
        XCTAssertEqual(finish.lit(material: nil, style: lent, light: light).scatter, 0)
    }

    /// The living tissues scatter by their material where the mesh writes none: `muscle` deep red, and a material
    /// light does not pass into, `metal`, nothing. A written `scatter` wins, `scatter = 0` among it, and a written
    /// `scatter_color` retints the material's amount.
    func testATissueScattersByItsMaterial() throws {
        let finish = try XCTUnwrap(try read(tube(["finish": "lit"])).finish)
        let muscle = finish.lit(material: "muscle", style: lent, light: light)
        XCTAssertEqual(muscle.scatter, try look("muscle").scatter)
        XCTAssertEqual(Ink.components(try XCTUnwrap(muscle.scatterColor)).prefix(3).map { ($0 * 255).rounded() }, [90, 15, 20])
        XCTAssertEqual(finish.lit(material: "metal", style: lent, light: light).scatter, 0)
        XCTAssertNil(finish.lit(material: "metal", style: lent, light: light).scatterColor)
        for name in ["flesh", "muscle", "cartilage", "bone"] {
            XCTAssertNotNil(try look(name).scatterColor, "\(name) scatters")
        }

        let none = try XCTUnwrap(try read(tube(["finish": "lit", "scatter": 0])).finish).lit(material: "muscle", style: lent, light: light)
        XCTAssertEqual(none.scatter, 0, "a written 0 wins")
        let tinted = try XCTUnwrap(try read(tube(["finish": "lit", "scatter_color": "#ff0000"])).finish).lit(material: "muscle", style: lent, light: light)
        XCTAssertEqual(tinted.scatter, try look("muscle").scatter)
        XCTAssertEqual(Ink.components(try XCTUnwrap(tinted.scatterColor)).prefix(3).map { ($0 * 255).rounded() }, [255, 0, 0])
    }

    func testNumbersOutsideTheirRangeAreRefused() {
        XCTAssertTrue(refusal(tube(["finish": "lit", "highlight": 1.5])).contains("from 0 to 1"))
        XCTAssertTrue(refusal(tube(["finish": "lit", "highlight_size": -0.1])).contains("from 0 to 1"))
        XCTAssertTrue(refusal(tube(["finish": "lit", "scatter": 2, "scatter_color": "#ff0000"])).contains("from 0 to 1"))
    }

    func testAScatterWithNoColorIsRefused() {
        XCTAssertTrue(refusal(tube(["finish": "lit", "scatter_color": "nowhere"])).contains("no color or gradient `nowhere`"))
    }

    /// A lit ball made of `material`, if any, writing `keys`, loaded as a movie.
    func load(material: String?, _ keys: String) throws -> Scene {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("lit-scatter-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        let member = """
        \(material.map { "material = \"\($0)\"" } ?? "")

        [group.body]
        joint = [0, 0, 0]

        [[shape]]
        in = "body"
        id = "ball"
        kind = "mesh"
        axis = [[0, -50, 0], [0, 50, 0]]
        rings = [{ at = 0, size = [10, 10] }, { at = 0.5, size = [100, 100] }, { at = 1, size = [10, 10] }]
        color = "#c06040"
        finish = "lit"
        \(keys)
        """
        try member.write(to: folder.appendingPathComponent("props/orb.toml"), atomically: true, encoding: .utf8)
        let url = folder.appendingPathComponent("orb.liven")
        try """
        size = [400, 300]
        fps = 2
        end = 1

        [style]
        name = "neomod"

        [[shape]]
        cast-member = "orb"
        id = "o"
        at = [200, 150]
        """.write(to: url, atomically: true, encoding: .utf8)
        guard let s = try loadDrawing(scene: url) as? Scene else { throw LivenError("not a scene") }
        return s
    }

    func loadRefusal(material: String?, _ keys: String) -> String {
        do {
            _ = try load(material: material, keys)
            return ""
        } catch {
            return "\(error)"
        }
    }

    /// `scatter` alone takes the color its material scatters toward: a `flesh` ball writing only `scatter` loads
    /// and is tinted toward flesh's color by the amount it writes.
    func testAScatterAloneTakesItsMaterialsColor() throws {
        let s = try load(material: "flesh", "scatter = 0.6")
        let n = try XCTUnwrap(s.actors.indices.first { s.actors[$0].shape is MeshShape })
        let lit = try XCTUnwrap(s.litFinish(n, try XCTUnwrap(s.actors[n].shape as? MeshShape)))
        XCTAssertEqual(lit.scatter, 0.6, "the amount written wins")
        let flesh = try XCTUnwrap(MeshShape.Finish.color(try look("flesh").scatterColor, in: lent))
        XCTAssertEqual(Ink.components(try XCTUnwrap(lit.scatterColor)).prefix(3).map { ($0 * 255).rounded() },
                       Ink.components(flesh).prefix(3).map { ($0 * 255).rounded() })
    }

    /// Where neither the mesh nor its material gives a color, `scatter` alone is refused when the movie is read, by
    /// its key and with the way out.
    func testAScatterWithNoColorAnywhereIsRefusedOnLoad() {
        for material in [nil, "metal"] as [String?] {
            let why = loadRefusal(material: material, "scatter = 0.3")
            XCTAssertTrue(why.contains("scatter"), why)
            XCTAssertTrue(why.contains("give the mesh one"), why)
        }
        XCTAssertEqual(loadRefusal(material: "metal", "scatter = 0"), "", "a scatter of 0 asks for no color")
        XCTAssertEqual(loadRefusal(material: "metal", "scatter = 0.3\nscatter_color = \"#ff0000\""), "")
    }

    // MARK: Bands

    /// The lo-fi dial: `bands` steps the light, 0 or none paints it smooth, and `band_soft` softens each step,
    /// both carried to the painter as written.
    func testBandsAreReadAndCarriedToThePainter() throws {
        let finish = try XCTUnwrap(try read(tube(["finish": "lit", "bands": 4, "band_soft": 0.3])).finish)
        XCTAssertEqual(finish.bands, 4)
        XCTAssertEqual(finish.bandSoft, 0.3)
        let lit = finish.lit(material: nil, style: lent, light: SceneLight.panel(style: try env().style))
        XCTAssertEqual(lit.bands, 4)
        XCTAssertEqual(lit.bandSoft, 0.3)
        let smooth = try XCTUnwrap(try read(tube(["finish": "lit"])).finish)
        XCTAssertEqual(smooth.bands, 0)
        XCTAssertEqual(smooth.bandSoft, 0)
        XCTAssertEqual(try XCTUnwrap(try read(tube(["finish": "lit", "bands": 0])).finish).bands, 0)
    }

    func testBandsOutsideTheirRangeAreRefused() {
        for bands in [1, 65, 2.5, -3] as [Double] {
            XCTAssertTrue(refusal(tube(["finish": "lit", "bands": bands])).contains("a whole number from 2 to 64, or 0"), "\(bands)")
        }
        XCTAssertTrue(refusal(tube(["finish": "lit", "bands": 3, "band_soft": 1.5])).contains("from 0 to 1"))
    }

    func testBandsAreSetAsideInTheTones() throws {
        XCTAssertNil(try read(tube(["finish": "toned", "bands": 1])).finish)
    }

    // MARK: Fill lights

    func light(_ fills: [[String: Any]]) throws -> SceneLight {
        try SceneLight.read(Table(["sky": "#d9cdb4", "from": [-0.3, 0.85, 0.55] as [Any], "fill": fills], path: "light"), style: try env().style)
    }

    func lightRefusal(_ fills: Any) -> String {
        do {
            _ = try SceneLight.read(Table(["sky": "#d9cdb4", "fill": fills], path: "light"), style: try env().style)
            return ""
        } catch {
            return "\(error)"
        }
    }

    /// A light takes as many fill lights as it states, each a way, a color and an amount, carried to the painter in
    /// order with its way made of length 1.
    func testFillLightsAreReadAndCarriedToThePainter() throws {
        let fills: [[String: Any]] = (0..<200).map { k in ["from": [Double(k % 7) - 3, 1, 2] as [Any], "amount": 0.25, "color": "#ff8000"] }
        let scene = try light(fills + [["from": [0, 0, 3] as [Any]]])
        XCTAssertEqual(scene.fills.count, 201)
        XCTAssertEqual(scene.fills[200].from, SIMD3(0, 0, 1))
        XCTAssertEqual(scene.fills[200].amount, SceneLight.Fill.defaultAmount)
        XCTAssertEqual(scene.fills[200].color, SceneLight.Fill.defaultColor)
        XCTAssertEqual(scene.fills[0].color, "#ff8000")
        XCTAssertNotEqual(scene.key, try light([]).key)
        let lit = try XCTUnwrap(try read(tube(["finish": "lit"])).finish).lit(material: nil, style: lent, light: scene)
        XCTAssertEqual(lit.fills.count, 201)
        XCTAssertEqual(lit.fills[0].amount, 0.25)
        XCTAssertEqual(lit.fills[200].toward.vector.z, 1, accuracy: 1e-12)
        XCTAssertTrue(try XCTUnwrap(try read(tube(["finish": "lit"])).finish).lit(material: nil, style: lent, light: try light([])).fills.isEmpty)
    }

    func testFillLightsOutsideTheirRulesAreRefused() {
        XCTAssertTrue(lightRefusal(["from": [0, 0, 1] as [Any]]).contains("a list of fill lights"))
        XCTAssertTrue(lightRefusal([[:] as [String: Any]]).contains("from"))
        XCTAssertTrue(lightRefusal([["from": [0, 0, 0] as [Any]]]).contains("not all 0"))
        XCTAssertTrue(lightRefusal([["from": [0, 0, 1] as [Any], "amount": -1]]).contains("0 or more"))
        XCTAssertTrue(lightRefusal([["from": [0, 0, 1] as [Any], "reach": 3]]).contains("reach"))
        XCTAssertTrue(lightRefusal([["from": [0, 0, 1] as [Any], "amount": "= t"]]).contains("fixed for the movie"))
    }

    // MARK: A light's size

    func sizedLight(_ more: [String: Any]) throws -> SceneLight {
        var v: [String: Any] = ["sky": "#d9cdb4"]
        for (k, x) in more { v[k] = x }
        return try SceneLight.read(Table(v, path: "light"), style: try env().style)
    }

    /// A light and each fill take a `size`, degrees, 0 when left out, carried to the painter as written; where `soft`
    /// is not written the shade's edge follows the size, and size 0 leaves it at the default.
    func testALightsSizeIsReadAndCarriedAndItsShadeFollowsIt() throws {
        let point = try sizedLight([:])
        XCTAssertEqual(point.size, 0)
        XCTAssertEqual(point.soft, SceneLight.defaultSoft)
        XCTAssertEqual(try sizedLight(["size": 0]).soft, SceneLight.defaultSoft)
        let wide = try sizedLight(["size": 20, "fill": [["from": [0, 0, 1] as [Any], "size": 40]] as [Any]])
        XCTAssertEqual(wide.size, 20)
        XCTAssertEqual(wide.fills[0].size, 40)
        // A caster 60 px over its receiver under a source 20° across throws a penumbra 2 · 60 · tan 10° wide.
        XCTAssertEqual(wide.soft, SceneLight.defaultSoft + 120 * tan(10 * Double.pi / 180), accuracy: 1e-9)
        XCTAssertGreaterThan(try sizedLight(["size": 40]).soft, wide.soft)
        // A written `soft` wins over the size.
        XCTAssertEqual(try sizedLight(["size": 20, "soft": 2]).soft, 2)
        XCTAssertNotEqual(wide.key, try sizedLight(["size": 21, "fill": [["from": [0, 0, 1] as [Any], "size": 40]] as [Any]]).key)
        XCTAssertNotEqual(wide.key, try sizedLight(["size": 20, "fill": [["from": [0, 0, 1] as [Any], "size": 41]] as [Any]]).key)
        let lit = try XCTUnwrap(try read(tube(["finish": "lit"])).finish).lit(material: nil, style: lent, light: wide)
        XCTAssertEqual(lit.lightSize, 20)
        XCTAssertEqual(lit.fills[0].size, 40)
        XCTAssertEqual(try XCTUnwrap(try read(tube(["finish": "lit"])).finish).lit(material: nil, style: lent, light: point).lightSize, 0)
    }

    func testALightsSizeOutsideItsRangeIsRefused() {
        func refusal(_ v: [String: Any]) -> String {
            do { _ = try sizedLight(v); return "" } catch { return "\(error)" }
        }
        XCTAssertTrue(refusal(["size": -1]).contains("angle the light's source subtends"))
        XCTAssertTrue(refusal(["size": 180]).contains("below 180"))
        XCTAssertTrue(refusal(["size": "= t"]).contains("fixed for the movie"))
        XCTAssertTrue(refusal(["fill": [["from": [0, 0, 1] as [Any], "size": -2]] as [Any]]).contains("light.fill[0].size"))
    }

    /// A light's `bounce` and `ground` are read as written, none when left out, and the bounce is a fill from straight
    /// below at the light's amount times its share, in the floor's color, else the ground's, else the sky's at its share.
    func testALightsBounceIsReadAndMadeAFillFromBelow() throws {
        let plain = try sizedLight([:])
        XCTAssertEqual(plain.bounce, 0)
        XCTAssertNil(plain.ground)
        XCTAssertNil(Scene.bounceFill(plain, floor: rgb("#ff0000")))
        let half = try sizedLight(["bounce": 0.5, "amount": 0.8, "ground": "#20e020"])
        XCTAssertEqual(half.bounce, 0.5)
        XCTAssertEqual(half.ground, "#20e020")
        XCTAssertNotEqual(half.key, try sizedLight(["bounce": 0.6, "amount": 0.8, "ground": "#20e020"]).key)
        XCTAssertNotEqual(half.key, try sizedLight(["bounce": 0.5, "amount": 0.8, "ground": "#20e021"]).key)
        let ground = try XCTUnwrap(Scene.bounceFill(half, floor: nil))
        XCTAssertEqual(ground.toward.y, -1, accuracy: 1e-12)
        XCTAssertEqual(ground.amount, 0.4, accuracy: 1e-12)
        XCTAssertEqual(ground.color, rgb("#20e020"))
        let floor = try XCTUnwrap(Scene.bounceFill(half, floor: rgb("#3050ff")))
        XCTAssertEqual(floor.color, rgb("#3050ff"))
        XCTAssertEqual(floor.amount, 0.4, accuracy: 1e-12)
        let sky = try XCTUnwrap(Scene.bounceFill(try sizedLight(["bounce": 1]), floor: nil))
        XCTAssertEqual(sky.color, rgb("#d9cdb4"))
        XCTAssertEqual(sky.amount, Scene.groundShare, accuracy: 1e-12)
    }

    func testALightsBounceOutsideItsRangeIsRefused() {
        func refusal(_ v: [String: Any]) -> String {
            do { _ = try sizedLight(v); return "" } catch { return "\(error)" }
        }
        XCTAssertTrue(refusal(["bounce": 1.5]).contains("light.bounce"))
        XCTAssertTrue(refusal(["bounce": -0.1]).contains("returns to a lit surface's shade side"))
        XCTAssertFalse(refusal(["ground": "not-a-color"]).isEmpty)
    }

    /// A light's `[[light.panel]]` entries are read as written, with one size for a square or two for across and up,
    /// a brightness of 1 and white when left out, move the light's key, and reach the lit finish as written.
    func testALightsPanelsAreReadAndCarried() throws {
        XCTAssertTrue(try sizedLight([:]).panels.isEmpty)
        let light = try sizedLight(["panel": [["from": [0, 0, 2] as [Any], "size": 30],
                                              ["from": [1, 1, 0] as [Any], "size": [40, 10] as [Any], "brightness": 3, "color": "#ff8000"]] as [Any]])
        XCTAssertEqual(light.panels.count, 2)
        XCTAssertEqual(light.panels[0].from, SIMD3(0, 0, 1))
        XCTAssertEqual([light.panels[0].width, light.panels[0].height, light.panels[0].brightness], [30, 30, 1])
        XCTAssertEqual(light.panels[0].color, "#ffffff")
        XCTAssertEqual(light.panels[1].from.x, 0.5.squareRoot(), accuracy: 1e-12)
        XCTAssertEqual([light.panels[1].width, light.panels[1].height, light.panels[1].brightness], [40, 10, 3])
        XCTAssertEqual(light.panels[1].color, "#ff8000")
        XCTAssertNotEqual(light.key, try sizedLight([:]).key)
        let lit = try XCTUnwrap(try read(tube(["finish": "lit", "reflection": 1])).finish).lit(material: nil, real: 1, style: try env().style, light: light)
        XCTAssertEqual(lit.panels.count, 2)
        XCTAssertEqual(lit.panels[1].width, 40)
        XCTAssertEqual(lit.panels[1].height, 10)
        XCTAssertEqual(lit.panels[1].brightness, 3)
        XCTAssertEqual(lit.panels[1].toward.vector.y, 0.5.squareRoot(), accuracy: 1e-12)
        XCTAssertEqual(lit.panels[1].color, rgb("#ff8000"))
    }

    func testALightsPanelsAreRefusedWhereTheyCannotBeRead() {
        func refusal(_ panel: [String: Any]) -> String {
            do { _ = try sizedLight(["panel": [panel] as [Any]]); return "" } catch { return "\(error)" }
        }
        XCTAssertTrue(refusal(["size": 30]).contains("light.panel[0].from"))
        XCTAssertTrue(refusal(["from": [0, 0, 0] as [Any], "size": 30]).contains("so not all 0"))
        XCTAssertTrue(refusal(["from": [0, 0, 1] as [Any]]).contains("light.panel[0].size"))
        XCTAssertTrue(refusal(["from": [0, 0, 1] as [Any], "size": 0]).contains("each more than 0"))
        XCTAssertTrue(refusal(["from": [0, 0, 1] as [Any], "size": [30, 170] as [Any]]).contains("below 170"))
        XCTAssertTrue(refusal(["from": [0, 0, 1] as [Any], "size": 30, "brightness": -1]).contains("how bright the panel is"))
        XCTAssertTrue(refusal(["from": [0, 0, 1] as [Any], "size": 30, "way": 1]).contains("way"))
        XCTAssertTrue(refusal(["from": [0, 0, 1] as [Any], "size": "= t"]).contains("fixed for the movie"))
        do { _ = try sizedLight(["panel": 3]); XCTFail("a panel that is no table") } catch {
            XCTAssertTrue("\(error)".contains("`[[light.panel]]` tables"))
        }
    }

    // MARK: The tone curve

    /// A light's `tone` is read and carried to the painter, 0 when left out; where the light writes none it takes its
    /// style's `[material] tone`, and its own wins over the style's.
    func testALightsToneIsReadCarriedAndDefaultsToItsStyles() throws {
        XCTAssertEqual(try sizedLight([:]).tone, 0)
        let light = try sizedLight(["tone": 0.6])
        XCTAssertEqual(light.tone, 0.6)
        XCTAssertNotEqual(light.key, try sizedLight([:]).key)
        let lit = try XCTUnwrap(try read(tube(["finish": "lit"])).finish).lit(material: nil, style: try env().style, light: light)
        XCTAssertEqual(lit.tone, 0.6)
        var style = try env().style
        style.tone = 0.8
        let styled = try SceneLight.read(Table(["sky": "#d9cdb4"], path: "light"), style: style)
        XCTAssertEqual(styled.tone, 0.8)
        XCTAssertEqual(SceneLight.panel(style: style).tone, 0.8)
        XCTAssertEqual(try SceneLight.read(Table(["sky": "#d9cdb4", "tone": 0], path: "light"), style: style).tone, 0)
    }

    func testAToneOutsideItsRangeIsRefused() {
        func refusal(_ tone: Any) -> String {
            do { _ = try sizedLight(["tone": tone]); return "" } catch { return "\(error)" }
        }
        XCTAssertTrue(refusal(1.5).contains("tone curve's shoulder"))
        XCTAssertTrue(refusal(-0.1).contains("tone curve's shoulder"))
        XCTAssertTrue(refusal("filmic").contains("tone curve's shoulder"))
    }

    /// A movie's tone curve moves its lit ball's pixels and leaves its flat art's exactly as they were, the style's
    /// `[material] tone` the same as the light's own.
    func testTheToneCurveLeavesFlatArtUntouched() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("tone-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        try """
        [group.body]
        joint = [0, 0, 0]

        [[shape]]
        in = "body"
        id = "ball"
        kind = "mesh"
        axis = [[0, -60, 0], [0, 60, 0]]
        rings = [{ at = 0, size = [0, 0] }, { at = 0.5, size = [120, 120] }, { at = 1, size = [0, 0] }]
        color = "#f2eee6"
        finish = "lit"
        highlight = 1
        highlight_size = 0.15
        """.write(to: folder.appendingPathComponent("props/orb.toml"), atomically: true, encoding: .utf8)
        func image(_ light: String, _ material: String = "") throws -> CGImage {
            let url = folder.appendingPathComponent("tone-\(UUID().uuidString).liven")
            try """
            size = [400, 200]
            fps = 2
            end = 1
            \(material)

            [style]
            name = "neomod"

            [light]
            sky = "#9fb4c8"
            from = [-0.3, 0.4, 0.85]
            amount = 1
            \(light)

            [[light.fill]]
            from = [0.6, 0.2, 0.7]
            amount = 0.6

            [[shape]]
            kind = "rect"
            at = [300, 100]
            size = [120, 120]
            color = "#ffffff"

            [[shape]]
            kind = "rect"
            at = [300, 100]
            size = [60, 60]
            color = "#e8d8b0"

            [[shape]]
            cast-member = "orb"
            id = "o"
            at = [100, 100]
            """.write(to: url, atomically: true, encoding: .utf8)
            return try loadDrawing(scene: url).image(at: 0, panels: [])
        }
        func region(_ image: CGImage, _ xs: Range<Int>) throws -> [UInt8] {
            let data = try XCTUnwrap(image.dataProvider?.data as Data?)
            let row = image.bytesPerRow, px = image.bitsPerPixel / 8
            return (0 ..< image.height).flatMap { y in xs.flatMap { x in (0 ..< px).map { data[y * row + x * px + $0] } } }
        }
        let plain = try image("")
        let toned = try image("tone = 1")
        let styled = try image("", "[material]\ntone = 1")
        let flat = 230 ..< 370, lit = 30 ..< 170
        XCTAssertEqual(try region(toned, flat), try region(plain, flat), "the flat art keeps its exact colors")
        XCTAssertNotEqual(try region(toned, lit), try region(plain, lit), "the lit ball is toned")
        XCTAssertEqual(try region(styled, 0 ..< 400), try region(toned, 0 ..< 400), "the style's tone is the light's")
    }

    // MARK: Variation

    func slab(_ more: [String: Any] = [:]) -> [String: Any] {
        var v: [String: Any] = ["kind": "mesh", "id": "slab", "in": "body", "color": "#cc8866", "shade": "#884433",
                                "d": "M0,0 L40,0 L40,40 Z", "thick": 4, "finish": "lit"]
        for (k, x) in more { v[k] = x }
        return v
    }

    /// `mottle` and `grain` with their sizes and `grain_way` are read as written and carried to the painter.
    func testMottleAndGrainAreReadAndCarriedToThePainter() throws {
        let finish = try XCTUnwrap(try read(tube(["finish": "lit", "mottle": 0.4, "mottle_size": 5, "grain": 0.7, "grain_size": 30,
                                                  "grain_way": [0, 2, 0] as [Any]])).finish)
        XCTAssertEqual(finish.mottle, 0.4)
        XCTAssertEqual(finish.mottleSize, 5)
        XCTAssertEqual(finish.grain, 0.7)
        XCTAssertEqual(finish.grainSize, 30)
        let lit = finish.lit(material: nil, style: lent, light: light, seed: 99)
        XCTAssertEqual(lit.mottle, 0.4)
        XCTAssertEqual(lit.mottleSize, 5)
        XCTAssertEqual(lit.grain, 0.7)
        XCTAssertEqual(lit.grainSize, 30)
        XCTAssertEqual(try XCTUnwrap(lit.grainWay).vector.y, 2)
        XCTAssertEqual(lit.seed, 99)
        // A loft with no written way runs its grain along its axis, one way from its first point to its last, and a
        // written way wins over it.
        let unwritten = try XCTUnwrap(try read(tube(["finish": "lit", "grain": 0.5])).finish)
        XCTAssertNil(unwritten.lit(material: nil, style: lent, light: light).grainWay, "with no axis it has no way")
        let axis = try XCTUnwrap(Scene.grainAxis([Point3(0, -200, 0), Point3(30, 0, 0), Point3(0, 200, 0)]))
        XCTAssertEqual(axis.vector, SIMD3(0, 400, 0), "from end to end, whatever the axis does between")
        XCTAssertEqual(try XCTUnwrap(unwritten.lit(material: nil, style: lent, light: light, axis: axis).grainWay).vector, SIMD3(0, 400, 0))
        XCTAssertEqual(try XCTUnwrap(finish.lit(material: nil, style: lent, light: light, axis: axis).grainWay).vector.x, 0)
        XCTAssertEqual(try XCTUnwrap(finish.lit(material: nil, style: lent, light: light, axis: axis).grainWay).vector.y, 2, "the written way wins")
        XCTAssertNil(Scene.grainAxis([Point3(5, 5, 5), Point3(0, 9, 0), Point3(5, 5, 5)]), "an axis whose ends meet gives none")
    }

    /// A mesh that writes neither is varied by its material, and most materials and a mesh of none vary nothing.
    func testVariationLeftOutIsItsMaterials() throws {
        let finish = try XCTUnwrap(try read(tube(["finish": "lit"])).finish)
        let bone = finish.lit(material: "bone", style: lent, light: light), muscle = finish.lit(material: "muscle", style: lent, light: light)
        XCTAssertEqual(bone.mottle, try look("bone").mottle)
        XCTAssertEqual(bone.mottleSize, try look("bone").mottleSize)
        XCTAssertGreaterThan(bone.mottle, 0)
        XCTAssertEqual(bone.grain, 0)
        XCTAssertGreaterThan(muscle.grain, 0)
        XCTAssertEqual(muscle.grainSize, try look("muscle").grainSize)
        for material in [nil, "metal", "rubber", "glass", "no such"] as [String?] {
            let plain = finish.lit(material: material, style: lent, light: light)
            XCTAssertEqual(plain.mottle, 0, "\(material ?? "none") varies nothing")
            XCTAssertEqual(plain.grain, 0, "\(material ?? "none") varies nothing")
        }
    }

    /// A written key wins over the material's, 0 among it.
    func testWrittenVariationWinsOverTheMaterial() throws {
        let none = try XCTUnwrap(try read(tube(["finish": "lit", "mottle": 0, "grain": 0])).finish)
        XCTAssertEqual(none.lit(material: "bone", style: lent, light: light).mottle, 0)
        XCTAssertEqual(none.lit(material: "muscle", style: lent, light: light).grain, 0)
        let sized = try XCTUnwrap(try read(tube(["finish": "lit", "mottle_size": 3])).finish).lit(material: "bone", style: lent, light: light)
        XCTAssertEqual(sized.mottleSize, 3)
        XCTAssertEqual(sized.mottle, try look("bone").mottle)
    }

    /// A grain runs along a loft's axis: a mesh with none refuses a written `grain` unless it writes `grain_way`,
    /// and its material's grain is dropped rather than drawn with no meaning.
    func testAGrainWithNoWayIsRefusedWhereThereIsNoAxis() throws {
        XCTAssertTrue(refusal(slab(["grain": 0.5])).contains("give it `grain_way"))
        XCTAssertTrue(refusal(slab(["grain": 0.5])).contains("a slab"))
        let wayed = try XCTUnwrap(try read(slab(["grain": 0.5, "grain_way": [1, 0, 0] as [Any]])).finish).lit(material: nil, style: lent, light: light)
        XCTAssertEqual(wayed.grain, 0.5)
        XCTAssertNotNil(wayed.grainWay)
        let bare = try XCTUnwrap(try read(slab()).finish)
        XCTAssertTrue(bare.axisless)
        XCTAssertEqual(bare.lit(material: "muscle", style: lent, light: light).grain, 0, "a slab of muscle wears no grain it could not run")
        XCTAssertEqual(bare.lit(material: "bone", style: lent, light: light).mottle, try look("bone").mottle, "but its mottle")
        XCTAssertFalse(try XCTUnwrap(try read(tube(["finish": "lit"])).finish).axisless)
    }

    func testVariationOutsideItsRangeIsRefused() {
        XCTAssertTrue(refusal(tube(["finish": "lit", "mottle": 1.5])).contains("from 0 to 1"))
        XCTAssertTrue(refusal(tube(["finish": "lit", "grain": -0.1])).contains("from 0 to 1"))
        XCTAssertTrue(refusal(tube(["finish": "lit", "mottle_size": 0])).contains("more than 0"))
        XCTAssertTrue(refusal(tube(["finish": "lit", "grain_size": -3])).contains("more than 0"))
        XCTAssertTrue(refusal(tube(["finish": "lit", "grain_way": [0, 0, 0] as [Any]])).contains("not all 0"))
        XCTAssertTrue(refusal(tube(["finish": "lit", "grain_way": [1, 0] as [Any]])).contains("`[x, y, z]`"))
    }

    /// The variation's keys are the lit finish's, set aside in the tones.
    func testVariationIsSetAsideInTheTones() throws {
        XCTAssertNil(try read(tube(["finish": "toned", "mottle": 0.5, "grain": 0.5, "grain_way": [0, 1, 0] as [Any]])).finish)
        for key in ["mottle", "mottle_size", "grain", "grain_size", "grain_way"] {
            XCTAssertTrue(MeshShape.Finish.keys.contains(key), key)
        }
    }

    // MARK: Wear

    /// A mesh's `wear` and `wear_color` are read and carried to the painter; one of no material that writes none
    /// wears none; a wear past 1 and a color the style cannot read are refused; the stepped tones set wear aside.
    func testWearIsReadAndCarriedToThePainter() throws {
        let finish = try XCTUnwrap(try read(tube(["finish": "lit", "wear": 0.7, "wear_color": "#ffeedd"])).finish)
        let lit = finish.lit(material: nil, style: lent, light: light)
        XCTAssertEqual(lit.wear, 0.7)
        let tone = try XCTUnwrap(lit.wearColor?.components)
        XCTAssertEqual(Double(tone[2]), Double(0xdd) / 255, accuracy: 0.002)
        let bare = try XCTUnwrap(try read(tube(["finish": "lit"])).finish).lit(material: nil, style: lent, light: light)
        XCTAssertEqual(bare.wear, 0, "a mesh of no material wears none")
        XCTAssertNil(bare.wearColor)
        XCTAssertTrue(refusal(tube(["finish": "lit", "wear": 1.5])).contains("from 0 to 1"))
        XCTAssertTrue(refusal(tube(["finish": "lit", "wear_color": "no-such-role"])) != "")
        XCTAssertNil(try read(tube(["finish": "toned", "wear": 0.5])).finish, "the stepped tones set wear aside")
    }

    // MARK: Sheen and wet

    func testSheenAndWetAreReadAndCarriedToThePainter() throws {
        let finish = try XCTUnwrap(try read(tube(["finish": "lit", "sheen": 0.6, "sheen_color": "#ffeedd", "wet": 0.8])).finish)
        XCTAssertEqual(finish.sheen, 0.6)
        XCTAssertEqual(finish.wet, 0.8)
        let lit = finish.lit(material: nil, style: lent, light: light)
        XCTAssertEqual(lit.sheen, 0.6)
        XCTAssertEqual(lit.wet, 0.8)
        let tint = try XCTUnwrap(lit.sheenColor?.components)
        XCTAssertEqual(Double(tint[0]), 1, accuracy: 0.002)
        XCTAssertEqual(Double(tint[2]), Double(0xdd) / 255, accuracy: 0.002)
        // A sheen with no color is white, which the painter supplies.
        XCTAssertNil(try XCTUnwrap(try read(tube(["finish": "lit", "sheen": 0.3])).finish).lit(material: nil, style: lent, light: light).sheenColor)
    }

    /// A mesh that writes neither takes its material's: muscle and cartilage wet, flesh and cloth with a sheen, and
    /// every other material and a mesh of none with neither, so it draws as it did.
    func testSheenAndWetLeftOutAreTheMaterials() throws {
        let finish = try XCTUnwrap(try read(tube(["finish": "lit"])).finish)
        for material in ["muscle", "cartilage"] {
            let lit = finish.lit(material: material, style: lent, light: light)
            XCTAssertEqual(lit.wet, try look(material).wet, material)
            XCTAssertGreaterThan(lit.wet, 0, material)
            XCTAssertEqual(lit.sheen, 0, material)
        }
        for material in ["flesh", "cloth"] {
            let lit = finish.lit(material: material, style: lent, light: light)
            XCTAssertGreaterThan(lit.sheen, 0, material)
            XCTAssertEqual(lit.wet, 0, material)
        }
        XCTAssertLessThan(finish.lit(material: "flesh", style: lent, light: light).sheen, finish.lit(material: "cloth", style: lent, light: light).sheen)
        for material in [nil, "bone", "metal", "rubber", "stone", "wood", "no such"] as [String?] {
            let plain = finish.lit(material: material, style: lent, light: light)
            XCTAssertEqual(plain.sheen, 0, "\(material ?? "none") has no sheen")
            XCTAssertEqual(plain.wet, 0, "\(material ?? "none") is not wet")
        }
    }

    /// A written key wins over the material's, 0 among it.
    func testWrittenSheenAndWetWinOverTheMaterial() throws {
        let dry = try XCTUnwrap(try read(tube(["finish": "lit", "wet": 0, "sheen": 0])).finish)
        XCTAssertEqual(dry.lit(material: "muscle", style: lent, light: light).wet, 0)
        XCTAssertEqual(dry.lit(material: "cloth", style: lent, light: light).sheen, 0)
        let wet = try XCTUnwrap(try read(tube(["finish": "lit", "wet": 0.9])).finish)
        XCTAssertEqual(wet.lit(material: "metal", style: lent, light: light).wet, 0.9)
    }

    func testSheenAndWetOutsideTheirRangeAreRefused() {
        XCTAssertTrue(refusal(tube(["finish": "lit", "sheen": 1.2])).contains("from 0 to 1"))
        XCTAssertTrue(refusal(tube(["finish": "lit", "wet": -0.5])).contains("from 0 to 1"))
        XCTAssertTrue(refusal(tube(["finish": "lit", "sheen_color": "no-such-role"])) != "")
    }

    // MARK: The real end's terms

    /// Anisotropy, a clear coat and Fresnel are read and carried to the painter; none of them where none is written,
    /// so every look draws as it did.
    func testTheRealEndsTermsAreReadAndCarriedToThePainter() throws {
        let finish = try XCTUnwrap(try read(tube(["finish": "lit", "anisotropy": 0.7, "coat": 0.5, "coat_size": 0.2, "fresnel": 0.9])).finish)
        let lit = finish.lit(material: nil, style: lent, light: light)
        XCTAssertEqual(lit.anisotropy, 0.7)
        XCTAssertEqual(lit.coat, 0.5)
        XCTAssertEqual(lit.coatSize, 0.2)
        XCTAssertEqual(lit.fresnel, 0.9)
        let bare = try XCTUnwrap(try read(tube(["finish": "lit"])).finish)
        for material in [nil, "bone", "metal", "wood", "cloth", "muscle"] as [String?] {
            let plain = bare.lit(material: material, real: 1, style: lent, light: light)
            XCTAssertEqual([plain.anisotropy, plain.coat, plain.fresnel, plain.reflection], [0, 0, 0, 0], material ?? "none")
        }
        for key in ["anisotropy", "coat", "coat_size", "fresnel", "reflection"] {
            XCTAssertTrue(refusal(tube(["finish": "lit", key: 1.5])).contains("from 0 to 1"), key)
            XCTAssertTrue(MeshShape.Finish.keys.contains(key), key)
            XCTAssertTrue(Material.Look.keys.contains(key), key)
        }
    }

    /// A reflection a mesh writes is painted at its `real` times what it writes: none at the caricature, all of it
    /// at the real end.
    func testAMeshsReflectionIsDialedByItsReal() throws {
        let finish = try XCTUnwrap(try read(tube(["finish": "lit", "reflection": 0.8])).finish)
        XCTAssertEqual(finish.lit(material: nil, real: 0, style: lent, light: light).reflection, 0)
        XCTAssertEqual(finish.lit(material: nil, real: 0.5, style: lent, light: light).reflection, 0.4, accuracy: 1e-12)
        XCTAssertEqual(finish.lit(material: nil, real: 1, style: lent, light: light).reflection, 0.8, accuracy: 1e-12)
    }

    /// A material's reflection is its real end's alone, moved from none by the dial; written in its own table, where
    /// the caricature would reflect, it is refused. Its coat and the rest are read at both ends.
    func testAMaterialsReflectionIsItsRealEndsAlone() throws {
        func style(_ text: String) throws -> Style { try Style(Table(try TOML.parse(text), path: "style"), source: "look.toml") }
        let s = try style("[material.marble]\ncolor = \"#eeeeee\"\ncoat = 0.2\n[material.marble.real]\nreflection = 0.6\ncoat = 0.8\nanisotropy = 0.4\n")
        let finish = try XCTUnwrap(try read(tube(["finish": "lit"])).finish)
        let caricature = finish.lit(material: "marble", real: 0, style: s, light: light)
        XCTAssertEqual(caricature.reflection, 0)
        XCTAssertEqual(caricature.coat, 0.2)
        let half = finish.lit(material: "marble", real: 0.5, style: s, light: light)
        XCTAssertEqual(half.reflection, 0.3, accuracy: 1e-12)
        XCTAssertEqual(half.coat, 0.5, accuracy: 1e-12)
        XCTAssertEqual(half.anisotropy, 0.2, accuracy: 1e-12)
        XCTAssertEqual(finish.lit(material: "marble", real: 1, style: s, light: light).reflection, 0.6, accuracy: 1e-12)
        do {
            _ = try style("[material.marble]\nreflection = 0.6\n")
            XCTFail("a reflection in the caricature's table is refused")
        } catch {
            XCTAssertTrue("\(error)".contains("write it under its `real` table"), "\(error)")
        }
    }

    /// The new keys are the lit finish's, set aside in the tones.
    func testSheenAndWetAreSetAsideInTheTones() throws {
        XCTAssertNil(try read(tube(["finish": "toned", "sheen": 0.5, "sheen_color": "#ffffff", "wet": 0.5])).finish)
        for key in ["sheen", "sheen_color", "wet"] {
            XCTAssertTrue(MeshShape.Finish.keys.contains(key), key)
        }
    }

    // MARK: The surface's space at rest, in its member's

    /// A slab stood in a part away from the member's origin, and turned there by its `side`, reads its painted
    /// space into the member's by its part's rest place and its own place in the part, and its written
    /// `grain_way`, a way in the member's space, through that move.
    func testASlabInAMovedPartIsReadInItsMembersSpace() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("lit-rest-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        try """
        [group.body]
        joint = [0, 0, 0]

        [group.arm]
        in = "body"
        joint = [100, 20, 0]

        [[shape]]
        in = "arm"
        id = "plate"
        kind = "mesh"
        d = "M0 0 L50 0 L50 20 L0 20 Z"
        thick = 4
        at = [10, 0, 0]
        side = "right"
        color = "#c06040"
        finish = "lit"
        grain = 0.5
        grain_way = [1, 0, 0]
        """.write(to: folder.appendingPathComponent("props/board.toml"), atomically: true, encoding: .utf8)
        let url = folder.appendingPathComponent("board.liven")
        try """
        size = [400, 300]
        fps = 2
        end = 1

        [style]
        name = "neomod"

        [[shape]]
        cast-member = "board"
        id = "b"
        at = [200, 150]
        """.write(to: url, atomically: true, encoding: .utf8)
        let scene = try XCTUnwrap(try loadDrawing(scene: url) as? Scene)
        let n = try XCTUnwrap(scene.actors.firstIndex { $0.shape is MeshShape })
        let mesh = try XCTUnwrap(scene.actors[n].shape as? MeshShape)
        let toMember = scene.restToMember(n, mesh)
        let origin = try XCTUnwrap(toMember.applied(to: Point3(0, 0, 0)))
        XCTAssertEqual(origin.x, 110, accuracy: 1e-9, "the part's joint and the slab's `at`")
        XCTAssertEqual(origin.y, 20, accuracy: 1e-9)
        XCTAssertEqual(origin.z, 0, accuracy: 1e-9)
        let lit = try XCTUnwrap(scene.litFinish(n, mesh))
        XCTAssertEqual(lit.restToMember, toMember)
        let way = try XCTUnwrap(lit.grainWay)
        XCTAssertGreaterThan(simd_length((way.vector - SIMD3(1, 0, 0))), 0.5, "the turned slab's own space runs another way")
        let back = toMember.applied(to: way).vector
        XCTAssertEqual(back.x, 1, accuracy: 1e-9)
        XCTAssertEqual(back.y, 0, accuracy: 1e-9)
        XCTAssertEqual(back.z, 0, accuracy: 1e-9)
    }
}
