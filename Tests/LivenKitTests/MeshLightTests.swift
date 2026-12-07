import CoreGraphics
import Foundation
import XCTest
import LivenEngine
@testable import LivenKit

/// A mesh's light keys: `tones`, `smooth`, `shine` and `[pattern]`, read with their refusals and handed to the painter
/// as its surface's paint, each tone worked out by `Shade` from its color under its light, and following a
/// `frame.color`. A mesh that writes none of them paints as it always did.
final class MeshLightTests: XCTestCase {
    /// A member of one egg-shaped mesh in `color`, with `extra` written on it.
    func member(_ extra: String, color: String = "cream") -> String {
        """
        [group.head]
        joint = [0, 0, 0]

        [[shape]]
        in = "head"
        id = "egg"
        kind = "mesh"
        axis = [[0, -110, 0], [0, 110, 0]]
        rings = [{ at = 0, size = [0, 0] }, { at = 0.45, size = [180, 170] }, { at = 1, size = [0, 0] }]
        color = "\(color)"
        lit = 0.55
        \(extra)
        """
    }

    /// The member used once under a scene's light of `amount`, with `use` written on the use.
    func scene(member text: String, amount: Double = 1, shine: Double = 0.5, use: String = "") throws -> Scene {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("mesh-light-\(UUID().uuidString)")
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("props"), withIntermediateDirectories: true)
        try text.write(to: folder.appendingPathComponent("props/egged.toml"), atomically: true, encoding: .utf8)
        let movie = """
        size = [400, 400]
        fps = 2
        end = 1

        [style]
        name = "neomod"

        [light]
        sky = "#d9cdb4"
        from = [-1, 0.3, 0.4]
        amount = \(amount)
        shine = \(shine)

        [camera]

        [[shape]]
        cast-member = "egged"
        id = "it"
        at = [200, 200]
        \(use)
        """
        let url = folder.appendingPathComponent("egged.liven")
        try movie.write(to: url, atomically: true, encoding: .utf8)
        guard let s = try loadDrawing(scene: url) as? Scene else { throw LivenError("not a scene") }
        return s
    }

    /// The paint of the first surface the scene's plan at `t` hands the painter that is not art.
    func paint(_ s: Scene, at t: Double = 0) throws -> SurfacePaint {
        for item in try s.plan(at: t, scale: 1, ground: true).items {
            for op in item.ops { if case .surface(_, let paint) = op, !paint.art { return paint } }
        }
        throw LivenError("no surface")
    }

    func hex(_ c: CGColor?) -> String? {
        guard let c else { return nil }
        let k = Ink.components(c)
        return Shade.write(SIMD3(k[0], k[1], k[2]), alpha: nil)
    }

    func refusal(_ extra: String, file: StaticString = #filePath, line: UInt = #line) -> String {
        do {
            _ = try scene(member: member(extra))
            XCTFail("`\(extra)` was read", file: file, line: line)
            return ""
        } catch {
            return "\(error)"
        }
    }

    // MARK: Reading

    func testAMeshWithNoNewKeyPaintsAsItDid() throws {
        let style = try Style.load(name: "neomod", dir: nil, overrides: [:])
        let p = try paint(try scene(member: member("")))
        XCTAssertEqual(hex(p.shade), try Shade.of("cream", depth: 1, style: style), "its shade, one tone deep at the light's amount")
        XCTAssertTrue(p.deeper.isEmpty)
        XCTAssertFalse(p.smooth)
        XCTAssertNil(p.shine)
        XCTAssertNil(p.pattern)
    }

    /// Tone k is its color k tones deep times the light's amount; tone 1 is its shade exactly as before.
    func testEachToneIsItsColorThatManyTonesDeep() throws {
        let style = try Style.load(name: "neomod", dir: nil, overrides: [:])
        for amount in [1.0, 0.6] {
            let plain = try paint(try scene(member: member(""), amount: amount))
            let p = try paint(try scene(member: member("tones = 5"), amount: amount))
            XCTAssertEqual(hex(p.shade), hex(plain.shade), "tone 1 is the shade it had, at \(amount)")
            XCTAssertEqual(p.deeper.map { hex($0)! }, try (2...4).map { try Shade.of("cream", depth: Double($0) * amount, style: style) }, "at \(amount)")
        }
        XCTAssertEqual(try paint(try scene(member: member("tones = 3"))).deeper.count, 1)
    }

    /// A written shade is tone 1, and the tones past it are that shade stepped deeper.
    func testTheTonesPastAWrittenShadeStepFromIt() throws {
        let style = try Style.load(name: "neomod", dir: nil, overrides: [:])
        let p = try paint(try scene(member: member("tones = 3\nshade = \"#806040\""), amount: 0.8))
        XCTAssertEqual(hex(p.shade), "#806040")
        XCTAssertEqual(p.deeper.map { hex($0)! }, [try Shade.of("#806040", depth: 0.8, style: style)])
    }

    func testSmoothShineAndPatternReachThePainter() throws {
        let style = try Style.load(name: "neomod", dir: nil, overrides: [:])
        let p = try paint(try scene(member: member("smooth = true\nshine = 0.3\ntones = 3\npattern = { kind = \"bands\", count = 3, color = \"#ff0000\", turn = 15 }"), shine: 0.4))
        XCTAssertTrue(p.smooth)
        XCTAssertEqual(p.shine?.width, 0.3)
        let expected = Ink.mix(rgb(try style.hex("cream")), rgb(try style.hex(style.has("cream-shine") ? "cream-shine" : "cream")), 0.4)
        XCTAssertEqual(hex(p.shine?.color), hex(expected), "its color toward its shine at the light's strength")
        let pattern = try XCTUnwrap(p.pattern)
        XCTAssertEqual(pattern.kind, .bands)
        XCTAssertEqual(pattern.count, 3)
        XCTAssertEqual(pattern.turn, 15)
        XCTAssertEqual(pattern.ramp.map { hex($0)! }, ["#ff0000"] + (try (1...2).map { try Shade.of("#ff0000", depth: Double($0), style: style) }))
    }

    /// A shine's color is its role's `-shine` where the style names one.
    func testAShineIsTheRolesOwnWhereTheStyleNamesOne() throws {
        let style = try Style.load(name: "neomod", dir: nil, overrides: [:])
        guard let role = style.palette.keys.sorted().first(where: { !$0.hasSuffix("-shine") && style.has("\($0)-shine") }) else {
            throw XCTSkip("the style names no `-shine` role")
        }
        let p = try paint(try scene(member: member("shine = 0.2", color: role), shine: 1))
        XCTAssertEqual(hex(p.shine?.color), try style.hex("\(role)-shine"))
    }

    /// A `frame.color` carries the deeper tones and the shine with it, as it does the shade.
    func testAFrameColorCarriesTheTonesWithIt() throws {
        let style = try Style.load(name: "neomod", dir: nil, overrides: [:])
        let p = try paint(try scene(member: member("tones = 3\nshine = 0.2\nframe.color = \"= '#3060c0'\"")))
        XCTAssertEqual(hex(p.deeper.first), try Shade.of("#3060c0", depth: 2, style: style))
        XCTAssertEqual(hex(p.shade), try Shade.of("#3060c0", depth: 1, style: style))
        XCTAssertNotNil(p.shine)
        XCTAssertEqual(hex(p.shine?.color), try MeshShape.shineColor("#3060c0", strength: 0.5, style: style))
    }

    /// Toned art steps where its mesh steps: in the mesh's very tones where it is the mesh's color, and in its own
    /// color's tones, worked out under the light as a mesh's are, where it is another.
    func testTonedArtTakesItsOwnColorsTones() throws {
        let style = try Style.load(name: "neomod", dir: nil, overrides: [:])
        func art(_ color: String) -> String {
            "tones = 3\nshine = 0.2\nsmooth = true\n\n[[shape]]\nin = \"head\"\nid = \"patch\"\nkind = \"rect\"\nover = \"egg\"\n"
                + "address = [0.5, 0]\nat = [0, 0]\nsize = [60, 40]\ncolor = \"\(color)\"\ntoned = true\n"
        }
        func paints(_ s: Scene) throws -> (mesh: SurfacePaint, art: SurfacePaint) {
            var mesh: SurfacePaint?, art: SurfacePaint?
            for item in try s.plan(at: 0, scale: 1, ground: true).items {
                for op in item.ops { if case .surface(_, let p) = op { if p.art { art = art ?? p } else { mesh = mesh ?? p } } }
            }
            return (try XCTUnwrap(mesh), try XCTUnwrap(art))
        }
        let own = try paints(try scene(member: member(art("cream")), amount: 0.8))
        XCTAssertEqual(hex(own.art.shade), hex(own.mesh.shade), "in the mesh's color, the mesh's shade")
        XCTAssertEqual(own.art.deeper.map { hex($0) }, own.mesh.deeper.map { hex($0) })
        XCTAssertEqual(hex(own.art.shine?.color), hex(own.mesh.shine?.color))
        XCTAssertTrue(own.art.smooth)
        let other = try paints(try scene(member: member(art("#c03030")), amount: 0.8)).art
        XCTAssertEqual(hex(other.shade), try Shade.of("#c03030", depth: 0.8, style: style), "in another color, that color's shade")
        XCTAssertEqual(other.deeper.map { hex($0)! }, [try Shade.of("#c03030", depth: 1.6, style: style)])
        XCTAssertEqual(hex(other.shine?.color), try MeshShape.shineColor("#c03030", strength: 0.5, style: style))
        XCTAssertNil(other.pattern, "art takes no pattern")
    }

    // MARK: Refusals

    func testEachKeyRefusesWhatItCannotDraw() {
        XCTAssertTrue(refusal("tones = 6").contains(".tones`"))
        XCTAssertTrue(refusal("tones = 1").contains("from 2 to 5"))
        XCTAssertTrue(refusal("tones = 2.5").contains("whole number"))
        XCTAssertTrue(refusal("shine = 1.5").contains(".shine`"))
        XCTAssertTrue(refusal("pattern = { kind = \"spots\", count = 2, color = \"cream\" }").contains("`stripes`"))
        XCTAssertTrue(refusal("pattern = { kind = \"bands\", count = 0, color = \"cream\" }").contains("pattern.count"))
        XCTAssertTrue(refusal("pattern = { kind = \"bands\", count = 1.5, color = \"cream\" }").contains("pattern.count"))
        XCTAssertTrue(refusal("pattern = { kind = \"bands\", count = 2 }").contains("color"))
        XCTAssertTrue(refusal("pattern = { kind = \"bands\", count = 2, color = \"cream\", width = 3 }").contains("width"))
        XCTAssertTrue(refusal("pattern = { kind = \"bands\", count = 2, color = \"nope\" }").contains("nope"))
        XCTAssertTrue(refusal("pattern = 3").contains(".pattern`"))
        XCTAssertTrue(refusal("frame.tones = \"2\"").contains("frame"))
    }
}
