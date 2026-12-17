import XCTest
import CoreGraphics
import LivenEngine
@testable import LivenKit

/// A mesh's `finish`: the lit finish read with its keys and its refusals, its highlight falling back by the material
/// it is made of, and a mesh that writes none painted in its tones as it always was.
final class LitFinishKeysTests: XCTestCase {
    let path = "props/lit.toml.shape[0]"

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
        let lit = try XCTUnwrap(try read(tube(["finish": "lit", "highlight": 0.4, "highlight_size": 0.2])).finish).lit(material: "metal", light: light)
        XCTAssertEqual(lit.size, 0.2)
        XCTAssertEqual(lit.strength, 0.4)
    }

    func testAHighlightLeftOutIsItsMaterials() throws {
        let finish = try XCTUnwrap(try read(tube(["finish": "lit"])).finish)
        let metal = finish.lit(material: "metal", light: light), cloth = finish.lit(material: "cloth", light: light)
        XCTAssertEqual(metal.size, MeshShape.Finish.highlights["metal"]!.size)
        XCTAssertEqual(metal.strength, MeshShape.Finish.highlights["metal"]!.strength)
        XCTAssertLessThan(metal.size, cloth.size, "metal's highlight is tighter than cloth's")
        XCTAssertGreaterThan(metal.strength, cloth.strength, "and brighter")
        XCTAssertEqual(finish.lit(material: nil, light: light).size, MeshShape.Finish.plain.size)
        XCTAssertEqual(finish.lit(material: "no such", light: light).strength, MeshShape.Finish.plain.strength)
    }

    /// Every material the fallback cast is made of has a highlight of its own.
    func testEveryCarriedMaterialHasAHighlight() {
        for name in Style.underlayMaterials.keys {
            XCTAssertNotNil(MeshShape.Finish.highlights[name], "\(name) has no highlight")
        }
    }

    func testTheSkyIsTheLightsAndFillsLessUnderADeeperShade() throws {
        let finish = try XCTUnwrap(try read(tube(["finish": "lit"])).finish)
        let lit = finish.lit(material: nil, light: light)
        XCTAssertEqual(Ink.components(lit.sky).prefix(3).map { ($0 * 255).rounded() }, [51, 102, 153])
        XCTAssertEqual(lit.ambient, MeshShape.Finish.skyShare * 0.4, accuracy: 1e-9)
        var deep = light
        deep.amount = 1
        XCTAssertEqual(finish.lit(material: nil, light: deep).ambient, 0)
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
        XCTAssertEqual(finish.lit(material: nil, light: light).scatter, 0)
    }

    /// The living tissues scatter by their material where the mesh writes none: `muscle` deep red, and a material
    /// light does not pass into, `metal`, nothing. A written `scatter` wins, `scatter = 0` among it, and a written
    /// `scatter_color` retints the material's amount.
    func testATissueScattersByItsMaterial() throws {
        let finish = try XCTUnwrap(try read(tube(["finish": "lit"])).finish)
        let muscle = finish.lit(material: "muscle", light: light)
        XCTAssertEqual(muscle.scatter, MeshShape.Finish.scatters["muscle"]!.amount)
        XCTAssertEqual(Ink.components(try XCTUnwrap(muscle.scatterColor)).prefix(3).map { ($0 * 255).rounded() }, [90, 15, 20])
        XCTAssertEqual(finish.lit(material: "metal", light: light).scatter, 0)
        XCTAssertNil(finish.lit(material: "metal", light: light).scatterColor)
        for name in ["flesh", "muscle", "cartilage", "bone"] {
            XCTAssertNotNil(MeshShape.Finish.scatters[name], "\(name) scatters")
        }

        let none = try XCTUnwrap(try read(tube(["finish": "lit", "scatter": 0])).finish).lit(material: "muscle", light: light)
        XCTAssertEqual(none.scatter, 0, "a written 0 wins")
        let tinted = try XCTUnwrap(try read(tube(["finish": "lit", "scatter_color": "#ff0000"])).finish).lit(material: "muscle", light: light)
        XCTAssertEqual(tinted.scatter, MeshShape.Finish.scatters["muscle"]!.amount)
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
        let flesh = MeshShape.Finish.scatters["flesh"]!.color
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
        let lit = finish.lit(material: nil, light: SceneLight.panel(style: try env().style))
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
        let lit = try XCTUnwrap(try read(tube(["finish": "lit"])).finish).lit(material: nil, light: scene)
        XCTAssertEqual(lit.fills.count, 201)
        XCTAssertEqual(lit.fills[0].amount, 0.25)
        XCTAssertEqual(lit.fills[200].toward.vector.z, 1, accuracy: 1e-12)
        XCTAssertTrue(try XCTUnwrap(try read(tube(["finish": "lit"])).finish).lit(material: nil, light: try light([])).fills.isEmpty)
    }

    func testFillLightsOutsideTheirRulesAreRefused() {
        XCTAssertTrue(lightRefusal(["from": [0, 0, 1] as [Any]]).contains("a list of fill lights"))
        XCTAssertTrue(lightRefusal([[:] as [String: Any]]).contains("from"))
        XCTAssertTrue(lightRefusal([["from": [0, 0, 0] as [Any]]]).contains("not all 0"))
        XCTAssertTrue(lightRefusal([["from": [0, 0, 1] as [Any], "amount": -1]]).contains("0 or more"))
        XCTAssertTrue(lightRefusal([["from": [0, 0, 1] as [Any], "reach": 3]]).contains("reach"))
        XCTAssertTrue(lightRefusal([["from": [0, 0, 1] as [Any], "amount": "= t"]]).contains("fixed for the movie"))
    }
}
