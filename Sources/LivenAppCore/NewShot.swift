// New Shot: one command, on ⌘Return, in the Score menu, the Script's context menu and the toolbar, that does what fits
// the editor that is up. In the Script it makes a shot at the caret (`ScriptHeads.newShot`), in a movie with no shots
// the first; on the Stage, in the Score and in the Storyboard it splits a shot at the playhead, as Split at Playhead
// does. These are its rules that need no window: when it is offered, and where its toolbar item goes in an
// arrangement the toolbar saved before the item existed.

import Foundation

public enum NewShot {
    /// The command's title, everywhere it is offered.
    public static let title = "New Shot"

    /// New Silent Shot's title: a `graphic` shot of three seconds in a pause, which takes no words
    /// (`ShotsEditing.add`, and in the Script `ScriptHeads.newSilentShot`). Its chord is ⇧⌘Return.
    public static let silentTitle = "New Silent Shot"

    /// Whether New Silent Shot is offered: in a movie that reads and is no cast member; in the Script only where the
    /// movie has shots, since it stands between two of them, and elsewhere also as a movie's first shot.
    public static func silentEnabled(inScript: Bool, reads: Bool, hasFile: Bool, isCastMember: Bool, hasShots: Bool) -> Bool {
        guard reads, hasFile, !isCastMember else { return false }
        return hasShots || !inScript
    }

    /// Whether New Shot is offered: in a movie that reads and is no cast member, in the Script always, since it makes a
    /// movie's first shot there, and in the other editors where there is a movie with shots to split.
    public static func enabled(inScript: Bool, reads: Bool, hasFile: Bool, isCastMember: Bool, hasShots: Bool) -> Bool {
        guard reads, hasFile, !isCastMember else { return false }
        return inScript || hasShots
    }

    /// The defaults key that says the toolbar item has been put into a saved arrangement once, so a user who then
    /// takes it out is not overruled.
    public static let toolbarKey = "toolbarNewShotOffered"

    /// Where the toolbar's New Shot item goes in an arrangement saved before it existed: after the last of Insert's
    /// items the arrangement holds, else at its end. Nil where nothing is to be done: it was offered once already,
    /// there is no saved arrangement (the default set holds the item), or the arrangement holds it.
    public static func insertion(saved: [String]?, item: String, after insert: [String], offered: Bool) -> Int? {
        guard !offered, let saved, !saved.contains(item) else { return nil }
        guard let last = saved.lastIndex(where: insert.contains) else { return saved.count }
        return last + 1
    }
}
