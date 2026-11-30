import XCTest
@testable import LivenKit

/// `hide` and `lock`, which a shape, a group and a cast member's use may say: a hidden thing draws nothing, nor does anything
/// in a hidden group, and keeps its place in the schedule and the layout; a locked thing draws as if the key were not
/// there, and says so to the app.
final class HideLockTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var chirpURL: URL { package.appendingPathComponent("Examples/chirp.toml") }

    private func scene(_ text: String, at url: URL? = nil) throws -> Scene {
        try XCTUnwrap(try loadDrawing(text: text, at: url ?? chirpURL) as? Scene)
    }

    private func bytes(_ d: Drawing, _ t: Double) throws -> Data {
        try XCTUnwrap(try d.image(at: t, panels: []).dataProvider?.data as Data?)
    }

    /// Every tenth of a second from 0 to the end, and the end.
    private func times(_ d: Scene) -> [Double] {
        stride(from: 0.0, through: d.until, by: 0.1).map { $0 } + [d.until]
    }

    private func assertSameFrames(_ a: Scene, _ b: Scene, _ what: String, file: StaticString = #filePath, line: UInt = #line) throws {
        XCTAssertEqual(a.until, b.until, file: file, line: line)
        for t in times(a) { XCTAssertEqual(try bytes(a, t), try bytes(b, t), "\(what) at \(t) s", file: file, line: line) }
    }

    func testAHiddenShapeDrawsAsTheSceneWithoutIt() throws {
        let back = "\n[[shape]]\nkind = \"rect\"\nat = [400, 300]\nsize = [300, 200]\nappear = { at = 0.2 }\n"
        let front = "\n[[shape]]\nkind = \"disc\"\nat = [500, 350]\nsize = 160\nmove = { at = 0.5, to = [900, 500] }\n"
        try assertSameFrames(try scene("end = 2\n" + back + front + "hide = true\n"), try scene("end = 2\n" + back), "a hidden disc")
        // Hidden through its template alike.
        let template = "\n[template.ghost]\nkind = \"disc\"\nhide = true\n"
        try assertSameFrames(try scene("end = 2\n" + template + back + front.replacingOccurrences(of: "kind = \"disc\"", with: "like = \"ghost\"")),
                             try scene("end = 2\n" + back), "a disc hidden by its template")
    }

    func testAHiddenGroupDrawsNothingOfWhatIsInItHoweverDeep() throws {
        let rest = "\n[[shape]]\nkind = \"rect\"\nat = [400, 300]\nsize = [300, 200]\n"
        let groups = """

        [group.outer]
        at = [200, 200]
        hide = true
        appear = { at = 0.3 }

        [group.inner]
        in = "outer"
        at = [50, 50]
        move = { at = 1, to = [300, 0] }

        [[shape]]
        kind = "disc"
        in = "inner"
        at = [0, 0]
        size = 100

        [[shape]]
        kind = "pill"
        word = "hi"
        in = "outer"
        at = [0, 200]
        size = [200, 60]

        """
        try assertSameFrames(try scene("end = 2\n" + groups + rest), try scene("end = 2\n" + rest), "a hidden group")
    }

    func testAHiddenCastMembersUseDrawsNothingOfTheCastMember() throws {
        let chirp = try String(contentsOf: chirpURL, encoding: .utf8)
        var hidden = try SceneFile(text: chirp)
        XCTAssertEqual(hidden.value(at: "shape[13].cast-member") as? String, "phone")
        try hidden.set(true, at: "shape[13].hide")
        var without = try SceneFile(text: chirp)
        try without.delete(at: "shape[13]")
        try assertSameFrames(try scene(hidden.text), try scene(without.text), "chirp with its phone hidden")
        // The schedule and the layout still have it, hidden.
        let d = try scene(hidden.text)
        let phone = try XCTUnwrap(d.schedule.item(at: "shape[13]"))
        XCTAssertTrue(phone.hidden)
        XCTAssertFalse(phone.acts.isEmpty)
        let layout = d.layout(at: 2)
        let use = try XCTUnwrap(layout.index(of: "shape[13]"))
        XCTAssertTrue(layout.items[use].hidden)
        XCTAssertFalse(layout.items[use].drawn)
        let inside = layout.items.filter { $0.use == use }
        XCTAssertFalse(inside.isEmpty)
        XCTAssertTrue(inside.allSatisfy { $0.hidden && !$0.drawn && $0.outline != nil })
    }

    func testALockedSceneDrawsAsTheUnlockedOne() throws {
        let chirp = try String(contentsOf: chirpURL, encoding: .utf8)
        var locked = try SceneFile(text: chirp)
        for address: SceneFile.Address in ["group.cable", "group.terminal", "shape[3]", "shape[12]", "shape[13]"] {
            try locked.set(true, at: SceneFile.Address(address.steps + [.key("lock")]))
        }
        try assertSameFrames(try scene(locked.text), try scene(chirp), "chirp locked")
        // Each says so, and a thing in a locked group is locked; what is not locked says it is not.
        let d = try scene(locked.text)
        XCTAssertTrue(try XCTUnwrap(d.schedule.item(at: "group.terminal")).locked)
        let inTerminal = d.schedule.items.filter { $0.parent == "group.terminal" }
        XCTAssertFalse(inTerminal.isEmpty)
        XCTAssertTrue(inTerminal.allSatisfy(\.locked))
        XCTAssertFalse(try XCTUnwrap(d.schedule.item(at: "shape[6]")).locked)
        XCTAssertFalse(d.schedule.items.contains(where: \.hidden))
        let layout = d.layout(at: 3)
        XCTAssertTrue(layout.items[try XCTUnwrap(layout.index(of: "shape[3]"))].locked)
        XCTAssertFalse(layout.items[try XCTUnwrap(layout.index(of: "shape[6]"))].locked)
        XCTAssertTrue(d.summary.contains { $0.contains("group terminal") && $0.contains("lock") })
    }

    func testAHiddenThingsChildrenAreHiddenInTheScheduleAndLayout() throws {
        let chirp = try String(contentsOf: chirpURL, encoding: .utf8)
        var f = try SceneFile(text: chirp)
        try f.set(true, at: "group.terminal.hide")
        let d = try scene(f.text)
        let inTerminal = d.schedule.items.filter { $0.parent == "group.terminal" }
        XCTAssertFalse(inTerminal.isEmpty)
        XCTAssertTrue(inTerminal.allSatisfy(\.hidden))
        XCTAssertFalse(try XCTUnwrap(d.schedule.item(at: "group.cable")).hidden)
        // The group keeps its acts and times; nothing of it is drawn.
        XCTAssertEqual(d.schedule.items.count, try scene(chirp).schedule.items.count)
        let layout = d.layout(at: 4)
        let terminal = try XCTUnwrap(layout.index(of: "group.terminal"))
        XCTAssertTrue(layout.items[terminal].hidden)
        XCTAssertFalse(layout.items[terminal].drawn)
        XCTAssertTrue(d.summary.contains { $0.contains("group terminal") && $0.contains("hide") })
    }

    func testHideAndLockAreTrueOrFalse() throws {
        let shape = "end = 1\n\n[[shape]]\nkind = \"rect\"\nat = [0, 0]\nsize = [10, 10]\n"
        func load(_ text: String) throws { _ = try loadDrawing(text: text, at: chirpURL) }
        XCTAssertThrowsError(try load(shape + "hide = \"yes\"\n")) { error in
            XCTAssertTrue("\(error)".contains("`shape[0].hide` must be true or false"), "\(error)")
        }
        XCTAssertThrowsError(try load(shape + "lock = 1\n")) { error in
            XCTAssertTrue("\(error)".contains("`shape[0].lock` must be true or false"), "\(error)")
        }
        let group = "end = 1\n\n[group.g]\nat = [0, 0]\nhide = \"no\"\n"
        XCTAssertThrowsError(try load(group)) { error in
            XCTAssertTrue("\(error)".contains("`group.g.hide` must be true or false"), "\(error)")
        }
        // `hide = false` is the key not there.
        try assertSameFrames(try scene(shape + "hide = false\nlock = false\n"), try scene(shape), "hide and lock false")
    }
}
