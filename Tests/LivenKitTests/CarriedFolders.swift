import XCTest
@testable import LivenKit

extension XCTestCase {
    /// Skips a test about one manner's own rules where its carried folder is gone, as it is when
    /// `StyleFolder.rootVariable` names a copy of the carried styles with that folder taken out.
    func requireCarried(_ names: String...) throws {
        for name in names {
            try XCTSkipUnless(StyleFolder.carried.contains { $0.name == name }, "the carried `\(name)` folder is gone")
        }
    }
}

/// Tooled, retired from the carried styles to the preset `Presets/tooled/`: its style folder as a library's styles
/// folder holds it once the preset is installed. The tests of what the engine does with a light edge, a core, a
/// wobble and a style that casts no shadow draw in it, as a movie in a library holding it would.
enum TooledPreset {
    static let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    /// The preset's styles folder, which a load is handed as its `styles`.
    static let styles = package.appendingPathComponent("Presets/tooled/styles", isDirectory: true)
    /// Its look's file, which a movie names by path to be drawn in Tooled with no styles folder given.
    static let file = styles.appendingPathComponent("tooled/style.toml")
    /// What a movie's `[style] name` writes to be drawn in Tooled.
    static var name: String { file.path }
    /// Tooled's look, as a library holding the preset loads it.
    static func style(overrides: [String: Any] = [:]) throws -> Style {
        try Style.load(name: "tooled", dir: styles, overrides: overrides)
    }
    /// The preset's style folder.
    static var folder: StyleFolder {
        get throws { try XCTUnwrap(StyleFolder(url: styles.appendingPathComponent("tooled", isDirectory: true))) }
    }
}
