import CoreGraphics
import Foundation
import IOSurface
@testable import LivenKit
import LivenEngine
import Metal
import XCTest

/// A camera's `aperture` and `focus`: read with their refusals, eased by a move and set by a formula, and painted as
/// one pass over the finished picture that blurs each pixel by how far its depth stands from the focus. What stands
/// at the focus stays sharp; what stands behind it blurs; an aperture of 0 is no key at all.
final class FocusTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    override func setUpWithError() throws {
        try XCTSkipIf(MTLCreateSystemDefaultDevice() == nil, "no Metal device")
    }

    func scene(_ text: String) throws -> Scene {
        try XCTUnwrap(try loadDrawing(text: text, at: package.appendingPathComponent("Examples/hello.toml")) as? Scene)
    }

    func refusal(_ text: String, file: StaticString = #filePath, line: UInt = #line) -> String {
        do {
            _ = try loadDrawing(text: text, at: package.appendingPathComponent("Examples/hello.toml"))
            XCTFail("the movie was read", file: file, line: line)
            return ""
        } catch {
            return "\(error)"
        }
    }

    /// Two white discs on a dark ground under a camera with `camera` keys: `near` on the picture plane, where the
    /// camera looks, and `far` set 2,000 back.
    func pair(_ camera: String = "") -> String {
        "size = [1080, 540]\nend = 2\n[style]\nname = \"tug\"\n[style.ground]\ncolor = \"#202020\"\npattern = \"plain\"\n[style.shadow]\nalpha = 0\n\n"
            + "[[shape]]\nkind = \"disc\"\nid = \"near\"\ncolor = \"#ffffff\"\nat = [270, 270]\nsize = [160, 160]\n\n"
            + "[[shape]]\nkind = \"disc\"\nid = \"far\"\ncolor = \"#ffffff\"\nat = [810, 270]\nsize = [160, 160]\ndepth = 2000\n\n"
            + "[camera]\n\(camera)\n"
    }

    let head = "size = [400, 300]\n"

    func testTheKeysAreRead() throws {
        let s = try scene(pair("aperture = 8\nfocus = 900"))
        let v = try XCTUnwrap(s.cameraValues(at: 0))
        XCTAssertEqual(v.aperture, 8)
        XCTAssertEqual(v.focusDistance, 900)
        XCTAssertEqual(s.focus(at: 0), FramePlan.Focus(distance: 900, aperture: 8))
        XCTAssertTrue(s.summary.joined(separator: " | ").contains("camera: perspective, 50 mm, aperture 8, focus at 900 px"), "\(s.summary)")

        // A focus not given is the distance to the camera's look: here the frame's middle, straight ahead.
        let looking = try scene(pair("aperture = 8"))
        let rest = try XCTUnwrap(looking.cameraValues(at: 0))
        XCTAssertEqual(rest.focusDistance, 1080 * 50 / 36, accuracy: 1e-9)
        XCTAssertTrue(looking.summary.joined(separator: " | ").contains("aperture 8, focus at its look"), "\(looking.summary)")

        // No aperture, or 0, is no focus; a movie with no camera has none.
        XCTAssertNil(try scene(pair()).focus(at: 0))
        XCTAssertNil(try scene(pair("aperture = 0")).focus(at: 0))
        XCTAssertFalse(try scene(pair()).summary.joined(separator: " | ").contains("aperture"))
    }

    func testAMoveEasesTheFocusAndAFormulaSetsIt() throws {
        let s = try scene(pair("aperture = 10\nmove = { at = 0, dur = 1, ease = \"linear\", focus = 3500, aperture = 20 }"))
        let start = try XCTUnwrap(s.cameraValues(at: 0))
        XCTAssertEqual(start.focusDistance, 1500, accuracy: 1e-9, "the focus eases from the distance to the look")
        let middle = try XCTUnwrap(s.cameraValues(at: 0.5))
        XCTAssertEqual(middle.focusDistance, 2500, accuracy: 1e-9)
        XCTAssertEqual(middle.aperture, 15, accuracy: 1e-9)
        let end = try XCTUnwrap(s.cameraValues(at: 1.5))
        XCTAssertEqual(end.focusDistance, 3500, accuracy: 1e-9)
        XCTAssertEqual(end.aperture, 20, accuracy: 1e-9)

        let framed = try scene(pair("aperture = 10\n[camera.frame]\nfocus = \"= 1000 + 500 * t\"\naperture = \"= pose * 2\""))
        let v = try XCTUnwrap(framed.cameraValues(at: 1))
        XCTAssertEqual(v.focusDistance, 1500, accuracy: 1e-9)
        XCTAssertEqual(v.aperture, 20, accuracy: 1e-9)
    }

    func testWhatTheKeysRefuse() {
        XCTAssertTrue(refusal(pair("aperture = -1")).contains("`camera.aperture` is -1.0: an aperture is 0 or more"))
        XCTAssertTrue(refusal(pair("focus = 0")).contains("`camera.focus` is 0.0: a focus is a distance from the camera"))
        XCTAssertTrue(refusal(pair("aperture = \"= 3\"")).contains("`camera.aperture` is fixed where it is written"))
        XCTAssertTrue(refusal(pair("move = { at = 0, focus = -5 }")).contains("`camera.move.focus` is -5.0: a focus is a distance"))
        XCTAssertTrue(refusal(pair("[camera.frame]\naperture = \"= -2\"")).contains("`camera.frame.aperture` gives -2.0"))
        XCTAssertTrue(refusal(pair("[camera.frame]\nfocus = \"= 0\"")).contains("`camera.frame.focus` gives 0.0"))
    }

    /// The largest difference in any channel of the pixels of `a` and `b` inside `box`, and how many of them differ.
    func compare(_ a: LookBitmap, _ b: LookBitmap, in box: (x: Range<Int>, y: Range<Int>)) -> (most: Int, differing: Int) {
        var most = 0, differing = 0
        for y in box.y {
            for x in box.x {
                let i = (y * a.width + x) * 4
                let d = (0 ..< 4).map { abs(Int(a.bytes[i + $0]) - Int(b.bytes[i + $0])) }.max()!
                most = max(most, d)
                if d > 2 { differing += 1 }
            }
        }
        return (most, differing)
    }

    func picture(_ text: String, at t: Double = 0) throws -> LookBitmap {
        try LookBitmap(try scene(text).image(at: t, scale: 1, ground: true))
    }

    func testWhatStandsAtTheFocusIsSharpAndWhatStandsBehindIsBlurred() throws {
        let sharp = try picture(pair())
        let left = (x: 150 ..< 390, y: 150 ..< 390), right = (x: 560 ..< 760, y: 170 ..< 370)
        // Focused on the near disc, the far one blurs and the near one does not change.
        let near = try picture(pair("aperture = 24"))
        XCTAssertLessThanOrEqual(compare(sharp, near, in: left).most, 2, "the disc at the focus is sharp")
        XCTAssertGreaterThan(compare(sharp, near, in: right).differing, 300, "the disc behind the focus is blurred")
        // Focused on the far one, the near one blurs, spreading over the ground about it, and the far one is sharp.
        let far = try picture(pair("aperture = 24\nfocus = \(1500 + 2000)"))
        XCTAssertLessThanOrEqual(compare(sharp, far, in: right).most, 2, "the disc at the focus is sharp")
        XCTAssertGreaterThan(compare(sharp, far, in: left).differing, 300, "the disc before the focus is blurred")
        // The near disc's blur spreads past its edge, 80 px from its middle at (270, 270).
        let i = (270 * far.width + 270 + 84) * 4, j = (270 * sharp.width + 270 + 84) * 4
        XCTAssertGreaterThan(Int(far.bytes[i]), Int(sharp.bytes[j]) + 20, "a blurred thing in front spreads over the ground beside it")
    }

    func testApertureZeroIsNoKey() throws {
        let plain = try scene(pair()).image(at: 0, scale: 1, ground: true)
        let zero = try scene(pair("aperture = 0\nfocus = 700")).image(at: 0, scale: 1, ground: true)
        XCTAssertEqual(plain.dataProvider?.data as Data?, zero.dataProvider?.data as Data?, "an aperture of 0 paints exactly as no aperture")
    }

    func testTheSurfaceIsBlurredAsThePictureIs() throws {
        let s = try scene(pair("aperture = 24\nfocus = 3500"))
        let image = try s.image(at: 0, scale: 1, ground: true)
        let surface = try XCTUnwrap(try s.surface(at: 0))
        let rgba = try XCTUnwrap(image.dataProvider?.data as Data?)
        surface.lock(options: .readOnly, seed: nil)
        defer { surface.unlock(options: .readOnly, seed: nil) }
        let bgra = surface.baseAddress.assumingMemoryBound(to: UInt8.self), row = surface.bytesPerRow
        var differing = 0
        for y in 0 ..< image.height {
            for x in 0 ..< image.width {
                let p = y * image.bytesPerRow + x * 4, q = y * row + x * 4
                if rgba[p] != bgra[q + 2] || rgba[p + 1] != bgra[q + 1] || rgba[p + 2] != bgra[q] || rgba[p + 3] != bgra[q + 3] { differing += 1 }
            }
        }
        XCTAssertEqual(differing, 0, "the Stage's surface is blurred about the focus as the picture is")
        // And it is blurred: the near disc's edge spreads.
        let sharp = try LookBitmap(try scene(pair()).image(at: 0, scale: 1, ground: true))
        XCTAssertGreaterThan(compare(sharp, try LookBitmap(image), in: (x: 150 ..< 390, y: 150 ..< 390)).differing, 300)
    }
}
