import XCTest
@testable import LivenKit

/// The cast's six shared gestures, `shake`, `nod`, `blink`, `wave`, `pulse` and `take`, follow one rule each by the
/// laws of motion, and at `jaunt` 0 each is the gesture it was before the rule: every member's play of each is drawn
/// from the cast as it was, `Fixtures/cast-before-jaunt/props/`, and from the carried cast, and the two compared by
/// look. The rule's shape is held on the files' text.
final class GestureLawTests: XCTestCase {
    static let six = ["shake", "nod", "blink", "wave", "pulse", "take"]

    static var live: URL {
        get throws {
            try XCTUnwrap(FontCatalog.builtInFolder, "the engine's resource bundle").deletingLastPathComponent()
                .appendingPathComponent("Styles/neomod/props")
        }
    }
    static let before = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .appendingPathComponent("Fixtures/cast-before-jaunt/props")

    /// Every member of the copy, by name, with its text.
    static func members() throws -> [(name: String, text: String)] {
        try FileManager.default.contentsOfDirectory(atPath: before.path).filter { $0.hasSuffix(".toml") }.sorted().map {
            ($0.replacingOccurrences(of: ".toml", with: ""), try String(contentsOf: before.appendingPathComponent($0), encoding: .utf8))
        }
    }

    /// The text of a member's `[gesture.<name>]` table, its header to the next table; nil where it has none.
    static func gesture(_ name: String, in text: String) -> String? {
        guard let head = text.range(of: "\n[gesture.\(name)]") else { return nil }
        let rest = text[head.upperBound...]
        let end = rest.range(of: "\n[")?.lowerBound ?? rest.endIndex
        return String(rest[..<end])
    }

    /// One gesture of every member that has it, played once from each folder at `jaunt` 0, compared at six times across
    /// the play.
    func compareAtZero(_ g: String) throws {
        let live = try Self.live
        var compared = 0
        for (name, text) in try Self.members() where Self.gesture(g, in: text) != nil {
            let was = try loadDrawing(castMember: Self.before.appendingPathComponent("\(name).toml"), style: "neomod", play: g, steady: true, jaunt: 0, bake: .later)
            let now = try loadDrawing(castMember: live.appendingPathComponent("\(name).toml"), style: "neomod", play: g, steady: true, jaunt: 0, bake: .later)
            XCTAssertEqual(now.until, was.until, accuracy: 1e-9, "\(name)'s \(g) runs as long as it did")
            for k in 0..<6 {
                let t = was.until * (Double(k) + 0.5) / 6
                let a = try LookBitmap(was.image(at: t, scale: 0.5, ground: true))
                let b = try LookBitmap(now.image(at: t, scale: 0.5, ground: true))
                XCTAssertTrue(LookComparison.compare(a, b).passes, "\(name)'s \(g) at \(t) s looks as it did at jaunt 0")
            }
            compared += 1
        }
        XCTAssertGreaterThan(compared, 0, "some member has `\(g)`")
    }

    func testShakeAtZeroIsAsItWas() throws { try compareAtZero("shake") }
    func testNodAtZeroIsAsItWas() throws { try compareAtZero("nod") }
    func testBlinkAtZeroIsAsItWas() throws { try compareAtZero("blink") }
    func testWaveAtZeroIsAsItWas() throws { try compareAtZero("wave") }
    func testPulseAtZeroIsAsItWas() throws { try compareAtZero("pulse") }
    func testTakeAtZeroIsAsItWas() throws { try compareAtZero("take") }

    /// The live member's text of a gesture, for each member that has it.
    func liveGestures(_ g: String) throws -> [(name: String, text: String)] {
        let live = try Self.live
        return try FileManager.default.contentsOfDirectory(atPath: live.path).filter { $0.hasSuffix(".toml") }.sorted().compactMap {
            let text = try String(contentsOf: live.appendingPathComponent($0), encoding: .utf8)
            let name = $0.replacingOccurrences(of: ".toml", with: "")
            return Self.gesture(g, in: text).map { (name, $0) }
        }
    }

    /// The numbers a gesture multiplies `jaunt()` by.
    static func gains(_ text: String) -> [Double] {
        let r = try! NSRegularExpression(pattern: #"([0-9]+(?:\.[0-9]+)?) \* jaunt\(\)"#)
        return r.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap {
            Range($0.range(at: 1), in: text).flatMap { Double(text[$0]) }
        }
    }

    func testEveryNodPulseAndTakeWindsByTheDial() throws {
        for g in ["nod", "pulse", "take"] {
            let all = try liveGestures(g)
            XCTAssertFalse(all.isEmpty, g)
            for (name, text) in all {
                XCTAssertTrue(text.contains(#"anticipate = "= 0.08 * jaunt()""#), "\(name)'s \(g) winds by its jaunt")
            }
        }
    }

    func testNoShakeSettles() throws {
        for (name, text) in try liveGestures("shake") {
            XCTAssertFalse(text.contains("decay"), "\(name)'s shake stops true")
            XCTAssertFalse(text.contains("material("), "\(name)'s shake has no settle")
        }
    }

    /// No gain at `jaunt()`'s place is above the rule's: the wind 0.08, an overlap 0.04 s, the nod's settle 4°, the
    /// pulse's and the take's settle a share of 0.4, and a waving hand's follow no more than the forearm's own swing.
    func testNoGainIsAboveTheRule() throws {
        let most: [String: Double] = ["shake": 0.04, "nod": 4, "blink": 0.04, "pulse": 0.4, "take": 0.4]
        for (g, cap) in most {
            for (name, text) in try liveGestures(g) {
                for v in Self.gains(text) { XCTAssertLessThanOrEqual(v, cap, "\(name)'s \(g)") }
            }
        }
        for (name, text) in try liveGestures("wave") {
            let tilts = try NSRegularExpression(pattern: #"tilt = (-?[0-9]+(?:\.[0-9]+)?)"#)
            let written = tilts.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap {
                Range($0.range(at: 1), in: text).flatMap { Double(text[$0]).map(abs) }
            }
            for v in Self.gains(text) where v > 0.08 {
                XCTAssertLessThanOrEqual(v, written.max() ?? 0, "\(name)'s wave: a hand follows no further than the forearm swings")
            }
        }
    }
}
