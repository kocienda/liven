import XCTest
@testable import LivenKit

/// The behaviors of life, each by number on a disc that otherwise stands still: that each stands exactly as written at
/// its `from`, and before it, that each holds where its life left it from its `until` on, in one quiet span, and the
/// motion each gives while it lives. The look of their numbers is the reel's.
final class LifeTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        try requireCarried("neomod")
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-life-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func load(_ text: String) throws -> Drawing {
        try loadDrawing(text: text, at: scratch.appendingPathComponent("m-\(UUID().uuidString).liven"))
    }

    func head(jaunt: Double = 1, end: Double = 4) -> String {
        "size = [1000, 1000]\nfps = 30\nend = \(end)\njaunt = \(jaunt)\n[style]\nname = \"neomod\"\n"
    }

    func disc(_ keys: String) -> String {
        "\n[[shape]]\nkind = \"disc\"\nid = \"disc\"\ncolor = \"blue\"\nat = [500, 500]\nsize = 40\nmaterial = \"jelly\"\n\(keys)\n"
    }

    /// Every number a run gives, a point's two in turn, frame by frame.
    func numbers(_ d: Drawing, _ key: String, file: StaticString = #filePath, line: UInt = #line) throws -> [[Double]] {
        let run = try XCTUnwrap(d.run(of: .named("disc"), key: key), key, file: file, line: line)
        return run.values.map { v -> [Double] in
            switch v {
            case .number(let n)?: return [n]
            case .point(let x, let y)?: return [x, y]
            default: return []
            }
        }
    }

    func firsts(_ d: Drawing, _ key: String) throws -> [Double] {
        try numbers(d, key).map { $0.first ?? .nan }
    }

    /// Each of the six new ones, the keys it writes.
    let writes: [String: [String]] = [
        "breathe": ["scale"], "sway": ["tilt"], "hover": ["at", "tilt"], "spin": ["tilt"], "tick": ["tilt"], "flicker": ["opacity"],
    ]

    func testEachStandsAsWrittenAtItsFromAndBefore() throws {
        let plain = try load(head() + disc(""))
        for (name, keys) in writes {
            let living = try load(head() + disc("behave = { use = \"\(name)\", from = 1 }"))
            for key in keys {
                let still = try numbers(plain, key), lived = try numbers(living, key)
                for k in 0...30 {
                    XCTAssertEqual(lived[k], still[k], "\(name) \(key) at frame \(k), at or before its from")
                }
                XCTAssertNotEqual(lived[45], still[45], "\(name) \(key) lives after its from")
            }
        }
    }

    func testBreatheIsNothingOnMetal() throws {
        let metal = try load(head() + disc("material = \"metal\"").replacingOccurrences(of: "material = \"jelly\"\n", with: ""))
        let breathing = try load(head() + disc("material = \"metal\"\nbehave = \"breathe\"").replacingOccurrences(of: "material = \"jelly\"\n", with: ""))
        XCTAssertEqual(try numbers(breathing, "scale"), try numbers(metal, "scale"))
    }

    func testSpinTurnsSoManyTurnsASecond() throws {
        let d = try load(head() + disc("behave = { use = \"spin\", turns = 0.75 }"))
        for (k, tilt) in try firsts(d, "tilt").enumerated() {
            XCTAssertEqual(tilt, 360 * 0.75 * Double(k) / 30, accuracy: 1e-9, "frame \(k)")
        }
    }

    /// A step of 6° each second, moved over its first 0.15 s: frames 1 to 4 of each second are in the move.
    func testTickRestsOnWholeStepsAndPassesThemByItsJaunt() throws {
        let plain = try firsts(try load(head(jaunt: 0) + disc("behave = \"tick\"")), "tilt")
        for (k, tilt) in plain.enumerated() where k % 30 >= 5 || k % 30 == 0 {
            let u = Double(k) / 30
            let rest = k % 30 == 0 ? 6 * u.rounded() : 6 * (u.rounded(.down) + 1)
            XCTAssertEqual(tilt, rest, accuracy: 1e-9, "at jaunt 0, frame \(k) rests on a whole step")
        }
        for k in 1...4 {
            XCTAssertLessThanOrEqual(plain[k], 6 + 1e-9, "at jaunt 0 it never passes its step, frame \(k)")
        }
        let jaunty = try firsts(try load(head(jaunt: 1) + disc("behave = \"tick\"")), "tilt")
        XCTAssertGreaterThan(jaunty[1...4].max()!, 6, "at jaunt 1 it passes its step in the move")
        XCTAssertEqual(jaunty[15], 6, accuracy: 1e-9, "and lands on it")
        XCTAssertEqual(jaunty[45], 12, accuracy: 1e-9)
    }

    func testFlickerStaysBetweenItsDimmestAndItsPose() throws {
        let opacity = try firsts(try load(head() + disc("behave = { use = \"flicker\", amount = 0.4 }")), "opacity")
        for (k, o) in opacity.enumerated() {
            XCTAssertGreaterThanOrEqual(o, 0.6 - 1e-9, "frame \(k)")
            XCTAssertLessThanOrEqual(o, 1 + 1e-9, "frame \(k)")
        }
        XCTAssertGreaterThan(Set(opacity).count, 30, "it flickers")
    }

    func testEachHoldsFromItsUntilInOneQuietSpan() throws {
        for (name, keys) in writes {
            let d = try load(head() + disc("behave = { use = \"\(name)\", until = 2 }"))
            for key in keys {
                let values = try numbers(d, key)
                for k in 61...120 {
                    XCTAssertEqual(values[k], values[60], "\(name) \(key) at frame \(k) holds where it was at 2 s")
                }
            }
            let keys = d.frameKeys
            XCTAssertEqual(Set(keys[61...]).count, 1, "\(name): every frame after 2 s is one quiet span")
            XCTAssertGreaterThan(Set(keys[...60]).count, 1, "\(name) stirs before")
        }
    }

    func testBobWithAFromHoldsBeforeIt() throws {
        let d = try load(head() + disc("behave = { use = \"bob\", from = 1, period = 0.8 }"))
        let ys = try numbers(d, "at").map { $0[1] }
        for k in 0...30 { XCTAssertEqual(ys[k], ys[30], "frame \(k) holds as it stands at 1 s") }
        XCTAssertGreaterThan(Set(ys[31...]).count, 10, "it bobs after")
    }
}
