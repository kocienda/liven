import Foundation
import LivenShoot
import XCTest

/// A shoot file whose subject is an app that knows nothing of Liven: its keys and its anchors as Accessibility queries.
final class SystemSpecTests: XCTestCase {
    private var folder: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("system-spec-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try "Hello.\n".write(to: folder.appendingPathComponent("note.txt"), atomically: true, encoding: .utf8)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: folder)
    }

    private var file: URL { folder.appendingPathComponent("textedit.shoot.toml") }

    private func example() -> [String: Any] {
        [
            "pictures": false,
            "subject": [
                "adapter": "system",
                "app": "com.apple.TextEdit",
                "documents": ["note.txt"],
                "size": [640, 480],
            ] as [String: Any],
            "anchors": [
                "text": ["role": "textArea"],
                "bold": ["role": "AXCheckBox", "title": "Bold", "path": [["role": "toolbar"]]] as [String: Any],
            ] as [String: Any],
            "act": [["at": 1, "verb": "window.get"]] as [[String: Any]],
        ]
    }

    func testReadsASystemSubject() throws {
        let (read, problems) = ShootSpec.read(example(), file: file, beats: nil)
        XCTAssertEqual(problems, [])
        let spec = try XCTUnwrap(read)
        XCTAssertEqual(spec.subject.adapter, .system)
        XCTAssertFalse(spec.subject.running)
        XCTAssertEqual(spec.subject.launch.kind, .app("com.apple.TextEdit"))
        XCTAssertEqual(spec.subject.launch.documents, [folder.appendingPathComponent("note.txt").standardizedFileURL])
        XCTAssertNil(spec.pictures)

        XCTAssertEqual(spec.anchors.map(\.name), ["bold", "text"])
        let bold = try XCTUnwrap(spec.anchors[0].query)
        XCTAssertEqual(bold.steps, [AnchorQuery.Step(role: "AXToolbar"), AnchorQuery.Step(role: "AXCheckBox", title: "Bold")])
        XCTAssertEqual(AnchorQuery(anchor: spec.anchors[0].anchor), bold)
        XCTAssertEqual(bold.text, "AXToolbar > AXCheckBox \"Bold\"")
        XCTAssertEqual(spec.anchors[1].query?.steps, [AnchorQuery.Step(role: "AXTextArea")])
    }

    func testACooperativeSubjectIsUnchanged() throws {
        var values = example()
        values["subject"] = ["app": "dev.tugapp.app", "env": ["S": "{socket}"], "size": [10, 10]] as [String: Any]
        values["anchors"] = ["strip": "css:.strip"]
        let (read, problems) = ShootSpec.read(values, file: file, beats: nil)
        XCTAssertEqual(problems, [])
        XCTAssertEqual(read?.subject.adapter, .cooperative)
        XCTAssertEqual(read?.anchors.first?.anchor, "css:.strip")
        XCTAssertNil(read?.anchors.first?.query)
    }

    func testRefusesWhatASystemSubjectCannotSay() {
        var values = example()
        values["subject"] = [
            "adapter": "system", "command": ["./run"], "documents": ["gone.txt"], "size": [640, 480],
        ] as [String: Any]
        values["anchors"] = [
            "plain": "css:.strip",
            "roleless": ["title": "Save"],
            "spaced": ["role": "push button"],
            "odd": ["role": "button", "colour": "red"],
            "badpath": ["role": "button", "path": "toolbar"] as [String: Any],
        ] as [String: Any]
        values["act"] = [["at": 1, "verb": "textedit.bold"]] as [[String: Any]]
        let (read, problems) = ShootSpec.read(values, file: file, beats: nil)
        XCTAssertNil(read)
        XCTAssertEqual(Set(problems.map(\.where)), [
            "subject.command", "subject.documents[0]", "anchors.plain", "anchors.roleless.role", "anchors.spaced.role",
            "anchors.odd.colour", "anchors.badpath.path", "act[0].verb",
        ], "\(problems)")
    }

    func testTheRunningKeyIsExplicitAndLaunchesNothing() throws {
        var values = example()
        values["subject"] = ["adapter": "system", "app": "com.apple.TextEdit", "running": true, "size": [640, 480]]
            as [String: Any]
        let (read, problems) = ShootSpec.read(values, file: file, beats: nil)
        XCTAssertEqual(problems, [])
        XCTAssertEqual(read?.subject.running, true)

        values["subject"] = ["adapter": "system", "app": "/Applications/TextEdit.app", "running": true,
                             "documents": ["note.txt"], "size": [640, 480]] as [String: Any]
        let (_, refusals) = ShootSpec.read(values, file: file, beats: nil)
        XCTAssertEqual(Set(refusals.map(\.where)), ["subject.app", "subject.documents"], "\(refusals)")

        values["subject"] = ["app": "dev.tugapp.app", "env": ["S": "{socket}"], "running": true, "documents": ["note.txt"],
                             "size": [10, 10]] as [String: Any]
        values["anchors"] = nil
        let (_, cooperative) = ShootSpec.read(values, file: file, beats: nil)
        XCTAssertEqual(Set(cooperative.map(\.where)), ["subject.running", "subject.documents"], "\(cooperative)")
    }

    func testAStepMatchesItsRoleAndEveryMatchItGives() {
        let step = AnchorQuery.Step(role: "button", title: "Save")
        XCTAssertEqual(step.role, "AXButton")
        XCTAssertTrue(step.matches(role: "AXButton", title: "Save", identifier: "save", value: nil))
        XCTAssertFalse(step.matches(role: "AXButton", title: "Cancel", identifier: nil, value: nil))
        XCTAssertFalse(step.matches(role: "AXCheckBox", title: "Save", identifier: nil, value: nil))
        XCTAssertTrue(AnchorQuery.Step(role: "AXTextArea").matches(role: "AXTextArea", title: nil, identifier: nil, value: "x"))
        XCTAssertEqual(AnchorQuery.role("menuItem"), "AXMenuItem")
        XCTAssertNil(AnchorQuery(anchor: "css:.strip"))
    }
}
