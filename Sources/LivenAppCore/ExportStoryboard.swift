// File ▸ Export Storyboard…: a breakdown's storyboard saved as one picture, the engine's sheet that `liven storyboard`
// writes too. The scene is the one as edited, loaded as Export Shots… loads it (`ExportShots.loader`), with the camera's
// cards on, since a camera shot's board is its card; a breakdown with a broken shot is refused with that shot's reason,
// as every export from the window refuses one (`SceneLoad.exportable`).

import CoreGraphics
import Foundation
import LivenKit

public enum ExportStoryboard {
    public static let title = "Export Storyboard…"

    /// The name the panel offers: `<scene>.storyboard.png`, the name `liven storyboard` writes beside a scene.
    public static func fileName(scene: String) -> String { "\(scene).storyboard.png" }

    /// The sheet of the scene `text`, as edited, from its file at `url`. Nothing is written; a scene that is no
    /// breakdown, or one with a broken shot, is refused here.
    public static func sheet(text: String, at url: URL, options: OpenOptions) throws -> CGImage {
        let drawing = try ExportShots.loader(options, scene: url)(text, url, true)
        guard let storyboard = drawing.storyboard else {
            throw LivenError("`\(url.lastPathComponent)` has no breakdown, so no storyboard: add `[shot.<name>]` tables")
        }
        return try drawing.storyboardSheet(title: StoryboardSheet.title(file: url.lastPathComponent, storyboard: storyboard, until: drawing.until))
    }

    /// The sheet of the scene written as a PNG at `out`.
    public static func write(text: String, at url: URL, options: OpenOptions, to out: URL) throws {
        try writePNG(sheet(text: text, at: url, options: options), to: out)
    }
}
