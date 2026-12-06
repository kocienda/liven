@testable import LivenEngine
import XCTest

final class LayerAtlasTests: XCTestCase {
    func testTheAtlasFillsShelvesAndGivesALargeLayerAPageOfItsOwn() {
        var atlas = LayerAtlas(side: 100)
        // Along a shelf, a pixel between two.
        XCTAssertEqual(atlas.place(width: 40, height: 20), LayerAtlas.Place(page: 0, x: 0, y: 0))
        XCTAssertEqual(atlas.place(width: 40, height: 30), LayerAtlas.Place(page: 0, x: 41, y: 0))
        // What does not fit starts the next shelf, under the tallest of the last.
        XCTAssertEqual(atlas.place(width: 40, height: 10), LayerAtlas.Place(page: 0, x: 0, y: 31))
        XCTAssertEqual(atlas.pages[0].width, 81)
        XCTAssertEqual(atlas.pages[0].height, 41)
        // Larger than a page: alone, and the page being filled is filled still.
        XCTAssertEqual(atlas.place(width: 150, height: 20), LayerAtlas.Place(page: 1, x: 0, y: 0))
        XCTAssertTrue(atlas.pages[1].own)
        XCTAssertEqual(atlas.pages[1].width, 150)
        XCTAssertEqual(atlas.place(width: 10, height: 10), LayerAtlas.Place(page: 0, x: 41, y: 31))
        // No room left down the page: a new one.
        XCTAssertEqual(atlas.place(width: 100, height: 60), LayerAtlas.Place(page: 2, x: 0, y: 0))
        XCTAssertEqual(atlas.place(width: 100, height: 100), LayerAtlas.Place(page: 3, x: 0, y: 0))
        XCTAssertEqual(atlas.pages.count, 4)
    }
}
