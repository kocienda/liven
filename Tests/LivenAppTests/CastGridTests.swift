import LivenAppCore
import XCTest

/// The Cast grid's layout: the kept thumbnail size, the cells a row holds and their width, and when a cell shows its
/// note.
final class CastGridTests: XCTestCase {
    func testARowHoldsAsManyCellsAsFitAndEndsAtTheRightMargin() {
        // A 400 pt panel with 12 pt margins has 376 pt of room: three 112 pt cells 8 pt apart take 352, a fourth
        // does not fit, and the three stretch to 120.
        XCTAssertEqual(CastGrid.row(width: 400, thumbnail: 112, margin: 12, gap: 8), CastGrid.Row(columns: 3, cell: 120))
        // At every width the sidebar is dragged through and every size, the row fits and ends within a point per
        // cell of the right margin, and no further cell of the size asked would fit.
        for width in stride(from: 260.0, through: 640, by: 7) {
            for size in stride(from: 64.0, through: 192, by: 8) {
                let row = CastGrid.row(width: width, thumbnail: size, margin: 12, gap: 8)
                let room = width - 24
                let taken = Double(row.columns) * row.cell + Double(row.columns - 1) * 8
                XCTAssertLessThanOrEqual(taken, room, "\(width) at \(size)")
                XCTAssertGreaterThan(taken, room - Double(row.columns), "\(width) at \(size)")
                XCTAssertGreaterThanOrEqual(row.cell, size, "\(width) at \(size)")
                XCTAssertGreaterThan(Double(row.columns + 1) * size + Double(row.columns) * 8, room, "\(width) at \(size)")
            }
        }
    }

    func testAPanelNarrowerThanOneCellHoldsOne() {
        XCTAssertEqual(CastGrid.row(width: 150, thumbnail: 192, margin: 12, gap: 8), CastGrid.Row(columns: 1, cell: 126))
        XCTAssertEqual(CastGrid.row(width: 0, thumbnail: 112, margin: 12, gap: 8).columns, 1)
    }

    func testAPictureIsEightToFive() {
        XCTAssertEqual(CastGrid.pictureHeight(cell: 96), 60)
        XCTAssertEqual(CastGrid.pictureHeight(cell: 120), 75)
    }

    func testTheThumbnailSizeIsKeptAndHeldToItsRange() throws {
        let name = "liven-cast-grid-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        XCTAssertEqual(CastGrid.thumbnail(in: defaults), 112)
        CastGrid.setThumbnail(150, in: defaults)
        XCTAssertEqual(CastGrid.thumbnail(in: defaults), 150)
        CastGrid.setThumbnail(20, in: defaults)
        XCTAssertEqual(CastGrid.thumbnail(in: defaults), 64)
        CastGrid.setThumbnail(900, in: defaults)
        XCTAssertEqual(CastGrid.thumbnail(in: defaults), 192)
        // A value written from elsewhere is held as it is read.
        defaults.set(5.0, forKey: "CastThumbnail")
        XCTAssertEqual(CastGrid.thumbnail(in: defaults), 64)
    }

    func testACellShowsItsNoteFromEightyEightPoints() {
        XCTAssertFalse(CastGrid.showsNote(thumbnail: 64))
        XCTAssertFalse(CastGrid.showsNote(thumbnail: 87))
        XCTAssertTrue(CastGrid.showsNote(thumbnail: 88))
        XCTAssertTrue(CastGrid.showsNote(thumbnail: 192))
    }
}
