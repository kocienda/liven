import CoreGraphics
import LivenAppCore
import XCTest

final class StageZoomTests: XCTestCase {
    func testTitlesAreWholeWhereWhole() {
        XCTAssertEqual(StageZoom.title(12.5), "12.5%")
        XCTAssertEqual(StageZoom.title(100), "100%")
        XCTAssertEqual(StageZoom.title(78.04), "78%")
    }

    func testFitPlacesAsTheStageAlwaysDid() {
        // A tall scene in a wide Stage: as tall as the Stage, centered across it.
        let placed = StageZoom.place(scene: CGSize(width: 1080, height: 1920), in: CGSize(width: 1000, height: 600),
                                     scale: StageZoom.fitting(scene: CGSize(width: 1080, height: 1920), in: CGSize(width: 1000, height: 600)),
                                     center: nil)
        XCTAssertEqual(placed.frame, CGRect(x: 331, y: 0, width: 338, height: 600))
    }

    func testZoomedPastTheStageHoldsTheFrameOverIt() {
        let scene = CGSize(width: 1000, height: 1000), stage = CGSize(width: 400, height: 300)
        // At the middle: the scene's middle at the Stage's.
        let middle = StageZoom.place(scene: scene, in: stage, scale: 1, center: nil)
        XCTAssertEqual(middle.frame, CGRect(x: -300, y: -350, width: 1000, height: 1000))
        // Past the top left corner: held at it, the frame's corner at the Stage's.
        let corner = StageZoom.place(scene: scene, in: stage, scale: 1, center: CGPoint(x: -50, y: -50))
        XCTAssertEqual(corner.frame.minX, 0)
        XCTAssertEqual(corner.frame.maxY, 300)
        XCTAssertEqual(corner.center, CGPoint(x: 200, y: 150))
    }

    func testASideTheFrameDoesNotOverflowStaysCentered() {
        let placed = StageZoom.place(scene: CGSize(width: 100, height: 1000), in: CGSize(width: 400, height: 300),
                                     scale: 1, center: CGPoint(x: 0, y: 500))
        XCTAssertEqual(placed.frame.minX, 150)
        XCTAssertEqual(placed.frame.minY, -350)
    }

    func testStepsGoLevelByLevel() {
        XCTAssertEqual(StageZoom.zoomedIn(from: 0.78), .percent(100))
        XCTAssertEqual(StageZoom.zoomedIn(from: 1), .percent(150))
        XCTAssertEqual(StageZoom.zoomedIn(from: 6), .percent(600))
        XCTAssertEqual(StageZoom.zoomedOut(from: 0.78), .percent(50))
        XCTAssertEqual(StageZoom.zoomedOut(from: 0.5), .percent(25))
        XCTAssertEqual(StageZoom.zoomedOut(from: 0.125), .percent(12.5))
    }

    func testAPinchIsHeldBetweenTheLeastAndTheMost() {
        XCTAssertEqual(StageZoom.pinched(from: 1, by: 0.5), .percent(150))
        XCTAssertEqual(StageZoom.pinched(from: 5.9, by: 1), .percent(600))
        XCTAssertEqual(StageZoom.pinched(from: 0.13, by: -0.5), .percent(12.5))
    }
}
