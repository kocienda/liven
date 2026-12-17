import XCTest
import CoreGraphics
import LivenEngine
@testable import LivenKit

/// A material's pattern and its real end: `pattern = { kind = … }` and `[material.<name>.real]` read and chained
/// through `like` key by key, the `real` dial resolved as `jaunt` is with Neomod's at 0.3, each number moved by its
/// kind's curve, and the refusals of what the dial never moves.
final class MaterialPatternTests: XCTestCase {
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

    private func number(_ p: MaterialPattern?, _ key: String) -> Double? {
        guard case .number(let n)? = p?.values[key] else { return nil }
        return n
    }

    private let woods = """
    [material.timber]
    color = "#a07040"
    pattern = { kind = "rings", pith = [0, 0, 0], way = [0, 1, 0], width = 8, latewood = 0.3, pores = 2, waver = [0.4], early_color = "#c09060", seed = 7 }

    [material.timber.real]
    highlight = 0.6
    color = "#806040"
    pattern = { width = 4, latewood = 0.5, pores = 10, waver = [0.2, 0.3, 0.1], early_color = "#e0b080" }

    [material.oaky]
    like = "timber"
    pattern = { width = 6 }

    [material.piney]
    like = "oaky"
    pattern = { latewood = 0.2 }

    [material.piney.real]
    pattern = { latewood = 0.7 }
    """

    // MARK: Reading and the chain

    func testAPatternAndItsRealEndAreRead() throws {
        let timber = try XCTUnwrap(try style(woods).material("timber"))
        XCTAssertEqual(timber.pattern?.kind, "rings")
        XCTAssertEqual(timber.pattern?.seed, 7)
        XCTAssertEqual(number(timber.pattern, "width"), 8)
        XCTAssertEqual(timber.pattern?.values["early_color"], .color("#c09060"))
        XCTAssertEqual(timber.pattern?.values["waver"], .list([0.4]))
        XCTAssertEqual(timber.realLook.highlight, 0.6)
        XCTAssertEqual(timber.realLook.color, "#806040")
        XCTAssertEqual(timber.realPattern["width"], .number(4))
    }

    func testBothEndsChainThroughLikeKeyByKey() throws {
        let s = try style(woods)
        let oaky = try XCTUnwrap(s.material("oaky"))
        XCTAssertEqual(oaky.pattern?.kind, "rings", "the kind comes from the family")
        XCTAssertEqual(number(oaky.pattern, "width"), 6, "its own number wins")
        XCTAssertEqual(number(oaky.pattern, "latewood"), 0.3, "a number it leaves out is its family's")
        XCTAssertEqual(oaky.pattern?.seed, 7)
        XCTAssertEqual(oaky.realPattern["width"], .number(4), "the real end chains too")
        let piney = try XCTUnwrap(s.material("piney"))
        XCTAssertEqual(number(piney.pattern, "width"), 6, "two links up")
        XCTAssertEqual(number(piney.pattern, "latewood"), 0.2)
        XCTAssertEqual(piney.realPattern["latewood"], .number(0.7))
        XCTAssertEqual(piney.realPattern["pores"], .number(10))
        XCTAssertEqual(piney.realLook.highlight, 0.6)
    }

    func testAPatternOfAnotherKindTakesNoneOfItsFamilysNumbers() throws {
        let s = try style(woods + "\n[material.stony]\nlike = \"timber\"\npattern = { kind = \"veins\", width = 3 }\n")
        let stony = try XCTUnwrap(s.material("stony"))
        XCTAssertEqual(stony.pattern?.kind, "veins")
        XCTAssertEqual(stony.pattern?.values.keys.sorted(), ["width"])
        XCTAssertTrue(stony.realPattern.isEmpty)
        XCTAssertEqual(stony.realLook.highlight, 0.6, "the look's real end still chains")
    }

    // MARK: The dial

    func testAtZeroOrWithNoRealEndAMaterialIsItself() throws {
        let s = try style(woods)
        let timber = try XCTUnwrap(s.material("timber"))
        XCTAssertEqual(timber.dialed(0, style: s), timber)
        let plain = try XCTUnwrap(try style("[material.plain]\ncolor = \"#a07040\"\nhighlight = 0.2\n").material("plain"))
        XCTAssertEqual(plain.dialed(1, style: s), plain)
    }

    func testEachNumberMovesByItsCurve() throws {
        let s = try style(woods)
        let timber = try XCTUnwrap(s.material("timber"))
        let half = timber.dialed(0.5, style: s)
        XCTAssertEqual(number(half.pattern, "width")!, 6, accuracy: 1e-9, "a straight blend")
        XCTAssertEqual(number(half.pattern, "pores")!, 6, accuracy: 1e-9, "a count: the caricature's and half the extra")
        XCTAssertEqual(half.pattern?.values["waver"], .list([0.30000000000000004, 0.15, 0.05]), "an octave both have blends; one the caricature lacks is its real strength times the dial")
        XCTAssertEqual(half.look.highlight!, 0.45, accuracy: 1e-9, "a look key blends from its caricature")
        XCTAssertEqual(half.pattern?.seed, 7, "the seed never moves")
        XCTAssertEqual(half.pattern?.values["pith"], .list([0, 0, 0]), "the field never moves")
        let full = timber.dialed(1, style: s)
        XCTAssertEqual(number(full.pattern, "width"), 4)
        XCTAssertEqual(full.look.color, "#806040")
        XCTAssertEqual(full.pattern?.values["early_color"], .color("#e0b080"))
        guard case .color(let mid)? = half.pattern?.values["early_color"] else { return XCTFail("no color") }
        XCTAssertEqual(mid, "#d0a070", "colors blend")
    }

    func testAKeyTheCaricatureLeavesOutMovesFromWhatThePainterDrawsInItsPlace() throws {
        let s = try style("""
        [material.board]
        pattern = { kind = "rings" }
        [material.board.real]
        pattern = { width = 4, bump = 0.8, pores = 6, early_color = "#e0b080" }
        """)
        let board = try XCTUnwrap(s.material("board"))
        let low = board.dialed(0.3, style: s)
        XCTAssertEqual(number(low.pattern, "width")!, 6 + (4 - 6) * 0.3, accuracy: 1e-9, "from the painter's 6 px, not all of the real end at once")
        XCTAssertEqual(number(low.pattern, "bump")!, 0.24, accuracy: 1e-9)
        XCTAssertEqual(number(low.pattern, "pores")!, 1.8, accuracy: 1e-9)
        XCTAssertNil(low.pattern?.values["early_color"], "a color it leaves out is the surface's own below the dial's middle")
        let high = board.dialed(0.6, style: s)
        XCTAssertEqual(high.pattern?.values["early_color"], .color("#e0b080"))
        XCTAssertEqual(number(board.dialed(1, style: s).pattern, "width"), 4)
    }

    func testAFadingFeatureComesInOverItsOwnStretch() throws {
        let s = try style("""
        [material.stone]
        pattern = { kind = "veins", depth = 0 }
        [material.stone.real]
        pattern = { depth = 1 }
        """)
        let stone = try XCTUnwrap(s.material("stone"))
        XCTAssertEqual(number(stone.dialed(0.3, style: s).pattern, "depth"), 0, "nothing below its stretch")
        XCTAssertEqual(number(stone.dialed(0.65, style: s).pattern, "depth")!, 0.5, accuracy: 1e-9, "half at its stretch's middle")
        XCTAssertEqual(number(stone.dialed(1, style: s).pattern, "depth"), 1)
    }

    func testTheCaricaturesFeaturesAreASubsetOfTheRealOnes() throws {
        let s = try style(woods)
        let timber = try XCTUnwrap(s.material("timber"))
        var last = -1.0
        for step in 0...10 {
            let pores = number(timber.dialed(Double(step) / 10, style: s).pattern, "pores")!
            XCTAssertGreaterThanOrEqual(pores, 2)
            XCTAssertGreaterThanOrEqual(pores, last, "a feature, once in, stays in as the dial rises")
            last = pores
        }
        let why = refusal(woods + "\n[material.sparse]\nlike = \"timber\"\n[material.sparse.real]\npattern = { pores = 1 }\n")
        XCTAssertTrue(why.contains("the caricature's features are a subset of the real ones"), why)
    }

    // MARK: Refusals

    func testWhatTheDialNeverMovesIsRefusedAtTheRealEnd() {
        for (key, said) in [("kind = \"veins\"", "kind"), ("seed = 3", "seed"), ("place = \"surface\"", "placement")] {
            let why = refusal("[material.w]\npattern = { kind = \"rings\" }\n[material.w.real]\npattern = { \(key) }\n")
            XCTAssertTrue(why.contains("is the pattern's \(said), which the `real` dial never moves"), why)
        }
        let field = refusal("[material.w]\npattern = { kind = \"rings\" }\n[material.w.real]\npattern = { pith = [1, 2, 3] }\n")
        XCTAssertTrue(field.contains("part of the pattern's field, which the `real` dial never moves"), field)
        let physics = refusal("[material.w]\n[material.w.real]\nbounce = 0.2\n")
        XCTAssertTrue(physics.contains("is what the material is, the same at both ends of the dial"), physics)
    }

    func testAPatternsKeysAreHeldToItsKind() {
        let unknown = refusal("[material.w]\npattern = { kind = \"spots\" }\n")
        XCTAssertTrue(unknown.contains("which is no pattern (there are: rings, veins, weave, cells)"), unknown)
        let foreign = refusal("[material.w]\npattern = { kind = \"rings\", pitch = 2 }\n")
        XCTAssertTrue(foreign.contains("has `pitch`, which a `rings` pattern does not take"), foreign)
        let range = refusal("[material.w]\npattern = { kind = \"rings\", latewood = 2 }\n")
        XCTAssertTrue(range.contains("`latewood` is 2, not from 0 to 1"), range)
        let noKind = refusal("[material.w]\npattern = { width = 2 }\n")
        XCTAssertTrue(noKind.contains("writes a pattern with no `kind`"), noKind)
        let surface = refusal("[material.w]\npattern = { kind = \"rings\", place = \"surface\" }\n")
        XCTAssertTrue(surface.contains("is laid in space only"), surface)
        let weave = refusal("[material.w]\npattern = { kind = \"weave\", weave = \"knit\" }\n")
        XCTAssertTrue(weave.contains("`knit`, not one of `plain`, `twill`, `satin`"), weave)
    }

    /// A knot takes a seventh number, its check, from 0 to 1, and no eighth; `taper`, `knot_flow` and `pore_size`
    /// are held to their ranges; and the rings take them as their numbers.
    func testTheRingsKeysOfTaperKnotsAndPores() throws {
        let check = refusal("[material.w]\npattern = { kind = \"rings\", knot_1 = [10, 90, 20, 0.3, 5, 0, 1.5] }\n")
        XCTAssertTrue(check.contains("a check of 1.5, not from 0 to 1"), check)
        let eight = refusal("[material.w]\npattern = { kind = \"rings\", knot_1 = [10, 90, 20, 0.3, 5, 0, 0.5, 1] }\n")
        XCTAssertTrue(eight.contains("not six or seven numbers"), eight)
        let taper = refusal("[material.w]\npattern = { kind = \"rings\", taper = 2 }\n")
        XCTAssertTrue(taper.contains("`taper` is 2, not from 0 to 1"), taper)
        let pore = refusal("[material.w]\npattern = { kind = \"rings\", pore_size = 0 }\n")
        XCTAssertTrue(pore.contains("not a length more than 0"), pore)
        let p = MaterialPattern(kind: "rings", values: [
            "taper": .number(0.05), "knot_flow": .number(3), "pore_size": .number(1.5), "knot_1": .list([10, 90, 20, 0.3, 5, 0, 0.7]),
        ])
        let r = MeshShape.Finish.rings(p, style: try style(woods))
        XCTAssertEqual(r.taper, 0.05)
        XCTAssertEqual(r.knotFlow, 3)
        XCTAssertEqual(r.poreSize, 1.5)
        XCTAssertEqual(r.knots.first?.check, 0.7)
        let plain = MeshShape.Finish.rings(MaterialPattern(kind: "rings", values: ["knot_1": .list([10, 90, 20, 0.3, 5, 0])]), style: try style(woods))
        XCTAssertEqual([plain.taper, plain.knotFlow, plain.poreSize, plain.knots.first?.check ?? -1], [0, 0, 0, 0], "left out, they are none")
    }

    func testTheVeinsKeysOfBreaksAndBands() throws {
        let breaks = refusal("[material.w]\npattern = { kind = \"veins\", breaks = 2 }\n")
        XCTAssertTrue(breaks.contains("`breaks` is 2, not from 0 to 1"), breaks)
        let bands = refusal("[material.w]\npattern = { kind = \"veins\", bands = 0 }\n")
        XCTAssertTrue(bands.contains("not a length more than 0"), bands)
        let cloud = refusal("[material.w]\npattern = { kind = \"veins\", band_cloud = -1 }\n")
        XCTAssertTrue(cloud.contains("`band_cloud` is -1, not from 0 to 1"), cloud)
        let p = MaterialPattern(kind: "veins", values: [
            "breaks": .number(0.6), "bands": .number(240), "band_width": .number(80), "band_cloud": .number(0.5),
        ])
        let v = MeshShape.Finish.veins(p, style: try style(woods))
        XCTAssertEqual([v.breaks, v.bands, v.bandWidth, v.bandCloud], [0.6, 240, 80, 0.5])
        let plain = MeshShape.Finish.veins(MaterialPattern(kind: "veins", values: [:]), style: try style(woods))
        XCTAssertEqual([plain.breaks, plain.bands, plain.bandWidth, plain.bandCloud], [0, 0, 0, 0], "left out, they are none")
        XCTAssertEqual(PatternKind.neutral("veins", "breaks"), 0, "the dial moves breaks from none")
        XCTAssertEqual(PatternKind.neutral("veins", "band_cloud"), 0)
        XCTAssertEqual(PatternKind.named("veins")?.keys["bands"]?.curve, .field, "the bands' layout never moves with the dial")
    }

    /// A weave's `drawn` is `cells` or `threads`, its `flecks` and `rib` held from 0 to 1, and the weave takes them;
    /// left out, it is drawn in cells as before, and the dial moves `flecks` and `rib` and never `drawn`.
    func testTheWeaveKeysOfThreads() throws {
        let drawn = refusal("[material.w]\npattern = { kind = \"weave\", drawn = \"yarn\" }\n")
        XCTAssertTrue(drawn.contains("`yarn`, not one of `cells`, `threads`"), drawn)
        let flecks = refusal("[material.w]\npattern = { kind = \"weave\", flecks = 2 }\n")
        XCTAssertTrue(flecks.contains("`flecks` is 2, not from 0 to 1"), flecks)
        let rib = refusal("[material.w]\npattern = { kind = \"weave\", rib = -1 }\n")
        XCTAssertTrue(rib.contains("`rib` is -1, not from 0 to 1"), rib)
        let p = MaterialPattern(kind: "weave", values: [
            "weave": .word("twill"), "drawn": .word("threads"), "flecks": .number(0.6), "rib": .number(0.4),
        ])
        let w = MeshShape.Finish.weave(p, style: try style(woods))
        XCTAssertTrue(w.threads)
        XCTAssertEqual([w.flecks, w.rib], [0.6, 0.4])
        XCTAssertEqual(w.words.count, Shaders.weaveThreadWords)
        let plain = MeshShape.Finish.weave(MaterialPattern(kind: "weave", values: ["weave": .word("twill")]), style: try style(woods))
        XCTAssertFalse(plain.threads, "left out, drawn in cells")
        XCTAssertEqual([plain.flecks, plain.rib], [0, 0])
        XCTAssertEqual(plain.words.count, Shaders.weaveWords, "and laid out as before")
        XCTAssertEqual(PatternKind.neutral("weave", "flecks"), 0, "the dial moves flecks from none")
        XCTAssertEqual(PatternKind.neutral("weave", "rib"), 0)
        XCTAssertEqual(PatternKind.named("weave")?.keys["drawn"]?.curve, .field, "how it is drawn never moves with the dial")
    }

    func testTheDialIsHeldFromZeroToOne() {
        let why = refusal("[material]\nreal = 1.5\n")
        XCTAssertTrue(why.contains("`style.material.real` is how far from a material's caricature toward its real end"), why)
        XCTAssertTrue(refusal("[material.real]\ncolor = \"#ffffff\"\n").contains("is the `real` dial a style sets"))
    }

    // MARK: Where the dial comes from

    func testNeomodsDialIsPointThree() throws {
        XCTAssertEqual(try Style.load(name: "neomod", dir: nil, overrides: [:]).real, 0.3)
        XCTAssertEqual(try Style.load(name: "tug", dir: nil, overrides: [:]).real, 0, "a style that writes none is at its caricatures")
    }

    func testTheStyleTextCarriesThePatternAndTheRealEnd() throws {
        let s = try style("[material]\nreal = 0.4\n" + woods)
        let text = s.toml
        XCTAssertTrue(text.contains("[material]\nreal = 0.4\n"), text)
        XCTAssertTrue(text.contains("[material.timber.real]\n"), text)
        let back = try style(text)
        XCTAssertEqual(back.real, 0.4)
        for name in ["timber", "oaky", "piney"] { XCTAssertEqual(back.material(name), s.material(name), name) }
    }

    func testTheMaterialsListingNamesThePatternAndTheRealEnd() throws {
        let lines = try style(woods).materialsText
        let timber = try XCTUnwrap(lines.first { $0.hasPrefix("timber") })
        XCTAssertTrue(timber.contains("pattern rings"), timber)
        XCTAssertTrue(timber.contains("real color, highlight, pattern.early_color, pattern.latewood, pattern.pores, pattern.waver, pattern.width"), timber)
    }

    /// The listing ends with every kind, what it is and where it is laid, and every key it takes with its meaning.
    func testTheMaterialsListingSaysEachKindsKeys() throws {
        let lines = try style(woods).materialsText
        XCTAssertTrue(lines.contains("rings: a log's growth, its rings about a pith; laid in space unless it says"))
        XCTAssertTrue(lines.contains("weave: threads in a sheet, laid on its surface; laid on the surface unless it says"))
        XCTAssertTrue(lines.contains("  knot_8: " + PatternKind.named("rings")!.keys["knot_8"]!.meaning))
        for kind in PatternKind.all {
            let head = try XCTUnwrap(lines.firstIndex { $0.hasPrefix(kind.name + ": ") }, kind.name)
            XCTAssertEqual(Array(lines[(head + 1)...].prefix(kind.order.count)), kind.order.map { "  \($0): \(kind.keys[$0]!.meaning)" }, kind.name)
        }
    }

    private func load(_ movie: String, use: String = "", mesh: String = "") throws -> Scene {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("material-real-\(UUID().uuidString)")
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        try """
        material = "timber"

        [group.body]
        joint = [0, 0, 0]

        [[shape]]
        in = "body"
        id = "ball"
        kind = "mesh"
        finish = "lit"
        axis = [[0, -50, 0], [0, 50, 0]]
        rings = [{ at = 0, size = [10, 10] }, { at = 0.5, size = [100, 100] }, { at = 1, size = [10, 10] }]
        \(mesh)
        """.write(to: folder.appendingPathComponent("props/orb.toml"), atomically: true, encoding: .utf8)
        let url = folder.appendingPathComponent("orb.liven")
        try """
        size = [400, 300]
        fps = 2
        end = 1
        \(movie)

        [style]
        name = "neomod"

        \(woods)

        [[shape]]
        cast-member = "orb"
        id = "o"
        at = [200, 150]
        \(use)
        """.write(to: url, atomically: true, encoding: .utf8)
        guard let s = try loadDrawing(scene: url) as? Scene else { throw LivenError("not a scene") }
        return s
    }

    private func mesh(_ s: Scene) throws -> Int { try XCTUnwrap(s.actors.indices.first { s.actors[$0].shape is MeshShape }) }

    func testTheDialIsResolvedAsJauntIs() throws {
        let styled = try load("")
        XCTAssertEqual(styled.actors[try mesh(styled)].realOf, 0.3, "Neomod's")
        XCTAssertTrue(styled.summary.contains("real: 0.3 (the style's)"), styled.summary.joined(separator: "\n"))
        let movie = try load("real = 0.8")
        XCTAssertEqual(movie.actors[try mesh(movie)].realOf, 0.8, "the movie's over its style's")
        XCTAssertTrue(movie.summary.contains("real: 0.8 (the movie's)"), movie.summary.joined(separator: "\n"))
        let own = try load("real = 0.8", use: "real = 1")
        XCTAssertEqual(own.actors[try mesh(own)].realOf, 1, "the use's own over the movie's")
        XCTAssertTrue(own.summary.contains("real: 0.8 (the movie's), 1 thing sets its own"), own.summary.joined(separator: "\n"))
    }

    func testALitMeshIsDrawnAtItsDial() throws {
        for (use, hex) in [("real = 0", [160.0, 112, 64]), ("real = 1", [128, 96, 64])] {
            let s = try load("", use: use)
            let n = try mesh(s)
            guard case .color(let c)? = try XCTUnwrap(s.actors[n].shape as? MeshShape).paint.fill else { return XCTFail("no color") }
            XCTAssertEqual(Ink.components(c).prefix(3).map { ($0 * 255).rounded() }, hex, use)
            let lit = try XCTUnwrap(s.litFinish(n, s.actors[n].shape as! MeshShape))
            XCTAssertEqual(Double(lit.strength), use == "real = 1" ? 0.6 : MeshShape.Finish.plain.strength, accuracy: 1e-6, use)
        }
    }

    // MARK: The pattern the painter takes

    func testALitMeshTakesItsMaterialsPatternToThePainter() throws {
        let s = try load("")
        let n = try mesh(s)
        let pattern = try XCTUnwrap(try XCTUnwrap(s.litFinish(n, s.actors[n].shape as! MeshShape)).pattern)
        XCTAssertEqual(pattern.kind, .rings)
        XCTAssertFalse(pattern.onSurface, "rings are a field in space")
        XCTAssertEqual(pattern.seed, 7, "the material's seed")
        XCTAssertEqual(pattern.color, 1, "all of its color where it writes no share")
        XCTAssertEqual(pattern.bump, 0)
    }

    func testAMeshsOwnPatternLaysOverItsMaterialsKeyByKey() throws {
        let s = try load("", mesh: "pattern = { seed = 11, bump = 0.5, color_share = 0.25 }")
        let n = try mesh(s)
        let pattern = try XCTUnwrap(try XCTUnwrap(s.litFinish(n, s.actors[n].shape as! MeshShape)).pattern)
        XCTAssertEqual(pattern.kind, .rings, "the kind is its material's")
        XCTAssertEqual(pattern.seed, 11, "its own seed, so two boards of one oak are two boards")
        XCTAssertEqual(pattern.bump, 0.5)
        XCTAssertEqual(pattern.color, 0.25)
        let mesh = try XCTUnwrap(s.actors[n].shape as? MeshShape)
        XCTAssertNil(mesh.pattern, "a material pattern is not the stripes its tones lay by address")
    }

    func testAMeshsOwnPatternTakesOnlyItsKindsKeys() {
        XCTAssertThrowsError(try load("", mesh: "pattern = { pitch = 3 }")) { error in
            XCTAssertTrue("\(error)".contains("does not take"), "\(error)")
        }
        XCTAssertThrowsError(try load("", mesh: "pattern = { kind = \"cells\", early_color = \"#ffffff\" }")) { error in
            XCTAssertTrue("\(error)".contains("does not take"), "a pattern of another kind takes none of its material's: \(error)")
        }
    }

    func testAMovieWithNoRealEndPrintsNoRealLine() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("material-real-none-\(UUID().uuidString)")
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent("plain.liven")
        try "size = [400, 300]\nfps = 2\nend = 1\n[style]\nname = \"neomod\"\n[[shape]]\nkind = \"disc\"\nat = [200, 150]\nsize = [40, 40]\n".write(to: url, atomically: true, encoding: .utf8)
        guard let s = try loadDrawing(scene: url) as? Scene else { throw LivenError("not a scene") }
        XCTAssertFalse(s.summary.contains { $0.hasPrefix("real:") }, s.summary.joined(separator: "\n"))
    }
}
