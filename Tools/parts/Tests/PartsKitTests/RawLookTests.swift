import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import XCTest
@testable import PartsKit

/// The user's raw look comes first: as soon as the aim's stills are drawn, before any check must pass, `next` stops for
/// it and says what to show, every traced contour laid on each still, the curves set aside, the coordinates typed by
/// eye and what the check cannot hold; and it prints the user's last word back until the step ends.
final class RawLookTests: XCTestCase {
    func checkout(ledger: String, state: String, _ body: (Subject, CageGridMethod) throws -> Void) throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("raw-\(UUID().uuidString)").path
        let was = fm.currentDirectoryPath
        try fm.createDirectory(atPath: root + "/parts", withIntermediateDirectories: true)
        fm.changeCurrentDirectoryPath(root)
        defer {
            fm.changeCurrentDirectoryPath(was)
            try? fm.removeItem(atPath: root)
        }
        try "method cage-grid\nview front\n".write(toFile: "parts/knob.spec", atomically: true, encoding: .utf8)
        try "# Knob\n\n**Region:** none · **State:** \(state) · **Sits on:** nothing\n\n## Sent back\n\n<date>\n"
            .write(toFile: "parts/knob.md", atomically: true, encoding: .utf8)
        try ledger.write(toFile: "parts/knob.ledger", atomically: true, encoding: .utf8)
        let subject = try Subject(name: "knob")
        let method = CageGridMethod(subject: subject)
        try fm.createDirectory(atPath: method.folder, withIntermediateDirectories: true)
        try fm.createDirectory(atPath: method.stills, withIntermediateDirectories: true)
        try fm.createDirectory(atPath: subject.contours, withIntermediateDirectories: true)
        try body(subject, method)
    }

    /// An aim made and drawn, and nothing checked: two traced curves, one read and one set aside.
    func makeAim(_ method: CageGridMethod) throws {
        try "side\n0 0\n0.5 0\n1 0\n\nshadow\n0 1\n1 1\n".write(toFile: "\(method.contours)/front.txt", atomically: true, encoding: .utf8)
        try "tip front raw side\nunused front shadow a fold, no outline\n".write(toFile: method.contoursSpec, atomically: true, encoding: .utf8)
        try "row half ; 0 ; 3 | 1 ; 0 ; 3\nrow half ; 1 ; depth | tip ; 1 ; 0\n".write(toFile: method.cageSpec, atomically: true, encoding: .utf8)
        try "bingo = \"\"\"\nlet half = item(tip, 0)[0] * 2\n\"\"\"\n".write(toFile: method.member, atomically: true, encoding: .utf8)
        try "ground #000000\nview front 10 10 20 20\n".write(toFile: method.viewsSpec, atomically: true, encoding: .utf8)
        try "size = [40, 40]\n".write(toFile: method.movie("front"), atomically: true, encoding: .utf8)
        let past = Date(timeIntervalSinceNow: -3600)
        for path in [method.member, method.movie("front")] {
            try FileManager.default.setAttributes([.modificationDate: past], ofItemAtPath: path)
        }
        try blank(40, to: method.still("front"))
    }

    func blank(_ side: Int, to path: String) throws {
        let context = try XCTUnwrap(CGContext(
            data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(red: 0, green: 0, blue: 0, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: side, height: side))
        let destination = try XCTUnwrap(CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, try XCTUnwrap(context.makeImage()), nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
    }

    func testTheRawLookStopsBeforeAnyCheckMustPass() throws {
        try checkout(ledger: "a state Measure -> Visualize\n", state: "Visualize") { subject, method in
            try makeAim(method)
            XCTAssertNil(method.nextRung(), "the aim is made and drawn")
            XCTAssertFalse(subject.checkStands(), "and no check has passed")
            method.drawOverlays()
            let next = try Gate.next(subject: subject).joined(separator: "\n")
            XCTAssertTrue(next.contains("STOP for the user's raw look"), next)
            XCTAssertFalse(next.contains("parts check"), "the check is not asked for before the user has looked: \(next)")
            XCTAssertTrue(next.contains(method.overlay("front")), next)
            XCTAssertTrue(next.contains("front shadow (a fold, no outline)"), next)
            XCTAssertTrue(next.contains("9 of the cage's 12 read no contour list, 8 of them plain numbers"), next)
            for line in method.cannotCheck { XCTAssertTrue(next.contains(line), line) }
        }
    }

    func testTheOverlayLaysEveryTracedCurveOnTheStill() throws {
        try checkout(ledger: "", state: "Gather") { _, method in
            try makeAim(method)
            XCTAssertEqual(method.drawOverlays(), [])
            let picture = try XCTUnwrap(Picture(path: method.overlay("front")))
            func color(_ x: Int, _ y: Int) -> [UInt8] {
                let at = (y * picture.width + x) * 4
                return Array(picture.bytes[at..<(at + 3)])
            }
            XCTAssertEqual(color(20, 10), [255, 235, 0], "a curve read, at origin 10 10 and unit 20: (0.5, 0) falls at (20, 10)")
            XCTAssertEqual(color(30, 30), [230, 40, 40], "a curve set aside, (1, 1) at (30, 30)")
            XCTAssertEqual(color(2, 38), [0, 0, 0])
        }
    }

    func testAViewThatCannotBePlacedIsSaidAndNotDrawn() throws {
        try checkout(ledger: "", state: "Gather") { _, method in
            try makeAim(method)
            try "ground #000000\n".write(toFile: method.viewsSpec, atomically: true, encoding: .utf8)
            XCTAssertTrue(method.drawOverlays().first?.contains("no `view front …` line") ?? false)
            XCTAssertTrue(method.rawShowing().contains { $0.contains("no overlay") })
        }
    }

    func testNextPrintsTheUsersLastWordUntilTheStepEnds() throws {
        let entered = "a state Measure -> Visualize\nb word raw the wings sit low\nc look raw x y the wings sit low\n"
        try checkout(ledger: entered, state: "Visualize") { subject, _ in
            XCTAssertTrue(try Gate.next(subject: subject).contains("The user's last word in this step, raw, b: the wings sit low"))
        }
        let waiting = entered + "d state Visualize -> Visualize, for the user\n"
        try checkout(ledger: waiting, state: "Visualize, for the user") { subject, _ in
            XCTAssertTrue(try Gate.next(subject: subject).contains { $0.contains("the wings sit low") }, "still the step's")
        }
        let sentBack = waiting + "e word faults the tip is blunt\nf state Visualize, for the user -> Visualize\n"
        try checkout(ledger: sentBack, state: "Visualize") { subject, _ in
            XCTAssertTrue(try Gate.next(subject: subject).contains("The user's last word in this step, faults, e: the tip is blunt"))
        }
        let ended = sentBack + "g state Visualize -> Visualize, for the user\nh word approved\ni state Visualize, for the user -> Design\n"
        try checkout(ledger: ended, state: "Design") { subject, _ in
            XCTAssertFalse(try Gate.next(subject: subject).contains { $0.contains("last word") }, "the approval ended Visualize")
        }
    }
}
