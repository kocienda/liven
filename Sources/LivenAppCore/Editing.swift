// The one path every change the app makes to a scene goes through. A change is a set of `SceneFile` edits, made on
// the file as the app holds it and saved at once with the guarded save, so there is no unsaved state: what an editor
// or a model reads is what the canvas shows. While a drag is under way the edits are made on a copy and drawn without
// saving (`preview`). A save the file refuses because somebody else changed it is made again on what is there if the
// places it names are still there, and otherwise dropped, saying why. Each saved change is one undo step, which puts
// back the text the change replaced by the same guarded save; an undo is never made again on a file that changed.

import Foundation
import LivenKit

/// A change to a scene: its name, as Undo shows it, the places in the file it needs to be there, and the edits.
public struct Edit {
    public let name: String
    /// What must still be in the file for the edits to be made on a version somebody else saved: the shapes and
    /// tables the edits change keys of. A key the edits add is not listed, since it may not be there yet.
    public let needs: [SceneFile.Address]
    public let make: (inout SceneFile) throws -> Void
    /// For an edit that moves, sizes or turns the things it `needs` as a gesture on the Stage would: that gesture,
    /// by which the Stage sets them down at once, before the edit is read.
    public var gesture: Gesture?

    public init(_ name: String, needs: [SceneFile.Address] = [], make: @escaping (inout SceneFile) throws -> Void) {
        self.name = name
        self.needs = needs
        self.make = make
    }
}

/// One saved change, as Undo needs it: the text before and after. Undoing it saves `before` over `after`; the step
/// that undoes is itself a step, the other way round, which is how Redo works.
public struct UndoStep: Equatable {
    public let name: String
    public let before: String
    public let after: String

    public init(name: String, before: String, after: String) {
        self.name = name
        self.before = before
        self.after = after
    }

    public var reversed: UndoStep { UndoStep(name: name, before: after, after: before) }
}

/// What came of a change.
public enum EditResult {
    /// Saved over the file as it was held. The file is the one now on disk.
    case saved(SceneFile, UndoStep)
    /// The file had been changed by somebody else; the change was made again on what is there and saved. Every
    /// earlier undo step describes a file that no longer exists.
    case reapplied(SceneFile, UndoStep)
    /// The file had been changed by somebody else and the change no longer fits it, or could not be saved: nothing
    /// was written. The file is what is there now (nil when it is gone or does not read), and the reason is for the
    /// window's toasts. Every earlier undo step is void.
    case dropped(SceneFile?, String)
    /// The edits left the text as it was: nothing to save, and no undo step.
    case unchanged
    /// The edits could not be made on the file as held, or what they make does not draw: nothing was written.
    case refused(String)
}

public enum Editing {
    /// The edits made on a copy of `held`, for drawing a drag before it is saved.
    public static func preview(_ edit: Edit, on held: SceneFile) throws -> SceneFile {
        var file = held
        try edit.make(&file)
        return file
    }

    /// The change made on `held` and saved. `check` is asked of the file the edits make before it is written, and a
    /// throw refuses it (the app draws it there: a change that does not draw is not saved). With `reapply` false, a
    /// file changed under the change drops it rather than making it again; an undo says false.
    public static func perform(_ edit: Edit, on held: SceneFile, reapply: Bool = true, check: (SceneFile) throws -> Void = { _ in }) -> EditResult {
        var file = held
        do {
            try edit.make(&file)
            if file.text == held.text { return .unchanged }
            try check(file)
        } catch {
            return .refused("\(error)")
        }
        do {
            try file.save()
            return .saved(file, UndoStep(name: edit.name, before: held.text, after: file.text))
        } catch is SceneFile.ChangedOnDisk {
            return again(edit, at: held.url, reapply: reapply, check: check)
        } catch {
            return .refused("\(error)")
        }
    }

    /// The step undone: `before` put back over `after`, by the same guarded save. It is never made again on a file
    /// that changed, since its text describes the file as it was.
    public static func undo(_ step: UndoStep, on held: SceneFile, check: (SceneFile) throws -> Void = { _ in }) -> EditResult {
        let edit = Edit("Undo \(step.name)") { try $0.setText(step.before) }
        switch perform(edit, on: held, reapply: false, check: check) {
        case .saved(let file, _): return .saved(file, step.reversed)
        case let other: return other
        }
    }

    /// The file at `url` read again after a save it refused, and the change made on it if the places it needs are
    /// all still there.
    static func again(_ edit: Edit, at url: URL?, reapply: Bool, check: (SceneFile) throws -> Void) -> EditResult {
        guard let url else { return .refused("no file to save to") }
        let fresh: SceneFile
        let renamed: Upgrade.Report
        do { (fresh, renamed) = try SceneFile.upgraded(contentsOf: url) } catch {
            return .dropped(nil, "\(edit.name) was not saved: \(url.lastPathComponent) changed and does not read now (\(error))")
        }
        // A file that came back in old names is never edited before its upgrade is offered.
        guard renamed.isEmpty else {
            return .dropped(nil, "\(edit.name) was not saved: \(url.lastPathComponent) changed and is written in old names; it will be offered for upgrade")
        }
        guard reapply else {
            return .dropped(fresh, "\(edit.name) was not saved: \(url.lastPathComponent) changed since it was read")
        }
        if let missing = edit.needs.first(where: { fresh.value(at: $0) == nil }) {
            return .dropped(fresh, "\(edit.name) was not saved: \(url.lastPathComponent) changed, and has no `\(missing)` now")
        }
        var file = fresh
        do {
            try edit.make(&file)
            if file.text == fresh.text { return .dropped(fresh, "\(edit.name) was not saved: \(url.lastPathComponent) changed, and already says it") }
            try check(file)
            try file.save()
        } catch {
            return .dropped(fresh, "\(edit.name) was not saved: \(url.lastPathComponent) changed, and the change does not fit it now (\(error))")
        }
        return .reapplied(file, UndoStep(name: edit.name, before: fresh.text, after: file.text))
    }

    /// What a change seen on disk means to a document holding `held`, the file as it last read or saved it. The
    /// scene's own file holding the same text is the app's own save coming back, which changes nothing; with a
    /// change to another file the drawing is made again and the undo steps stand; a scene file that says anything
    /// else was changed by somebody else, which voids them.
    public static func seen(sceneOnDisk: String?, held: SceneFile?, othersChanged: Bool) -> Seen {
        seen(sceneOnDisk: sceneOnDisk, read: held?.text, othersChanged: othersChanged)
    }

    /// The same, for a document that holds `read`, the scene file's text as it last read it, whether or not it
    /// drew: a scene that does not read, whose other files change, still holds the text it was read with.
    public static func seen(sceneOnDisk: String?, read: String?, othersChanged: Bool) -> Seen {
        guard let read, let sceneOnDisk, sceneOnDisk == read else { return .outside }
        return othersChanged ? .others : .nothing
    }

    public enum Seen: Equatable {
        /// The app's own save: nothing to do.
        case nothing
        /// A style, cast member, picture or bindings file changed, and the scene file did not: draw again, keep undo.
        case others
        /// The scene file changed under the app: read it again, and clear undo.
        case outside
    }
}
