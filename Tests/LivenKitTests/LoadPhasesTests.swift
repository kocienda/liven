import XCTest
@testable import LivenKit

/// A load's phases, timed where a `LoadPhases` is installed and nowhere else, and the line `liven timing --load`
/// prints of them.
final class LoadPhasesTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    func testALoadMarksItsFourPhasesInOrder() throws {
        let phases = LoadPhases()
        _ = try LoadPhases.during(phases) {
            try loadDrawing(scene: package.appendingPathComponent("Examples/hello.toml"))
        }
        XCTAssertEqual(phases.phases.map(\.name), ["expand", "build", "sweep", "rest"])
        for phase in phases.phases {
            XCTAssertGreaterThanOrEqual(phase.wall, 0, phase.name)
            XCTAssertGreaterThanOrEqual(phase.processor, 0, phase.name)
        }
    }

    func testNothingIsInstalledOutsideDuring() throws {
        XCTAssertNil(LoadPhases.current)
        let phases = LoadPhases()
        LoadPhases.during(phases) { XCTAssertTrue(LoadPhases.current === phases) }
        XCTAssertNil(LoadPhases.current)
        // A load with none installed marks nothing anywhere.
        _ = try loadDrawing(scene: package.appendingPathComponent("Examples/hello.toml"))
        XCTAssertEqual(phases.phases, [])
    }

    func testAPhaseMarkedAgainIsAddedTo() {
        let phases = LoadPhases()
        phases.mark("expand")
        phases.mark("build")
        phases.mark("expand")
        XCTAssertEqual(phases.phases.map(\.name), ["expand", "build"])
    }

    func testThePhasesLine() {
        let line = LoadReading.line(phases: [
            .init(name: "expand", wall: 768.2, processor: 5210.4),
            .init(name: "build", wall: 794, processor: 3120),
            .init(name: "sweep", wall: 438.6, processor: 6800),
            .init(name: "rest", wall: 344, processor: 2316),
        ])
        XCTAssertEqual(line, "  expand 768 / 5,210   build 794 / 3,120   sweep 439 / 6,800   rest 344 / 2,316")
        XCTAssertNil(LoadReading.line(phases: []))
    }

    /// The moving figure the later tests read: it loads, and its sweep covers its sixty frames.
    func testTheFigureLoadsAndSweepsSixtyFrames() throws {
        let url = package.appendingPathComponent("Tests/LivenKitTests/Fixtures/compiled/figure.liven")
        let scene = try XCTUnwrap(try loadDrawing(scene: url) as? Scene)
        XCTAssertEqual(scene.frames, 60)
        XCTAssertEqual(scene.sweptFrames.count, 60)
        XCTAssertTrue(scene.actors.contains { !$0.frame.isEmpty })
    }
}
