import CoreGraphics
import Foundation
@testable import LivenAppCore
import LivenKit
import Underling
import XCTest

/// `liven shots`: a reference's reading written into a folder, its strips, its cut times and its words, and no
/// treatment, with nothing of the user's overwritten.
final class ReferenceFolderTests: XCTestCase {
    private var folder: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("reference-folder-\(UUID().uuidString)")
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private static let dot: CGImage = {
        let ctx = CGContext(data: nil, width: 4, height: 3, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        return ctx.makeImage()!
    }()

    private static let movie = ReferenceReading.Reading(
        kind: .movie, duration: 4.6, width: 320, height: 180, cuts: [1.5, 3],
        shots: [.init(start: 0, end: 1.5, times: [0.375, 1.125], strip: dot),
                .init(start: 1.5, end: 3, times: [1.875, 2.625], strip: dot),
                .init(start: 3, end: 4.6, times: [3.4, 4.2], strip: dot)])

    private static let heard = ReferenceReading.Heard(
        words: [.init("Meet", 0.2, 0.5, heard: true), .init("Pip.", 0.6, 1.0, heard: true)],
        rate: 142.57, line: "2 words heard in ad.mov, spoken at about 143 words a minute", locale: "en-US")

    private func json(_ name: String) throws -> [String: Any] {
        try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: folder.appendingPathComponent(name))) as? [String: Any])
    }

    func testAMovieIsWrittenAsStripsCutsAndWords() throws {
        let lines = try ReferenceFolder.write(Self.movie, heard: Self.heard, reference: URL(fileURLWithPath: "/r/ad.mov"), to: folder)
        XCTAssertEqual(lines, [
            "wrote 3 strips, shots.json and words.json to \(folder.path): ad.mov, 4.6 s in 3 shots",
            "shot-1.png: 0 s to 1.5 s, 2 frames",
            "shot-2.png: 1.5 s to 3 s, 2 frames",
            "shot-3.png: 3 s to 4.6 s, 2 frames",
            "2 words heard in ad.mov, spoken at about 143 words a minute",
        ])
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted(),
                       ["shot-1.png", "shot-2.png", "shot-3.png", "shots.json", "words.json"], "no treatment is written")
        let shots = try json("shots.json")
        XCTAssertEqual(shots["cuts"] as? [Double], [1.5, 3])
        XCTAssertEqual(shots["duration"] as? Double, 4.6)
        XCTAssertEqual(shots["rate"] as? Double, 142.6)
        XCTAssertEqual(shots["kind"] as? String, "movie")
        let listed = try XCTUnwrap(shots["shots"] as? [[String: Any]])
        XCTAssertEqual(listed.map { $0["strip"] as? String }, ["shot-1.png", "shot-2.png", "shot-3.png"])
        XCTAssertEqual(listed[2]["start"] as? Double, 3)
        XCTAssertEqual(listed[2]["times"] as? [Double], [3.4, 4.2])
        let words = try Narration.load(folder.appendingPathComponent("words.json"))
        XCTAssertEqual(words.words.map(\.text), ["Meet", "Pip."])
        XCTAssertEqual(words.source, "ad.mov")
        XCTAssertNotNil(CGImageSourceCreateWithURL(folder.appendingPathComponent("shot-1.png") as CFURL, nil).flatMap { CGImageSourceCreateImageAtIndex($0, 0, nil) })
    }

    func testAPictureIsOneStripWithNoSpanAndNoWords() throws {
        let picture = ReferenceReading.Reading(kind: .image, duration: 0, width: 1600, height: 900, cuts: [],
                                               shots: [.init(start: 0, end: 0, times: [], strip: Self.dot)])
        let none = ReferenceReading.Heard(words: [], rate: nil, line: "board.png is a picture, so it has no spoken words")
        let lines = try ReferenceFolder.write(picture, heard: none, reference: URL(fileURLWithPath: "/r/board.png"), to: folder)
        XCTAssertEqual(lines.first, "wrote 1 strip and shots.json to \(folder.path): board.png, a picture, read as one shot")
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted(), ["shot-1.png", "shots.json"])
        let shots = try json("shots.json")
        XCTAssertNil(shots["cuts"])
        XCTAssertNil(shots["duration"])
        XCTAssertNil(shots["rate"])
        XCTAssertEqual((shots["shots"] as? [[String: Any]])?.first?.keys.sorted(), ["strip"])
    }

    /// A folder written before is cleared, so a shorter reading leaves no strip of the longer; one holding anything
    /// else is refused before anything is touched.
    func testAFolderIsWrittenAgainOnlyWhereItHoldsNothingElse() throws {
        try ReferenceFolder.write(Self.movie, heard: Self.heard, reference: URL(fileURLWithPath: "/r/ad.mov"), to: folder)
        let one = ReferenceReading.Reading(kind: .movie, duration: 2, width: 320, height: 180, cuts: [],
                                           shots: [.init(start: 0, end: 2, times: [1], strip: Self.dot)])
        let silent = ReferenceReading.Heard(words: [], rate: nil, line: "short.mov has no sound, so it has no spoken words")
        try ReferenceFolder.write(one, heard: silent, reference: URL(fileURLWithPath: "/r/short.mov"), to: folder)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted(), ["shot-1.png", "shots.json"])

        try "mine".write(to: folder.appendingPathComponent("notes.md"), atomically: true, encoding: .utf8)
        XCTAssertThrowsError(try ReferenceFolder.check(folder)) { error in
            XCTAssertTrue("\(error)".contains("holds `notes.md`"), "\(error)")
        }
        XCTAssertThrowsError(try ReferenceFolder.write(one, heard: silent, reference: URL(fileURLWithPath: "/r/short.mov"), to: folder))
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted(), ["notes.md", "shot-1.png", "shots.json"])

        let file = folder.appendingPathComponent("shots.json")
        XCTAssertThrowsError(try ReferenceFolder.check(file))
    }
}
