import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import XCTest
@testable import PartsKit

/// The tool draws and tiles every sheet from what the subject's spec declares, and keeps the paired sheets' order.
final class SheetsTests: XCTestCase {
    func inSandbox(_ body: (String) throws -> Void) throws {
        let fm = FileManager.default
        let root = (fm.temporaryDirectory.appendingPathComponent("sheets-\(UUID().uuidString)").path as NSString).standardizingPath
        let was = fm.currentDirectoryPath
        try fm.createDirectory(atPath: root + "/parts", withIntermediateDirectories: true)
        fm.changeCurrentDirectoryPath(root)
        defer {
            fm.changeCurrentDirectoryPath(was)
            try? fm.removeItem(atPath: root)
        }
        try body(root)
    }

    /// A plain picture of one gray, `width` by `height`.
    func picture(_ path: String, width: Int, height: Int, gray: CGFloat) throws {
        let context = try XCTUnwrap(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(CGColor(gray: gray, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let folder = (path as NSString).deletingLastPathComponent
        if !folder.isEmpty { try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true) }
        let destination = try XCTUnwrap(CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, try XCTUnwrap(context.makeImage()), nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
    }

    func size(_ path: String) -> (Int, Int)? {
        guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        return (image.width, image.height)
    }

    func testTheSpecFramesTheModelAndNamesItsSwitches() throws {
        let knob = try Subject(name: "knob", spec: """
            model reels/props/skull.toml
            switch muscles 2
            switch nose_skin 1
            skin nose_skin
            view front turn 0 0 0 size 3200 at 500 130
            view profile
            """)
        XCTAssertEqual(knob.views, ["front", "profile"])
        XCTAssertEqual(knob.framings["front"]?.turn, [0, 0, 0])
        XCTAssertEqual(knob.framings["front"]?.size, 3200)
        XCTAssertNil(knob.framings["profile"], "a view may be declared before it is framed")
        let movie = try Sheets(subject: knob).movie(view: "front", skinOff: true)
        XCTAssertTrue(movie.contains("cast-member = \"skull\""))
        XCTAssertTrue(movie.contains("at = [500, 130]"))
        XCTAssertTrue(movie.contains("with = { muscles = 2, nose_skin = 0 }"), movie)
        XCTAssertTrue(try Sheets(subject: knob).movie(view: "front", skinOff: false).contains("nose_skin = 1"))
        XCTAssertThrowsError(try Sheets(subject: knob).movie(view: "profile", skinOff: false), "an unframed view is not drawn")
    }

    func testABadSpecLineIsRefusedWithItsPlace() {
        for spec in [
            "view front turn 0 0 size 3200 at 1 2",
            "view front turn 0 0 0 size 3200",
            "view front size 0 turn 0 0 0 at 1 2",
            "model skull",
            "switch muscles",
            "switch muscles on",
            "switch a 1\nswitch a 2",
            "skin nose_skin",
            "model a.toml\nmodel b.toml",
        ] {
            XCTAssertThrowsError(try Subject(name: "knob", spec: spec), spec)
        }
    }

    func testTheSheetIsARowAViewOfCellsOneSize() throws {
        try inSandbox { _ in
            try picture("a.png", width: 300, height: 100, gray: 0.5)
            try picture("b.png", width: 100, height: 400, gray: 0.8)
            try Tiling.write([.init(label: "front", cells: ["a.png", "b.png"]), .init(label: "profile", cells: ["b.png"])], to: "out/sheet.png")
            let (w, h) = try XCTUnwrap(size("out/sheet.png"))
            XCTAssertEqual(w, 2 * Tiling.cell)
            XCTAssertEqual(h, 2 * (Tiling.cell + Tiling.band))
            XCTAssertThrowsError(try Tiling.write([.init(label: "front", cells: ["missing.png"])], to: "out/x.png"))
        }
    }

    func testAPhotographMissingForAViewStopsTheJudgeSheet() throws {
        try inSandbox { _ in
            let knob = try Subject(name: "knob", spec: "view front\nview profile")
            try picture("scratch/knob/pairs/front.jpg", width: 10, height: 10, gray: 0.5)
            XCTAssertNoThrow(try Sheets(subject: knob).photograph("front"))
            XCTAssertThrowsError(try Sheets(subject: knob).photograph("profile"))
        }
    }

    func testThePairedSheetsKeepTheirOrderInTheLedger() throws {
        try inSandbox { _ in
            let knob = try Subject(name: "knob", spec: "view front")
            let sheets = Sheets(subject: knob)
            XCTAssertThrowsError(try sheets.pair(before: "p1", after: "p2", date: "d"), "no judge sheets yet")
            try picture("scratch/knob/out/p1/judge.png", width: 20, height: 10, gray: 0.2)
            try picture("scratch/knob/out/p2/judge.png", width: 10, height: 20, gray: 0.9)
            let (a, b) = try sheets.pair(before: "p1", after: "p2", date: "d", afterFirst: true)
            XCTAssertEqual(size(a).map { [$0.0, $0.1] }, [10, 20], "a is the sheet after the pass")
            XCTAssertEqual(size(b).map { [$0.0, $0.1] }, [20, 10])
            XCTAssertEqual(Ledger(subject: knob).lines("pair").last?.rest, "p2 p1 a=after")
            _ = try sheets.pair(before: "p1", after: "p2", date: "e", afterFirst: false)
            XCTAssertEqual(size(a).map { [$0.0, $0.1] }, [20, 10])
            XCTAssertEqual(Ledger(subject: knob).lines("pair").last?.rest, "p2 p1 a=before")
        }
    }

    func testAPassIsNotTheAim() throws {
        try inSandbox { _ in
            let knob = try Subject(name: "knob", spec: "view front")
            XCTAssertThrowsError(try Sheets(subject: knob).pass("aim"))
            XCTAssertThrowsError(try Sheets(subject: knob).pass("p 1"))
        }
    }
}
