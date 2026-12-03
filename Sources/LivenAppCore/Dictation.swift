// Edit ▸ Start Dictation, the one key that dictates into whatever text has the keys, and Duplicate's key beside it.
// The app builds its item from this, so its words, its key and when it is offered are said where a test can read them.

import Foundation

public enum Dictation {
    /// The item's title while macOS dictation is not running, and while it is.
    public static func title(dictating: Bool) -> String { dictating ? "Stop Dictation" : "Start Dictation" }

    /// The key pressed with Command alone: ⌘D, which every text in the app dictates into.
    public static let key = "d"

    /// Edit ▸ Duplicate's key, pressed with Command and Shift, ⇧⌘D, so ⌘D always dictates.
    public static let duplicateKey = "d"

    /// The default that keeps AppKit from adding its own Start Dictation… to the Edit menu, registered at launch so
    /// the menu holds one dictation item, the app's.
    public static let disabledSystemItem = "NSDisabledDictationMenuItem"

    /// Offered while dictation runs, so it can always be stopped, and else only while a text that can be typed in
    /// has the keys.
    public static func enabled(textHasKeys: Bool, dictating: Bool) -> Bool { dictating || textHasKeys }

    /// What AppKit's text input posts as dictation starts and as it ends, however it ends: the item's Stop, the
    /// dictation key, Escape, or the text losing the keys. AppKit names them privately, so the app also keeps its own
    /// note of what it asked for.
    public static let startedNotification = "_NSTextInputContextDictationDidStartNotification"
    public static let endedNotification = "_NSTextInputContextDictationDidEndNotification"
}
