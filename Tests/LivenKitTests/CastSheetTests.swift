import XCTest
@testable import LivenKit

/// The cast sheet: which members it draws, in what order, where each stands, and that it draws them.
final class CastSheetTests: XCTestCase {
    private func cast(_ look: String) throws -> (look: String, cast: StyleCast) {
        (look, StyleCast(style: try Style.load(name: look, dir: nil, overrides: [:])))
    }

    func testAllRunsByCategoryInTheListingsOrderThenByName() throws {
        let all = try CastSheet.select(.all, casts: [try cast("default")])
        let category: (String) throws -> String = { name in
            try XCTUnwrap(CastMemberFile(contentsOf: XCTUnwrap(StyleCast.fallback.file(named: name))).category)
        }
        let ranks = try all.map { try CastSheet.categories.firstIndex(of: category($0)) ?? CastSheet.categories.count }
        XCTAssertEqual(ranks, ranks.sorted(), "members run by category in the listing's order")
        for (a, b) in zip(all, all.dropFirst()) where try category(a) == category(b) {
            XCTAssertLessThan(a, b, "by name within a category")
        }
        XCTAssertEqual(Set(all), Set(StyleCast.fallback.names))
    }

    func testACategoryIsItsMembersAlone() throws {
        let animals = try CastSheet.select(.category("Animals"), casts: [try cast("tooled")])
        XCTAssertFalse(animals.isEmpty)
        XCTAssertEqual(animals, animals.sorted())
        for name in animals {
            XCTAssertEqual(try CastMemberFile(contentsOf: XCTUnwrap(StyleCast.fallback.file(named: name))).category, "animals")
        }
        XCTAssertThrowsError(try CastSheet.select(.category("spaceships"), casts: [try cast("default")])) { error in
            XCTAssertTrue("\(error)".contains("`animals`"), "the refusal lists the categories: \(error)")
        }
    }

    func testNamesAreKeptInTheirOrderAndEachMustBeInEveryCast() throws {
        XCTAssertEqual(try CastSheet.select(.names(["horse", "cat"]), casts: [try cast("default"), try cast("neomod")]), ["horse", "cat"])
        XCTAssertThrowsError(try CastSheet.select(.names(["horse", "my-unicorn"]), casts: [try cast("default")])) { error in
            XCTAssertTrue("\(error)".contains("`my-unicorn`"), "\(error)")
        }
    }

    func testOneLookRunsAsAGridOfCells() {
        let layout = CastSheet.Layout(members: 10, cells: 1, columns: 4, cell: 100)
        XCTAssertEqual(layout.rows, 3)
        let first = layout.cell(member: 0, column: 0), fifth = layout.cell(member: 4, column: 0), second = layout.cell(member: 1, column: 0)
        XCTAssertEqual(fifth.minX, first.minX, "the fifth starts the second row")
        XCTAssertEqual(fifth.minY, first.maxY + CGFloat(layout.band + layout.gutter))
        XCTAssertEqual(second.minX, first.maxX + CGFloat(layout.gutter))
        XCTAssertEqual(first.minY, CGFloat(layout.head + layout.gutter), "no row of looks' names over one look")
        let last = layout.band(member: 9, column: 0)
        XCTAssertLessThanOrEqual(last.maxY, CGFloat(layout.height))
        XCTAssertLessThanOrEqual(layout.cell(member: 3, column: 0).maxX, CGFloat(layout.width))
    }

    func testSeveralLooksStandAMembersCellsSideBySide() {
        let layout = CastSheet.Layout(members: 5, cells: 3, columns: 2, cell: 100)
        XCTAssertEqual(layout.rows, 3)
        let a = layout.cell(member: 0, column: 0), b = layout.cell(member: 0, column: 1), c = layout.cell(member: 0, column: 2)
        XCTAssertEqual(b.minY, a.minY)
        XCTAssertEqual(c.minY, a.minY)
        XCTAssertEqual(b.minX, a.maxX + CGFloat(layout.gutter))
        XCTAssertEqual(layout.cell(member: 1, column: 0).minX, c.maxX + CGFloat(layout.slotGap), "the next member's slot starts after a wider gap")
        XCTAssertEqual(a.minY, CGFloat(layout.head + layout.columnBand + layout.gutter), "a row of the looks' names over the cells")
        XCTAssertLessThanOrEqual(layout.cell(member: 1, column: 2).maxX, CGFloat(layout.width))
        XCTAssertLessThanOrEqual(layout.band(member: 4, column: 2).maxY, CGFloat(layout.height))
    }

    func testTheSheetDrawsEachMemberOnItsStylesGround() throws {
        let sheet = try CastSheet(looks: ["default", "neomod"], members: .names(["horse", "sprout"]), size: 80)
        XCTAssertEqual(sheet.layout.columns, 2)
        let drawn = try sheet.image()
        XCTAssertEqual(drawn.failures, [])
        XCTAssertEqual(drawn.image.width, sheet.layout.width)
        XCTAssertEqual(drawn.image.height, sheet.layout.height)

        let data = try XCTUnwrap(drawn.image.dataProvider?.data) as Data
        let row = drawn.image.bytesPerRow
        func pixel(_ x: Int, _ y: Int) -> String {
            let i = y * row + x * 4
            return String(format: "#%02x%02x%02x", data[i], data[i + 1], data[i + 2])
        }
        for (k, look) in sheet.looks.enumerated() {
            let box = sheet.layout.cell(member: 0, column: k)
            XCTAssertEqual(pixel(Int(box.minX) + 2, Int(box.minY) + 2), look.ground.color.lowercased(), "a cell's corner is its style's ground")
            let inks = Set((Int(box.minY)..<Int(box.maxY)).map { pixel(Int(box.midX), $0) })
            XCTAssertGreaterThan(inks.count, 2, "the member is drawn in the cell of `\(look.name)`")
        }
    }

    /// The pixels of `name` drawn as a use `height` px tall from `text`, its own file's or a forced one.
    private func pixels(_ name: String, _ text: String?, at height: Double) throws -> Data {
        let file = try XCTUnwrap(StyleCast.fallback.file(named: name))
        let drawing = try loadDrawing(castMember: file, text: text, style: "default", size: height)
        return try XCTUnwrap(try drawing.image(at: 0, scale: 2, ground: false).dataProvider?.data) as Data
    }

    func testEachSizesCellDrawsTheFormItClaims() throws {
        let file = try XCTUnwrap(StyleCast.fallback.file(named: "browser"))
        let text = try String(contentsOf: file, encoding: .utf8)
        func forced(_ form: String, _ height: Double) throws -> String? { try CastSheet.forced(text, form: form, at: height, name: "browser") }
        // The small form is what a use at 48 draws, and the mark what one at 24 draws: forcing them changes nothing.
        XCTAssertEqual(try pixels("browser", forced("small", 48), at: 48), try pixels("browser", nil, at: 48))
        XCTAssertEqual(try pixels("browser", forced("mark", 24), at: 24), try pixels("browser", nil, at: 24))
        // The full form at 48 and the small form at 24 are not what those heights choose, and are drawn all the same.
        XCTAssertNotEqual(try pixels("browser", forced("full", 48), at: 48), try pixels("browser", nil, at: 48))
        XCTAssertNotEqual(try pixels("browser", forced("small", 24), at: 24), try pixels("browser", nil, at: 24))
        // The full form forced is the full form: no smaller form is taken by a use of any height.
        let forms = try CastMemberFile(name: "browser", text: XCTUnwrap(forced("full", 48))).forms
        XCTAssertFalse(forms.isEmpty)
        XCTAssertTrue(forms.allSatisfy { $0.under < 1 })
    }

    func testAFormAMemberLacksIsAnEmptyCell() throws {
        let plain = """
        height = 120

        [[shape]]
        kind = "rect"
        at = [0, 0]
        size = [100, 120]
        """
        XCTAssertNil(try CastSheet.forced(plain, form: "small", at: 48, name: "plain"))
        XCTAssertEqual(try CastSheet.forced(plain, form: "full", at: 48, name: "plain"), plain)
        let sheet = try CastSheet(looks: ["default"], members: .names(["horse"]), view: .sizes)
        XCTAssertEqual(sheet.columns.map { $0.size?.title }, ["full at 48", "small at 48", "small at 24", "mark at 24"])
        XCTAssertEqual(try sheet.image().failures, [])
    }

    func testTheSheetRefusesWhatItCannotDraw() {
        XCTAssertThrowsError(try CastSheet(looks: [], members: .all))
        XCTAssertThrowsError(try CastSheet(looks: ["default"], members: .all, size: 4))
        XCTAssertThrowsError(try CastSheet(looks: ["default"], members: .all, columns: 0))
        XCTAssertThrowsError(try CastSheet(looks: ["no-such-style"], members: .all))
    }
}
