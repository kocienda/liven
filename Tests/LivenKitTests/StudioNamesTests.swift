import XCTest
@testable import LivenKit

/// No studio's character, drawing or name appears in what Liven carries or shows by example: the names of its moves,
/// behaviors, curves and materials, its built-in cast, and the text of every example and reel. The laws of motion
/// credit the book their ideas come from in `docs/motion.md` and the About panel alone, and the studio's name is
/// written only inside the book's title there.
final class StudioNamesTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// Studios and their characters, each matched as whole words whatever its case.
    static let refused = [
        "Disney", "Pixar", "DreamWorks", "Ghibli", "Warner Bros", "Looney Tunes", "Hanna-Barbera", "Fleischer", "Aardman",
        "Mickey", "Minnie", "Goofy", "Donald Duck", "Bambi", "Dumbo", "Pinocchio", "Simba", "Buzz Lightyear",
        "Bugs Bunny", "Daffy", "Elmer Fudd", "Road Runner", "Popeye", "Betty Boop", "Snow White", "Totoro", "Shrek",
        "Scooby",
    ]

    /// The refused names `text` holds.
    func found(in text: String) -> [String] {
        Self.refused.filter { name in
            let pattern = "\\b" + NSRegularExpression.escapedPattern(for: name) + "\\b"
            return text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
        }
    }

    /// Every text file under `folder`, by its path from the package.
    func texts(under folder: String) throws -> [(path: String, text: String)] {
        let root = package.appendingPathComponent(folder)
        let walk = try XCTUnwrap(FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil))
        let kinds: Set<String> = ["liven", "toml", "json", "txt", "csv", "md", "bingo"]
        return walk.compactMap { $0 as? URL }
            .filter { kinds.contains($0.pathExtension) && !$0.path.contains("/out/") }
            .compactMap { url in
                (try? String(contentsOf: url, encoding: .utf8)).map { (String(url.path.dropFirst(package.path.count + 1)), $0) }
            }
    }

    func testNoStudioNameIsInANameLivenCarries() throws {
        var names: [(what: String, name: String)] = []
        names += MotionCatalog.builtIn.map { ("move", $0.name) }
        names += BehaviorCatalog.builtIn.map { ("behavior", $0.name) }
        names += Curve.names.map { ("curve", $0) }
        names += Style.underlayMaterials.keys.map { ("material", $0) }
        names += BuiltInCastMembers.names.map { ("cast member", $0) }
        XCTAssertFalse(BuiltInCastMembers.names.isEmpty, "the built-in cast is found")
        XCTAssertFalse(Style.underlayMaterials.isEmpty, "the materials are found")
        for entry in names {
            // A name is a word or words joined by hyphens: match it with its hyphens read as spaces too.
            let spelled = entry.name.replacingOccurrences(of: "-", with: " ")
            XCTAssertEqual(found(in: entry.name) + found(in: spelled), [], "the \(entry.what) `\(entry.name)`")
        }
    }

    func testNoStudioNameIsInAnExampleOrAReel() throws {
        let files = try texts(under: "Examples") + texts(under: "reels")
        XCTAssertGreaterThan(files.count, 20, "the examples and reels are found")
        for file in files {
            XCTAssertEqual(found(in: file.text), [], file.path)
        }
    }

    func testTheListCatchesWhatItIsFor() {
        XCTAssertEqual(found(in: "a mouse called mickey"), ["Mickey"])
        XCTAssertEqual(found(in: "made at PIXAR"), ["Pixar"])
        XCTAssertEqual(found(in: "a goofball and a dumbbell"), [], "a name inside another word is not a match")
    }
}
