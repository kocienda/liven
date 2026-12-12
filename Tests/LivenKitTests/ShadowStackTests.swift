import CoreGraphics
import Foundation
@testable import LivenKit
import LivenEngine
import Metal
import XCTest

/// A shadow darkens a pixel once, until something is painted over it: shadows that overlap on the ground read as
/// one, and a shadow falling across a shape painted before its caster still shows. A hard shadow is counted by the
/// stencil, a soft one by its amount, which takes the larger of the shadows that reach a pixel. The same picture
/// whether it is painted from nothing or from what the store kept, flat or under a camera; and a glow, which is
/// light, is not counted.
final class ShadowStackTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    override func setUpWithError() throws {
        try XCTSkipIf(MTLCreateSystemDefaultDevice() == nil, "no Metal device")
    }

    /// On a gray ground, two white squares whose half-black shadows, 30 px right and 30 px down, overlap on the
    /// ground, and a red square painted between them that the second's shadow falls across: a (40…80, 40…80), whose
    /// shadow lies over 70…110 both ways; c (100…160 both ways), no shadow of its own; b (60…100, 40…80), whose shadow
    /// lies over 90…130 across and 70…110 down.
    func movie(_ extra: String = "", blur: Double = 0) -> String {
        "size = [200, 200]\n[style]\nname = \"tug\"\n[style.ground]\ncolor = \"#808080\"\npattern = \"plain\"\n"
            + "[style.shadow]\ndx = 30\ndy = -30\nblur = \(blur)\nalpha = 0.5\n\(extra)\n"
            + square("a", at: [60, 60], size: 40, color: "#ffffff")
            + square("c", at: [130, 130], size: 60, color: "#ff0000", "shadow = false")
            + square("b", at: [80, 60], size: 40, color: "#ffffff")
    }

    func square(_ id: String, at: [Double], size: Double, color: String, _ keys: String = "") -> String {
        "[[shape]]\nkind = \"rect\"\nid = \"\(id)\"\nradius = 0\ncolor = \"\(color)\"\nat = [\(at[0]), \(at[1])]\nsize = [\(size), \(size)]\n\(keys)\n"
    }

    func scene(_ text: String) throws -> Scene {
        try XCTUnwrap(try loadDrawing(text: text, at: package.appendingPathComponent("Examples/hello.toml")) as? Scene)
    }

    func pixel(_ b: LookBitmap, _ x: Int, _ y: Int) -> [Int] {
        let i = (y * b.width + x) * 4
        return b.bytes[i ..< i + 3].map(Int.init)
    }

    func assertNear(_ got: [Int], _ want: [Int], _ what: String, file: StaticString = #filePath, line: UInt = #line) {
        if zip(got, want).contains(where: { abs($0 - $1) > 3 }) { XCTFail("\(what) is \(got), not \(want)", file: file, line: line) }
    }

    /// The picture's pixels where the rule shows.
    func assertOnce(_ b: LookBitmap, _ how: String, file: StaticString = #filePath, line: UInt = #line) {
        let shadowed = [64, 64, 64]
        assertNear(pixel(b, 75, 95), shadowed, "\(how): a's shadow alone", file: file, line: line)
        assertNear(pixel(b, 120, 95), shadowed, "\(how): b's shadow alone", file: file, line: line)
        assertNear(pixel(b, 100, 95), shadowed, "\(how): the two shadows overlapping on the ground, darkened once", file: file, line: line)
        assertNear(pixel(b, 95, 105), shadowed, "\(how): the two overlapping, beside c", file: file, line: line)
        assertNear(pixel(b, 105, 105), [128, 0, 0], "\(how): b's shadow across c, painted after a's shadow fell there", file: file, line: line)
        assertNear(pixel(b, 150, 150), [255, 0, 0], "\(how): c where no shadow falls", file: file, line: line)
        assertNear(pixel(b, 20, 20), [128, 128, 128], "\(how): the ground", file: file, line: line)
    }

    func testOverlappingHardShadowsDarkenOnce() throws {
        let s = try scene(movie())
        assertOnce(try LookBitmap(try s.image(at: 0, scale: 1, ground: true)), "flat")
    }

    func testAWarmPictureIsTheColdOne() throws {
        let s = try scene(movie())
        let cold = try LookBitmap(try s.image(at: 0, scale: 1, ground: true))
        // Painted again, every square has stopped and is drawn from what the store kept of it, its shadow among it.
        _ = try s.image(at: 0, scale: 1, ground: true)
        let warm = try LookBitmap(try s.image(at: 0, scale: 1, ground: true))
        let kept = try XCTUnwrap(try s.plan(at: 0, scale: 1, ground: true, store: s.paintStore).view).shapes
        XCTAssertTrue(kept.contains { $0?.marks?.draws.contains { $0.mode == .cast } ?? false }, "a kept square keeps its shadow as a cast")
        XCTAssertEqual(warm.bytes, cold.bytes)
        assertOnce(warm, "warm")
    }

    func testUnderACameraTheRuleHolds() throws {
        let s = try scene(movie("[camera]"))
        let plan = try s.plan(at: 0, scale: 1, ground: true)
        XCTAssertTrue(plan.deep)
        let cold = try LookBitmap(try s.image(at: 0, scale: 1, ground: true))
        assertOnce(cold, "deep")
        _ = try s.image(at: 0, scale: 1, ground: true)
        let warm = try LookBitmap(try s.image(at: 0, scale: 1, ground: true))
        XCTAssertEqual(warm.bytes, cold.bytes)
    }

    /// A soft shadow's blur, small enough that the points the rule is read at lie where each shadow is whole.
    let soft = 4.0

    func testOverlappingSoftShadowsDarkenOnce() throws {
        let s = try scene(movie(blur: soft))
        let plan = try s.plan(at: 0, scale: 1, ground: true)
        XCTAssertTrue(plan.items.contains { ($0.shadow?.blur ?? 0) > 0 }, "the squares cast soft shadows")
        assertOnce(try LookBitmap(try s.image(at: 0, scale: 1, ground: true)), "soft")
    }

    func testASoftWarmPictureIsTheColdOne() throws {
        let s = try scene(movie(blur: soft))
        let cold = try LookBitmap(try s.image(at: 0, scale: 1, ground: true))
        _ = try s.image(at: 0, scale: 1, ground: true)
        let warm = try LookBitmap(try s.image(at: 0, scale: 1, ground: true))
        XCTAssertEqual(warm.bytes, cold.bytes)
        assertOnce(warm, "soft, warm")
    }

    func testUnderACameraTheSoftRuleHolds() throws {
        let s = try scene(movie("[camera]", blur: soft))
        XCTAssertTrue(try s.plan(at: 0, scale: 1, ground: true).deep)
        let cold = try LookBitmap(try s.image(at: 0, scale: 1, ground: true))
        assertOnce(cold, "soft, deep")
        _ = try s.image(at: 0, scale: 1, ground: true)
        let warm = try LookBitmap(try s.image(at: 0, scale: 1, ground: true))
        XCTAssertEqual(warm.bytes, cold.bytes)
    }

    /// A half-clear square over its own soft shadow shows the shadow through it, as a shape over its shadow always
    /// did, and is not darkened itself: its shadow fades with it, a quarter black, so the ground under the shadow
    /// alone is 96, and the square is white at half over that and over the bare ground.
    func testAHalfClearShapeShowsItsOwnSoftShadowAsBefore() throws {
        // a alone, half clear, at 40…80 both ways, its shadow over 70…110.
        let alone = "size = [200, 200]\n[style]\nname = \"tug\"\n[style.ground]\ncolor = \"#808080\"\npattern = \"plain\"\n"
            + "[style.shadow]\ndx = 30\ndy = -30\nblur = \(soft)\nalpha = 0.5\n" + square("a", at: [60, 60], size: 40, color: "#ffffff", "opacity = 0.5")
        let b = try LookBitmap(try scene(alone).image(at: 0, scale: 1, ground: true))
        assertNear(pixel(b, 100, 100), [96, 96, 96], "a's shadow alone")
        assertNear(pixel(b, 75, 75), [175, 175, 175], "a over its own shadow")
        assertNear(pixel(b, 50, 50), [192, 192, 192], "a over the ground")
    }

    /// A glow is light: two that overlap brighten the ground twice, where two shadows would darken it once.
    func testOverlappingGlowsAreNotCounted() throws {
        let rect = CGRect(x: 0, y: 0, width: 20, height: 20)
        let path = CGPath(rect: rect, transform: nil)
        func picture(light: Bool) throws -> LookBitmap {
            var plan = FramePlan(width: 100, height: 60, pixels: (100, 60))
            let ground = CGPath(rect: CGRect(x: 0, y: 0, width: 100, height: 60), transform: nil)
            plan.items = [FramePlan.Item(source: .shape(0), place: Transform3(CGAffineTransform.identity), ops: [.fill(ground, rule: .winding, ink: .color(CGColor(srgbRed: 0.5, green: 0.5, blue: 0.5, alpha: 1)), box: CGSize(width: 100, height: 60))], opacity: 1, route: .direct)]
            let c: Float = light ? 0.25 : 0
            for (n, x) in [(1, 10.0), (2, 20.0)] {
                // Each cast 30 px down onto the ground below its square, the two overlapping across 20…30.
                let cast = PaintShadow(dx: 0, dy: 30, blur: 2, color: SIMD4(c, c, c, 0.25), light: light)
                plan.items.append(FramePlan.Item(source: .shape(n), place: Transform3(CGAffineTransform(translationX: x, y: 0)), ops: [.fill(path, rule: .winding, ink: .color(CGColor(srgbRed: 0, green: 0, blue: 1, alpha: 1)), box: rect.size)],
                                                 opacity: 1, shadow: cast, route: .layered))
            }
            var record = PaintTiming.Picture()
            return try LookBitmap(try XCTUnwrap(try MetalPainter.shared.paint(plan, store: PaintStore(), timing: &record)))
        }
        let lit = try picture(light: true), shaded = try picture(light: false)
        // At y 40, inside both casts at 25 and inside one at 15.
        XCTAssertGreaterThan(pixel(lit, 25, 40)[0], pixel(lit, 15, 40)[0] + 20, "two glows add")
        assertNear(pixel(shaded, 25, 40), pixel(shaded, 15, 40), "two shadows darken once")
    }

    func testAClipDeeperThanTheStencilHoldsIsRefused() throws {
        let rect = CGRect(x: 0, y: 0, width: 16, height: 16)
        let path = CGPath(rect: rect, transform: nil)
        func clipped(_ depth: Int) -> FramePlan {
            var ops = [PaintOp](repeating: .beginClip(path, rule: .winding), count: depth)
            ops.append(.fill(path, rule: .winding, ink: .color(CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1)), box: rect.size))
            ops += [PaintOp](repeating: .endClip, count: depth)
            var plan = FramePlan(width: 16, height: 16, pixels: (16, 16))
            plan.items = [FramePlan.Item(source: .shape(0), place: Transform3(CGAffineTransform.identity), ops: ops, opacity: 1, route: .direct)]
            return plan
        }
        var record = PaintTiming.Picture()
        XCTAssertNoThrow(try MetalPainter.shared.paint(clipped(MetalPainter.clipMost), store: PaintStore(), timing: &record))
        XCTAssertThrowsError(try MetalPainter.shared.paint(clipped(MetalPainter.clipMost + 1), store: PaintStore(), timing: &record)) {
            // The count holds six bits: the seventh is the mark of the surface art lies on.
            XCTAssertTrue("\($0)".contains("at most 63"), "\($0)")
        }
    }
}
