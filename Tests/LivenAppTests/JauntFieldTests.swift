import LivenAppCore
import LivenKit
import XCTest

/// The jaunt dial in the Property Inspector: a slider weighted so its first half covers 0 to 0.5, a thing's edit on
/// a shape, a group and a use, the movie's top-level key, the style's `[style.motion] jaunt`, and the engine's two
/// readings the rows show.
final class JauntFieldTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    let movie = """
        size = [400, 400]
        end = 1

        [[shape]]
        kind = "rect"
        id = "loose-card"
        at = [200, 200]
        size = [100, 100]

        [[shape]]
        cast-member = "lock"
        id = "front-lock"
        at = [300, 300]
        size = 80

        [group.box]
        at = [100, 100]
        jaunt = 0.3

        [[shape]]
        kind = "disc"
        id = "boxed-dot"
        in = "box"
        at = [0, 0]
        size = 20

        [[shape]]
        kind = "disc"
        id = "lively-dot"
        in = "box"
        at = [40, 0]
        size = 20
        jaunt = 0.6
        """
    let shape = SceneFile.Address([.key("shape"), .index(0)])
    let use = SceneFile.Address([.key("shape"), .index(1)])
    let group = SceneFile.Address([.key("group"), .key("box")])

    private func made(_ edit: Edit, on text: String) throws -> String {
        try Editing.preview(edit, on: try SceneFile(text: text)).text
    }

    func testTheSliderIsWeightedAndRoundTrips() {
        for (travel, jaunt) in [(0.0, 0.0), (0.25, 0.25), (0.5, 0.5), (0.75, 1.25), (1.0, 2.0)] {
            XCTAssertEqual(JauntDial.jaunt(at: travel), jaunt, accuracy: 1e-12, "travel \(travel)")
            XCTAssertEqual(JauntDial.travel(of: jaunt), travel, accuracy: 1e-12, "jaunt \(jaunt)")
        }
        for step in 0...40 {
            let j = Double(step) * 0.05
            XCTAssertEqual(JauntDial.jaunt(at: JauntDial.travel(of: j)), j, accuracy: 1e-12)
        }
    }

    func testTheThingsEditWritesAndRemovesTheKey() throws {
        var text = movie
        for thing in [shape, use, group] {
            text = try made(ShapeFields.setJaunt(0.5, of: thing), on: text)
            XCTAssertEqual(FieldValue.written("jaunt", of: thing, in: try SceneFile(text: text)) as? Double, 0.5)
        }
        XCTAssertNoThrow(try loadDrawing(text: text, at: package.appendingPathComponent("Examples/hello.toml")))
        for thing in [shape, use, group] {
            text = try made(ShapeFields.setJaunt(nil, of: thing), on: text)
            XCTAssertNil(FieldValue.written("jaunt", of: thing, in: try SceneFile(text: text)))
        }
        XCTAssertEqual(ShapeFields.setJaunt(0.5, of: shape).name, "Jaunt")
    }

    func testTheMoviesEditWritesAndRemovesTheTopLevelKey() throws {
        let set = try made(DocumentFields.jaunt(0.25), on: movie)
        XCTAssertEqual(try SceneFile(text: set).value(at: "jaunt") as? Double, 0.25)
        let removed = try made(DocumentFields.jaunt(nil), on: set)
        XCTAssertNil(try SceneFile(text: removed).value(at: "jaunt"))
        XCTAssertEqual(DocumentFields.jaunt(nil).name, "Jaunt")
    }

    func testTheStylesFieldWritesItsMotion() throws {
        let field = try XCTUnwrap(Styling.field(.motion, "jaunt"))
        let set = try made(Styling.set(field, to: 0.2), on: movie)
        XCTAssertEqual(try SceneFile(text: set).value(at: "style.motion.jaunt") as? Double, 0.2)
        let style = try Style.load(name: "neomod", dir: nil, overrides: ["motion": ["jaunt": 0.2]])
        XCTAssertEqual(Styling.value(field, in: style) as? Double, 0.2)
    }

    func testTheReadingsTheRowsShow() throws {
        let d = try loadDrawing(text: movie, at: package.appendingPathComponent("Examples/hello.toml"))
        let boxed = try XCTUnwrap(d.jauntReading(at: SceneFile.Address([.key("shape"), .index(2)])))
        XCTAssertNil(boxed.own)
        XCTAssertEqual(boxed.taken, 0.3)
        let lively = try XCTUnwrap(d.jauntReading(at: SceneFile.Address([.key("shape"), .index(3)])))
        XCTAssertEqual(lively.own, 0.6)
        XCTAssertEqual(lively.taken, 0.6)
        XCTAssertNil(d.jauntReading(at: SceneFile.Address([.key("shape"), .index(9)])))
        XCTAssertNil(d.movieJaunt.own)
        let own = try loadDrawing(text: "jaunt = 0.4\n" + movie, at: package.appendingPathComponent("Examples/hello.toml"))
        XCTAssertEqual(own.movieJaunt.own, 0.4)
    }

    func testEveryKindAndEveryGroupTakesAJaunt() {
        for kind in ShapeKinds.all { XCTAssertTrue(ShapeFields.takesJaunt(kind: kind.name), kind.name) }
        XCTAssertTrue(ShapeFields.takesJaunt(kind: nil))
        XCTAssertFalse(ShapeFields.takesJaunt(kind: "hexagon"))
    }
}
