import Foundation
import LivenAppCore
import LivenKit
import XCTest

/// The inspector's Font section with no window: what a written `font` shows as, what choosing a family or a typeface
/// writes, what the size field and the case and align segments write.
final class FontFieldsTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var url: URL { package.appendingPathComponent("Examples/hello.toml") }
    let shape = SceneFile.Address([.key("shape"), .index(0)])

    func text(_ keys: String) -> String {
        "size = [600, 200]\nend = 2\n\n[[shape]]\nkind = \"text\"\ntext = \"Hi\"\nat = [300, 100]\n\(keys)\n"
    }

    func shown(_ font: String?) -> FontFields.Shown {
        FontFields.shown(font, in: FontFields.sections(nil), catalog: nil)
    }

    func testAWrittenFaceShowsAsItsFamilyAndTypeface() throws {
        let bold = shown("Helvetica-Bold")
        XCTAssertEqual(bold.family?.name, "Helvetica")
        XCTAssertEqual(bold.family?.place, .mac)
        XCTAssertFalse(bold.unplaced)
        let styles = bold.typefaces.map(\.style)
        XCTAssertEqual(bold.typeface.map { styles[$0] }, "Bold")
        // Lightest first, and an upright before the slanted face of its weight.
        let regular = try XCTUnwrap(styles.firstIndex(of: "Regular")), oblique = try XCTUnwrap(styles.firstIndex(of: "Oblique"))
        XCTAssertLessThan(regular, try XCTUnwrap(styles.firstIndex(of: "Bold")))
        XCTAssertEqual(oblique, regular + 1)
        if let light = styles.firstIndex(of: "Light") { XCTAssertLessThan(light, regular) }

        // A family's name is its regular face, as the engine reads it.
        let family = shown("Helvetica")
        XCTAssertEqual(family.family?.name, "Helvetica")
        XCTAssertEqual(family.typeface.map { family.typefaces[$0].style }, "Regular")
    }

    func testChoosingAFamilyWritesItsRegularFaceAndATypefaceItsName() throws {
        let helvetica = try XCTUnwrap(shown("Helvetica-Bold").family)
        XCTAssertEqual(FontFields.face(of: helvetica).name, "Helvetica")
        XCTAssertEqual(FontFields.face(of: helvetica).name, FontCatalog().face(named: "Helvetica")?.name)
        // The written name round-trips: what a family writes shows as that family.
        XCTAssertEqual(shown(FontFields.face(of: helvetica).name).family?.name, "Helvetica")
        // Every family offered writes a face the engine finds.
        for family in FontFields.sections(nil).flatMap(\.families).prefix(40) {
            XCTAssertNotNil(FontCatalog().face(named: FontFields.face(of: family).name), family.name)
        }
    }

    func testNoFontIsTheStylesFaceAndAnUnknownOneIsShownAsWritten() {
        let none = shown(nil)
        XCTAssertNil(none.family)
        XCTAssertNil(none.written)
        XCTAssertFalse(none.unplaced)
        XCTAssertEqual(none.typefaces.count, 0)
        XCTAssertNil(shown("  ").written)

        let lost = shown("NoSuchFace-Bold")
        XCTAssertNil(lost.family)
        XCTAssertEqual(lost.written, "NoSuchFace-Bold")
        XCTAssertTrue(lost.unplaced)
        XCTAssertEqual(lost.typefaces.count, 0)
        XCTAssertNil(lost.typeface)
        XCTAssertEqual(FontFields.styleFace, "Style's Face")
    }

    func testTheCaseSegmentsWriteTheirWordAndTheLitOneTakesItAway() {
        XCTAssertEqual(FontFields.caseLabels, ["AA", "aa", "Aa"])
        XCTAssertEqual(FontFields.caseSegment(nil), -1)
        XCTAssertEqual(FontFields.caseSegment("lower"), 1)
        XCTAssertEqual(FontFields.casePressed(0, now: nil), .word("upper"))
        XCTAssertEqual(FontFields.casePressed(2, now: "upper"), .word("title"))
        XCTAssertEqual(FontFields.casePressed(2, now: "title"), .remove)
        XCTAssertEqual(FontFields.casePressed(-1, now: "title"), .nothing)
    }

    func testTheAlignSegmentsReadLeftToRightWithCenterTheDefault() {
        XCTAssertEqual(FontFields.alignSegment(nil), 1)
        XCTAssertEqual(FontFields.alignSegment("right"), 2)
        XCTAssertEqual(FontFields.alignPressed(1, now: nil), .nothing)
        XCTAssertEqual(FontFields.alignPressed(0, now: nil), .word("left"))
        XCTAssertEqual(FontFields.alignPressed(1, now: "left"), .word("center"))
        XCTAssertEqual(FontFields.alignPressed(2, now: "right"), .nothing)
    }

    func testTheSizeFieldIsTheBoxsHeight() throws {
        let pair = text("size = [200, 60]")
        let layout = try XCTUnwrap(try loadDrawing(text: pair, at: url) as? Scene).layout(at: 1)
        var file = try SceneFile(text: pair)
        XCTAssertEqual(FontFields.size(of: shape, in: layout, file: file), 60)
        try FontFields.setSize(80, of: shape, in: layout).make(&file)
        XCTAssertTrue(file.text.contains("size = [200, 80]"), file.text)
        XCTAssertEqual(FontFields.setSize(80, of: shape, in: layout).name, "Resize")

        // A size of one number is a width the letters give a height to: the width is scaled to reach the height.
        let one = text("size = 200")
        let oneLayout = try XCTUnwrap(try loadDrawing(text: one, at: url) as? Scene).layout(at: 1)
        var oneFile = try SceneFile(text: one)
        let h = try XCTUnwrap(FontFields.size(of: shape, in: oneLayout, file: oneFile))
        XCTAssertGreaterThan(h, 0)
        try FontFields.setSize(h * 2, of: shape, in: oneLayout).make(&oneFile)
        XCTAssertTrue(oneFile.text.contains("size = 400"), oneFile.text)
    }
}
