import Foundation
import XCTest
@testable import PartsKit

/// A region's map as a subject of its own kind: moved by `parts state` and the user's word, held by the same ledger and
/// hooks, its gates reading its own tables and the parts' ledgers.
final class MapTests: XCTestCase {
    static let parts = """
        | # | Part | Layer | Sits on | The forms it must give on the surface | The joints and movers it owns | On record |
        |---|---|---|---|---|---|---|
        | 1 | `humerus` | bone | the shoulder | the arm's length | the elbow | nothing |
        | 2 | `biceps` | muscle | `humerus` | the front of the arm | the curl | nothing |
        | 3 | `arm-skin` | skin | `biceps` | the arm's outline | follows the curl | nothing |

        **Left out, and why:** the brachialis, which reads as the biceps.
        """

    static let motions = """
        | Motion | The joint | The mover, a part of the map | What the surface does, across which parts |
        |---|---|---|---|
        | the curl | the elbow | `biceps` | the front swells, across `arm-skin` |
        """

    static func map(state: String = "Map", parts: String = MapTests.parts, motions: String = MapTests.motions, looks: String = "**Skeleton look,** when every bone part has passed Block: not yet\n\n**Whole look,** when every part has passed Vary: not yet") -> String {
        """
        # Arm: the map

        **State:** \(state) · **Meets what is built at:** the shoulder · **The user:** not yet

        ## What the region is

        From the shoulder to the wrist; it bends at the elbow.

        ## The parts, inside out

        \(parts)

        ## The joints

        | Joint | Between | Turns or slides how, and about how far | Source |
        |---|---|---|---|
        | the elbow | `humerus` and the forearm | a hinge, 145 degrees | Gray's Anatomy |

        ## The motions

        \(motions)

        ## The creatures

        | Creature | What differs | Carried by |
        |---|---|---|
        | a person | nothing | all |

        ## The region's looks

        \(looks)

        ## Changed since approval

        <date: a part added>

        ## Sources

        Gray's Anatomy, the arm.
        """
    }

    /// A checkout with the map `arm.map` written as `text`, its ledger `ledger`, and the parts' ledgers given.
    func checkout(_ text: String, ledger: String = "", parts: [String: String] = [:], _ body: (Subject) throws -> Void) throws {
        let fm = FileManager.default
        let root = (fm.temporaryDirectory.appendingPathComponent("map-\(UUID().uuidString)").path as NSString).standardizingPath
        let was = fm.currentDirectoryPath
        try fm.createDirectory(atPath: root + "/parts", withIntermediateDirectories: true)
        try fm.createDirectory(atPath: root + "/scratch/arm", withIntermediateDirectories: true)
        fm.changeCurrentDirectoryPath(root)
        defer {
            fm.changeCurrentDirectoryPath(was)
            try? fm.removeItem(atPath: root)
        }
        try text.write(toFile: "parts/arm.map.md", atomically: true, encoding: .utf8)
        if !ledger.isEmpty { try ledger.write(toFile: "parts/arm.map.ledger", atomically: true, encoding: .utf8) }
        for (name, line) in parts {
            try "# \(name)\n\n**Region:** `parts/arm.map.md`, row 1 · **State:** Gather\n".write(toFile: "parts/\(name).md", atomically: true, encoding: .utf8)
            try "2026-01-01 state \(line)\n".write(toFile: "parts/\(name).ledger", atomically: true, encoding: .utf8)
        }
        try UserWordTests.commit(root)
        try body(try Subject(name: "arm.map"))
    }

    func faults(_ subject: Subject, _ step: String) throws -> [String] {
        Gate.faults(step: subject.kind.step(step), subject: subject, baton: try Baton(subject: subject))
    }

    func testAMapIsASubjectOfItsOwnKind() throws {
        try checkout(Self.map()) { arm in
            XCTAssertEqual(arm.kind, .map)
            XCTAssertEqual(arm.baton, "parts/arm.map.md")
            XCTAssertEqual(arm.ledger, "parts/arm.map.ledger")
            XCTAssertEqual(arm.spoken, "arm map")
            XCTAssertEqual(try Ledger.agreeing(arm).1, .at(Kind.map.step("map")))
            XCTAssertEqual(Kind.map.steps.map(\.page), Array(repeating: "parts/steps/map.md", count: 3))
        }
        XCTAssertThrowsError(try Subject(name: "arm", spec: "kind map\n"))
        XCTAssertThrowsError(try Subject(name: "arm.map", spec: "kind part\n"))
    }

    /// From Map to done by the gate and the user's own prompt alone, every state line written by the tool.
    func testTheMapIsMovedByTheToolWithNoHandEdit() throws {
        let sheets = "**Skeleton look,** when every bone part has passed Block: `scratch/arm/skeleton.png` · cold look yes · the user\n\n**Whole look,** when every part has passed Vary: `scratch/arm/whole.png` · `scratch/arm/motions.png` · cold look yes · the user"
        try checkout(Self.map(looks: sheets), parts: ["humerus": "Close -> done", "biceps": "Vary, for the user -> Close", "arm-skin": "Vary, for the user -> Close"]) { arm in
            for picture in ["skeleton", "whole", "motions"] { try writePicture("scratch/arm/\(picture).png") }
            XCTAssertEqual(try faults(arm, "map"), [])
            try Ledger.move(arm, verb: "pass", [], date: "2026-01-02")
            XCTAssertEqual(try Ledger.agreeing(arm).1.text, "Map, for the user")
            XCTAssertThrowsError(try Ledger.move(arm, verb: "approved", [], date: "2026-01-02"))
            let said = try XCTUnwrap(UserWord.parse("/part arm map approved"))
            XCTAssertEqual(said.subject, "arm.map")
            XCTAssertTrue(try UserWord.record(said, date: "2026-01-03").contains("Map, for the user -> Skeleton look"))
            XCTAssertTrue(try String(contentsOfFile: arm.baton, encoding: .utf8).contains("**State:** Skeleton look · "))
            try Ledger.move(arm, verb: "pass", [], date: "2026-01-04")
            _ = try UserWord.record(try XCTUnwrap(UserWord.parse("/part arm.map approved")), date: "2026-01-05")
            try Ledger.move(arm, verb: "pass", [], date: "2026-01-06")
            _ = try UserWord.record(try XCTUnwrap(UserWord.parse("/part arm map approved, both looks")), date: "2026-01-07")
            XCTAssertEqual(try Ledger.agreeing(arm).1, .done)
            XCTAssertEqual(Ledger(subject: arm).lines("state").map(\.rest), [
                "Map -> Map, for the user", "Map, for the user -> Skeleton look", "Skeleton look -> Skeleton look, for the user",
                "Skeleton look, for the user -> Whole look", "Whole look -> Whole look, for the user", "Whole look, for the user -> done",
            ])
        }
    }

    func testFaultsAndBackWriteUnderChangedSinceApproval() throws {
        try checkout(Self.map(state: "Skeleton look"), ledger: "2026-01-01 state Map, for the user -> Skeleton look\n") { arm in
            try Ledger.move(arm, verb: "back", ["map", "the biceps wants splitting"], date: "2026-01-02")
            let text = try String(contentsOfFile: arm.baton, encoding: .utf8)
            XCTAssertTrue(text.contains("**State:** Map · "))
            XCTAssertTrue(text.contains("## Changed since approval\n\n- 2026-01-02: from Skeleton look to Map: the biceps wants splitting\n"))
        }
    }

    /// The map's own hand edit of its state is caught as a part's is.
    func testAHandEditOfTheMapsStateIsRefused() throws {
        try checkout(Self.map(state: "Skeleton look")) { arm in
            XCTAssertThrowsError(try Gate.next(subject: arm)) { error in
                XCTAssertTrue("\(error)".contains("says `Skeleton look`, but the ledger parts/arm.map.ledger last moved it to `Map`"))
            }
        }
        let event: [String: Any] = ["tool_name": "Edit", "tool_input": ["file_path": "/r/parts/arm.map.ledger"]]
        XCTAssertNotNil(Hook.refusal(event, root: "/r"))
    }

    /// The template copied with its blanks words, and no work: refused at every stop.
    func testAMapThatDidNoWorkIsRefusedAtEveryStep() throws {
        let template = try String(contentsOfFile: Self.repoFile("parts/MAP-TEMPLATE.md"), encoding: .utf8)
        try checkout(template.replacingOccurrences(of: "<\"Map\", \"Map, for the user\", \"Skeleton look\", \"Skeleton look, for the user\", \"Whole look\", \"Whole look, for the user\" or \"done\">", with: "Map")) { arm in
            for step in Kind.map.steps { XCTAssertFalse(try faults(arm, step.name).isEmpty, "\(step.title) passes a map that did no work") }
        }
        let empty = Self.map(parts: "| # | Part | Layer | Sits on | Forms | Joints | On record |\n|---|---|---|---|---|---|---|\n\n**Left out, and why:** nothing.",
                             motions: "| Motion | The joint | The mover | What the surface does |\n|---|---|---|---|")
        try checkout(empty) { arm in
            let found = try faults(arm, "map")
            XCTAssertTrue(found.contains("the map lists no part"))
            XCTAssertTrue(found.contains("the map lists no motion"))
        }
    }

    func testTheMapsOrderAndOwnersAreChecked() throws {
        let parts = Self.parts
            .replacingOccurrences(of: "| 1 | `humerus` | bone | the shoulder |", with: "| 1 | `humerus` | bone | `biceps` |")
            .replacingOccurrences(of: "| 3 | `arm-skin` | skin |", with: "| 3 | `arm-skin` | cartilage |")
            .replacingOccurrences(of: "| 2 | `biceps` | muscle |", with: "| 2 | `biceps` | skin |")
        let motions = Self.motions + "\n| the shrug | the shoulder | `humerus` | nothing |\n| the wave | the wrist | `hand` | nothing |"
        try checkout(Self.map(parts: parts, motions: motions)) { arm in
            let found = try faults(arm, "map")
            XCTAssertTrue(found.contains("`humerus` sits on `biceps`, which is made at or after it"), "\(found)")
            XCTAssertTrue(found.contains { $0.hasPrefix("`arm-skin` (cartilage) is made after a part that lies on it") }, "\(found)")
            XCTAssertTrue(found.contains { $0.hasPrefix("the motion `the curl` is driven by `biceps`, a skin part") }, "\(found)")
            XCTAssertTrue(found.contains { $0.hasPrefix("the motion `the shrug` is driven by `humerus`, a bone part") }, "\(found)")
            XCTAssertTrue(found.contains("the motion `the wave` is driven by `hand`, which is no part of the map"), "\(found)")
        }
    }

    /// The region's looks wait on the parts' own ledgers and on their sheets.
    func testTheLooksWaitOnThePartsAndTheirSheets() throws {
        try checkout(Self.map(), parts: ["humerus": "Block -> Block, for the user"]) { arm in
            let skeleton = try faults(arm, "skeleton")
            XCTAssertTrue(skeleton.contains("`humerus` stands at `Block, for the user` and has not passed Block"), "\(skeleton)")
            XCTAssertTrue(skeleton.contains { $0.hasPrefix("the skeleton look's line names 0 pictures") }, "\(skeleton)")
            let whole = try faults(arm, "whole")
            XCTAssertTrue(whole.contains("`biceps` has no baton yet, so it has not passed Vary"), "\(whole)")
        }
    }

    /// No part but bone passes Block before the user has approved the skeleton look.
    func testAMusclePartWaitsOnTheSkeletonLook() throws {
        for (mapState, waits) in [("Skeleton look", true), ("Skeleton look, for the user", true), ("Whole look", false)] {
            try checkout(Self.map(state: mapState), ledger: "2026-01-01 state Map, for the user -> \(mapState)\n",
                         parts: ["biceps": "Design, for the user -> Block", "humerus": "Design, for the user -> Block"]) { _ in
                for (name, bone) in [("biceps", false), ("humerus", true)] {
                    let part = try Subject(name: name)
                    let found = MapGates.blockWaitsOnSkeleton(part, baton: try Baton(subject: part))
                    XCTAssertEqual(!found.isEmpty, waits && !bone, "\(name) with the map at \(mapState): \(found)")
                }
            }
        }
    }

    func testTheUserWordNamesAMap() {
        XCTAssertEqual(UserWord.parse("/part arm map faults: the biceps is two"), .init(subject: "arm.map", verb: "faults", words: "the biceps is two"))
        XCTAssertEqual(UserWord.parse("/part arm.map approved"), .init(subject: "arm.map", verb: "approved", words: ""))
        XCTAssertEqual(UserWord.parse("/part nose approved")?.subject, "nose")
    }

    /// A file of the checkout this test is built from.
    static func repoFile(_ path: String) -> String {
        var url = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { url.deleteLastPathComponent() }
        return url.appendingPathComponent(path).path
    }
}
