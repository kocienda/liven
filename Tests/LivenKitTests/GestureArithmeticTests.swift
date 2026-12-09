import XCTest
@testable import LivenKit

/// A gesture's `=` arithmetic reads the dial where a use plays it: `jaunt()` the jaunt of the thing its entry is on
/// and `material('key')` a number of that thing's material, each what the scene resolves for the same thing.
final class GestureArithmeticTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-gesture-arithmetic-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("props"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    static let head = "size = [400, 300]\nfps = 30\nend = 4\n"

    /// A bower: a body of wood and a head of flesh, `part` written into the head's table, whose `bow` starts later
    /// and tilts further by its head's jaunt and give, with `more` after its gestures.
    func bower(part: String = "", gestures: String = "") -> String {
        """
        height = 240
        material = "wood"

        [group.head]
        joint = [0, -30]
        material = "flesh"
        \(part)

        [gesture.bow]
        head = { at = "= 0.04 * jaunt()", dur = 0.5, tilt = "= 10 * (1 + material('give'))" }
        \(gestures)

        [[shape]]
        id = "body"
        kind = "rect"
        size = [30, 60]
        at = [0, 0]

        [[shape]]
        id = "face"
        kind = "disc"
        size = 20
        at = [0, -40]
        in = "head"
        """
    }

    func use(_ id: String = "a", gesture: String = "bow", more: String = "") -> String {
        "[[shape]]\ncast-member = \"bower\"\nid = \"\(id)\"\nat = [200, 150]\n\(more)play = { gesture = \"\(gesture)\", at = 1 }\n"
    }

    func load(_ text: String, member: String, memory: LoadMemory? = nil) throws -> Scene {
        try Data(member.utf8).write(to: scratch.appendingPathComponent("props/bower.toml"))
        let at = scratch.appendingPathComponent("s.liven")
        let drawing = try loadDrawing(text: text, at: at, memory: memory)
        return try XCTUnwrap(drawing as? Scene)
    }

    func refusal(_ text: String, member: String) -> String {
        do {
            _ = try load(text, member: member)
            return ""
        } catch { return "\(error)" }
    }

    func group(_ s: Scene, _ name: String) throws -> Scene.Actor {
        try XCTUnwrap(s.groups.first { $0.name == name }, "no group \(name)")
    }

    func shape(_ s: Scene, _ name: String) throws -> Scene.Actor {
        s.actor(try XCTUnwrap(s.named[name], "no shape \(name)"))
    }

    /// The head's one accent holds what the scene resolved for the head: its start 0.04 of its jaunt past the play,
    /// and its tilt by its material's give.
    func check(_ s: Scene, use: String = "a", jaunt: Double, line: UInt = #line) throws {
        let head = try group(s, "\(use)/head")
        XCTAssertEqual(head.jauntOf, jaunt, accuracy: 1e-12, line: line)
        let accent = try XCTUnwrap(head.accents.first, line: line)
        XCTAssertEqual(head.accents.count, 1, line: line)
        XCTAssertEqual(accent.at, 1 + 0.04 * head.jauntOf, accuracy: 1e-12, line: line)
        let give = try XCTUnwrap(head.madeOf.flatMap { s.env.style.material($0) }, line: line).give
        XCTAssertEqual(accent.tilt, 10 * (1 + give), accuracy: 1e-12, line: line)
    }

    func testAnAccentStartsByItsThingsJauntAndTiltsByItsMaterial() throws {
        let still = try load(Self.head + use(more: "jaunt = 0\n"), member: bower())
        try check(still, jaunt: 0)
        XCTAssertEqual(try group(still, "a/head").accents[0].at, 1, accuracy: 1e-12)
        let half = try load(Self.head + use(more: "jaunt = 0.5\n"), member: bower())
        try check(half, jaunt: 0.5)
        XCTAssertEqual(try group(half, "a/head").accents[0].at, 1.02, accuracy: 1e-12)
        // The head is flesh, not the member's wood.
        XCTAssertEqual(try group(half, "a/head").madeOf, "flesh")
        let flesh = try XCTUnwrap(half.env.style.material("flesh")), wood = try XCTUnwrap(half.env.style.material("wood"))
        XCTAssertNotEqual(flesh.give, wood.give)
    }

    func testTheJauntIsTheOneTheSceneResolvesFromEveryPlace() throws {
        // The use's own.
        try check(try load(Self.head + use(more: "jaunt = 0.7\n"), member: bower()), jaunt: 0.7)
        // A group's above the use, and a group's above that.
        try check(try load(Self.head + "[group.g]\nat = [0, 0]\njaunt = 0.6\n\n" + use(more: "in = \"g\"\n"), member: bower()), jaunt: 0.6)
        try check(try load(Self.head + "[group.outer]\nat = [0, 0]\njaunt = 1.5\n\n[group.g]\nat = [0, 0]\nin = \"outer\"\n\n" + use(more: "in = \"g\"\n"), member: bower()), jaunt: 1.5)
        // The movie's.
        try check(try load(Self.head + "jaunt = 0.4\n" + use(), member: bower()), jaunt: 0.4)
        // The style's.
        try check(try load(Self.head + "[style]\nmotion = { jaunt = 0.3 }\n\n" + use(), member: bower()), jaunt: 0.3)
        // The part's own, over the use's.
        try check(try load(Self.head + "jaunt = 1\n" + use(more: "jaunt = 0.7\n"), member: bower(part: "jaunt = 0.2")), jaunt: 0.2)
    }

    func testAMaterialTheUseNamesReachesAPartThatNamesNone() throws {
        let member = bower().replacingOccurrences(of: "material = \"flesh\"\n", with: "")
        try check(try load(Self.head + use(more: "jaunt = 1\n"), member: member), jaunt: 1)
        let s = try load(Self.head + use(more: "jaunt = 1\nmaterial = \"rubber\"\n"), member: member)
        try check(s, jaunt: 1)
        XCTAssertEqual(try group(s, "a/head").madeOf, "rubber")
    }

    func testAShapesEntryReadsItsPartsJaunt() throws {
        let member = bower(part: "jaunt = 0.25", gestures: "\n[gesture.blush]\nface = { at = 0, dur = 0.5, fade = \"= jaunt()\" }\n")
        let s = try load(Self.head + "jaunt = 1\n" + use(gesture: "blush"), member: member)
        let face = try shape(s, "a/face")
        XCTAssertEqual(face.jauntOf, 0.25, accuracy: 1e-12)
        XCTAssertEqual(try XCTUnwrap(face.accents.first).fade, 0.25, accuracy: 1e-12)
    }

    func testArithmeticThatChangesNothingIsLeftOutAndCountsForNothing() throws {
        let gestures = """

            [gesture.dip]
            body = { at = 0, dur = 0.4, by = [0, 10] }
            head = [{ at = 0.6, dur = 0.5, tilt = "= 8 * jaunt()" }, { at = 0, dur = 0.2, tilt = 3 }]
            """
        let play = "[[shape]]\ncast-member = \"bower\"\nid = \"a\"\nat = [200, 150]\nplay = { gesture = \"dip\", at = 1, count = 2 }\n"
        let still = try load(Self.head + play, member: bower(gestures: gestures))
        // At 0 the late accent is gone, so the gesture is 0.4 s long and repeats on that beat.
        XCTAssertEqual(try group(still, "a/head").accents.map(\.at), [1, 1.4])
        XCTAssertEqual(try shape(still, "a/body").accents.map(\.at), [1, 1.4])
        let full = try load(Self.head + "jaunt = 1\n" + play, member: bower(gestures: gestures))
        XCTAssertEqual(try group(full, "a/head").accents.map(\.at).sorted(), [1, 1.6, 2.1, 2.7].map { ($0 * 1e9).rounded() / 1e9 })
        // The same in plain numbers is refused, as it has always been.
        let plain = gestures.replacingOccurrences(of: "\"= 8 * jaunt()\"", with: "0")
        XCTAssertTrue(refusal(Self.head + play, member: bower(gestures: plain)).contains("an accent changes at least one of scale, by, tilt, fade, color"))
    }

    func testTwoUsesOfOneMemberAtDifferentJauntsGetDifferentAccents() throws {
        let s = try load(Self.head + use("a", more: "jaunt = 0.5\n") + "\n" + use("b", more: "jaunt = 2\n"), member: bower())
        try check(s, use: "a", jaunt: 0.5)
        try check(s, use: "b", jaunt: 2)
        XCTAssertEqual(try group(s, "a/head").accents[0].at, 1.02, accuracy: 1e-12)
        XCTAssertEqual(try group(s, "b/head").accents[0].at, 1.08, accuracy: 1e-12)
    }

    func testANamedThingsJauntIsRefusedInAGesture() {
        let member = bower().replacingOccurrences(of: "0.04 * jaunt()", with: "0.04 * jaunt('body')")
        let said = refusal(Self.head + use(), member: member)
        XCTAssertTrue(said.contains("or as `jaunt()` in a move's or a gesture's arithmetic"), said)
        let other = bower().replacingOccurrences(of: "material('give')", with: "material('body', 'give')")
        XCTAssertTrue(refusal(Self.head + use(), member: other).contains("with a key alone in a move's or a gesture's arithmetic"))
    }

    /// A load handed the memory of the load before takes no played accent from it where only the movie's `jaunt` or
    /// a group's above the use changed: a use's plays are worked out by every load.
    func testAWarmLoadWorksItsPlaysOutForTheJauntItHasNow() throws {
        let memory = LoadMemory()
        try check(try load(Self.head + "jaunt = 0.5\n" + use(), member: bower(), memory: memory), jaunt: 0.5)
        try check(try load(Self.head + "jaunt = 1\n" + use(), member: bower(), memory: memory), jaunt: 1)
        let grouped = LoadMemory()
        func movie(_ j: Double) -> String { Self.head + "[group.g]\nat = [0, 0]\njaunt = \(j)\n\n" + use(more: "in = \"g\"\n") }
        try check(try load(movie(0.5), member: bower(), memory: grouped), jaunt: 0.5)
        try check(try load(movie(1.25), member: bower(), memory: grouped), jaunt: 1.25)
    }

    func testACastMemberDrawnAloneTakesTheJauntItIsGiven() throws {
        let url = scratch.appendingPathComponent("props/bower.toml")
        try Data(bower().utf8).write(to: url)
        let s = try loadDrawing(castMember: url, play: "bow", jaunt: 0.5)
        let head = try XCTUnwrap(s.groups.first { $0.name.hasSuffix("/head") })
        XCTAssertEqual(head.jauntOf, 0.5, accuracy: 1e-12)
        XCTAssertEqual(try XCTUnwrap(head.accents.first).at, 0.02, accuracy: 1e-12)
        let plain = try loadDrawing(castMember: url, play: "bow")
        XCTAssertEqual(try XCTUnwrap(try XCTUnwrap(plain.groups.first { $0.name.hasSuffix("/head") }).accents.first).at, 0, accuracy: 1e-12)
    }
}
