import Foundation
import LivenKit
import XCTest

/// Tooled, retired from the carried styles to the preset `Presets/tooled/`: its style folder as a library's styles
/// folder holds it once the preset is installed. The engine's tests keep the same helper.
enum TooledPreset {
    static let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    /// The preset's styles folder, which a load is handed as its `styles`.
    static let styles = package.appendingPathComponent("Presets/tooled/styles", isDirectory: true)
    /// Its look's file, which a movie names by path to be drawn in Tooled with no styles folder given.
    static let file = styles.appendingPathComponent("tooled/style.toml")
    /// What a movie's `[style] name` writes to be drawn in Tooled.
    static var name: String { file.path }
    /// The preset's style folder.
    static var folder: StyleFolder {
        get throws { try XCTUnwrap(StyleFolder(url: styles.appendingPathComponent("tooled", isDirectory: true))) }
    }
}
