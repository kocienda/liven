import AppKit
import Foundation
@testable import LivenAppCore
import XCTest

/// The set an import is given, resolved before anything lands: a folder is its files, one take and one script are
/// kept, and the scripts written in other formats are read for their text.
final class ImportSetTests: XCTestCase {
    private var folder: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("import-set-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    @discardableResult
    private func write(_ path: String, _ text: String = "x") throws -> URL {
        let url = folder.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    // MARK: The set

    /// A folder is its files to any depth, sorted, less hidden files and those Liven writes; a file is kept as given.
    func testAFolderIsItsFilesLessHiddenOnesAndLivensOwn() throws {
        let shoot = folder.appendingPathComponent("shoot")
        try write("shoot/talk.md")
        try write("shoot/sound/take 2.wav")
        try write("shoot/sound/take 10.wav")
        try write("shoot/.DS_Store")
        try write("shoot/.hidden/secret.txt")
        try write("shoot/ad.liven")
        try write("shoot/ad.words.json")
        try write("shoot/props/lamp.toml")
        try write("shoot/ad.script.md")
        let loose = try write("loose.png")
        let root = folder.resolvingSymlinksInPath().path + "/"
        let names = ImportSet.expand([shoot, loose]).map { $0.resolvingSymlinksInPath().path.replacingOccurrences(of: root, with: "") }
        XCTAssertEqual(names, ["shoot/sound/take 2.wav", "shoot/sound/take 10.wav", "shoot/talk.md", "loose.png"])
    }

    private func file(_ name: String, _ kind: Importing.Kind, _ length: Double = 0, video: Bool = false) -> ImportSet.File {
        ImportSet.File(url: folder.appendingPathComponent(name), kind: kind, length: length, video: video)
    }

    /// Of two takes a sound file is kept over a video, and of two of a kind the longer; of two scripts the longer. The
    /// rest of the set is kept as it was given, and the report names what was left out and why.
    func testOneTakeAndOneScriptAreKeptAndTheRestNamed() {
        let set = ImportSet.resolve([
            file("long.mov", .take, 900, video: true), file("a.wav", .take, 20), file("b.m4a", .take, 40),
            file("board.png", .picture), file("short.md", .script, 10), file("long.txt", .script, 300),
        ])
        XCTAssertEqual(set.files.map(\.url.lastPathComponent), ["b.m4a", "board.png", "long.txt"])
        XCTAssertEqual(ImportSet.report(set.leftOut),
                       "Left out `long.mov`: `b.m4a` is the take, since a sound file is kept over a video. "
                       + "Left out `a.wav`: `b.m4a` is the take, since it is the longer. "
                       + "Left out `short.md`: `long.txt` is the script, since it is the longer.")
        let videos = ImportSet.resolve([file("a.mov", .take, 300, video: true), file("b.mov", .take, 900, video: true)])
        XCTAssertEqual(videos.files.map(\.url.lastPathComponent), ["b.mov"])
        let one = ImportSet.resolve([file("a.wav", .take, 20), file("talk.md", .script, 5)])
        XCTAssertEqual(one.files.count, 2)
        XCTAssertTrue(one.leftOut.isEmpty)
    }

    /// A file that is none of the kinds is named with what Liven does import.
    func testAFileOfNoKindIsNamedWithWhatLivenImports() {
        XCTAssertEqual(Importing.refused(names: ["data.bin"]),
                       "`data.bin` is not something Liven imports. Liven imports a script (text, markdown, RTF, Word, PDF, SRT or VTT), a take, a picture, a video, a Tug transcript, an SVG drawing or a font.")
        XCTAssertTrue(Importing.refused(names: ["a.bin", "b.zip"]).hasPrefix("`a.bin` and `b.zip` are not things Liven imports."))
    }

    // MARK: Scripts in other formats

    func testRTFWordAndCaptionFilesAreScripts() async throws {
        let rich = NSAttributedString(string: "We met.\nIt rained all day.\n\nThen the sun came out.")
        let rtf = folder.appendingPathComponent("talk.rtf")
        try rich.data(from: NSRange(location: 0, length: rich.length), documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf]).write(to: rtf)
        let docx = folder.appendingPathComponent("talk.docx")
        try rich.data(from: NSRange(location: 0, length: rich.length), documentAttributes: [.documentType: NSAttributedString.DocumentType.officeOpenXML]).write(to: docx)
        for url in [rtf, docx] {
            XCTAssertEqual(try ScriptFormats.text(of: url), "We met.\n\nIt rained all day.\n\nThen the sun came out.\n", url.lastPathComponent)
            let sorted = await Importing.file(of: url)
            XCTAssertEqual(sorted.kind, .script, url.lastPathComponent)
        }
        let srt = try write("talk.srt", "1\n00:00:00,000 --> 00:00:01,000\nhi\n")
        let vtt = try write("talk.vtt", "WEBVTT\n\n00:00.000 --> 00:01.000\nhi\n")
        for url in [srt, vtt] {
            let sorted = await Importing.file(of: url)
            XCTAssertEqual(sorted.kind, .script, url.lastPathComponent)
            XCTAssertEqual(sorted.length, 3)
        }
        let broken = try write("broken.pdf", "not a pdf")
        let kind = await Importing.kind(of: broken)
        XCTAssertEqual(kind, .other)
    }

    /// A caption file's lines with their index, timings, header, notes, tags and speaker dashes dropped, set as
    /// paragraphs at a pause after a sentence.
    func testACaptionFileIsItsLinesWithTheTimingsDropped() {
        let srt = """
        1
        00:00:01,000 --> 00:00:02,500
        <i>We met</i> at the
        station.

        2
        00:00:02,600 --> 00:00:04,000
        - It rained &amp; rained.

        3
        00:00:06,000 --> 00:00:07,000
        {\\an8}Then the sun came out.

        """
        XCTAssertEqual(ScriptFormats.captionText(srt), "We met at the station. It rained & rained.\n\nThen the sun came out.\n")
        let vtt = """
        WEBVTT
        Kind: captions

        NOTE made by hand

        intro
        00:01.000 --> 00:02.000 align:start
        <v Ken>Hello there.</v>

        """
        XCTAssertEqual(ScriptFormats.captionText(vtt), "Hello there.\n")
    }

    /// A PDF's lines joined into paragraphs, broken at a blank line, a page's end or a short line ending a sentence.
    func testAPDFsLinesAreJoinedIntoParagraphs() {
        let page = "We met at the station on the first day of the\nrain, and it was a well-\nknown place.\nIt rained.\n\nThen the sun came out."
        XCTAssertEqual(ScriptFormats.pdfText([page, "The end."]),
                       "We met at the station on the first day of the rain, and it was a well-known place.\n\nIt rained.\n\nThen the sun came out.\n\nThe end.\n")
    }
}
