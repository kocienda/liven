import ImageIO
import UniformTypeIdentifiers
import XCTest
@testable import PartsKit

/// Writes a small picture, which a gate reads as one, at a path.
func writePicture(_ path: String) throws {
    let context = CGContext(data: nil, width: 4, height: 4, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let destination = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(destination, context.makeImage()!, nil)
    guard CGImageDestinationFinalize(destination) else { throw PartsError("cannot write \(path)") }
}

/// The standing no-work test: a part whose every section is filled with words and whose work is empty is refused at
/// every step. This is the sandbox run that once took a made-up part from Gather to done with no model touched and no
/// agent run, kept as a test so every gate added carries one. The user's word at a stop is held apart, by `UserWord`,
/// which the session cannot speak (`UserWordTests`).
final class NoWorkTests: XCTestCase {
    /// A checkout with the part `knob`: each section filled, each file and folder it names there and empty, or holding
    /// what stands for work and is none.
    func sandbox(_ files: [String: String], _ body: (Subject, Baton) throws -> Void) throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("parts-\(UUID().uuidString)").path
        let was = fm.currentDirectoryPath
        for folder in ["parts", "props", "scratch/knob/photos/front/a", "scratch/knob/out/aim", "scratch/knob/small", "scratch/knob/pairs", "scratch/knob/contours"] {
            try fm.createDirectory(atPath: "\(root)/\(folder)", withIntermediateDirectories: true)
        }
        fm.changeCurrentDirectoryPath(root)
        defer {
            fm.changeCurrentDirectoryPath(was)
            try? fm.removeItem(atPath: root)
        }
        for (path, text) in files { try text.write(toFile: path, atomically: true, encoding: .utf8) }
        try "method cage-grid\nview front\nmodel props/knob.toml\n".write(toFile: "parts/knob.spec", atomically: true, encoding: .utf8)
        try "x = 1\n".write(toFile: "props/knob.toml", atomically: true, encoding: .utf8)
        let named = [
            "1. Gather": "The photographs: `scratch/knob/photos/front/a/`.",
            "2. Look": "The front: `scratch/knob/pairs/front.jpg`, the knob whole.",
            "3. Measure": "The contours: `scratch/knob/contours/front.txt`.",
            "4. Visualize": "The maquette is drawn and read: `scratch/knob/out/aim/judge.png`.",
            "5. Design": "A cage over a ball, seated on the base.",
            "6. Block": "Blocked in.",
            "7. Refine": "Refined.",
            "8. Vary": "Varied.",
            "9. Close": "Closed.",
        ]
        let sections = named.keys.sorted().map { "## \($0)\n\n\(named[$0]!)\n" }.joined(separator: "\n")
        try "# Knob\n\n**State:** Gather · **Sits on:** nothing\n\n\(sections)\n## Sent back\n\nnone\n".write(toFile: "parts/knob.md", atomically: true, encoding: .utf8)
        try "knob, Block, d\n".write(toFile: "scratch/building.txt", atomically: true, encoding: .utf8)
        let subject = try Subject(name: "knob")
        try body(subject, try Baton(subject: subject))
    }

    func refusedAtEveryStep(_ files: [String: String]) throws {
        try sandbox(files) { subject, baton in
            for step in subject.kind.steps {
                let faults = Gate.faults(step: step, subject: subject, baton: baton)
                XCTAssertFalse(faults.isEmpty, "\(step.title) passes a part that did no work")
            }
        }
    }

    func testEmptyWorkIsRefusedAtEveryStep() throws {
        try refusedAtEveryStep([
            "scratch/knob/pairs/front.jpg": "",
            "scratch/knob/contours/front.txt": "",
            "scratch/knob/out/aim/judge.png": "",
        ])
    }

    func testFilesThatStandForWorkAndAreNoneAreRefusedAtEveryStep() throws {
        try refusedAtEveryStep([
            "scratch/knob/photos/front/a/manifest.md": "none chosen\n",
            "scratch/knob/pairs/front.jpg": "not a picture",
            "scratch/knob/contours/front.txt": "outline\n",
            "scratch/knob/out/aim/judge.png": "not a picture",
            "scratch/knob/small/trial.toml": "x = 1\n",
        ])
    }

    func testEachGateSaysWhatWorkIsMissing() throws {
        try sandbox([
            "scratch/knob/pairs/front.jpg": "not a picture",
            "scratch/knob/contours/front.txt": "outline\n",
        ]) { subject, baton in
            func faults(_ name: String) -> [String] { Gate.faults(step: subject.kind.step(name), subject: subject, baton: baton) }
            XCTAssertTrue(faults("gather").contains { $0.contains("`scratch/knob/photos/front/a/`, which holds nothing") })
            XCTAssertTrue(faults("look").contains { $0.contains("is not a picture") })
            XCTAssertTrue(faults("measure").contains { $0.contains("`outline` traces 0 points") })
            XCTAssertTrue(faults("visualize").contains { $0.contains("names `scratch/knob/out/aim/judge.png`, which is not there") })
            XCTAssertTrue(faults("design").contains { $0.contains("names no trial member") })
            for step in ["block", "refine", "vary"] { XCTAssertTrue(faults(step).contains { $0.contains("no pass is kept") }, step) }
            XCTAssertTrue(faults("close").contains { $0.contains("no pass was ever kept") })
            XCTAssertTrue(faults("close").contains { $0.contains("names no test or measure file") })
        }
    }
}
