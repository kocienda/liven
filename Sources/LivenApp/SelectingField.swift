import AppKit

/// A field whose first click selects all it holds, so typing or dictating replaces it, as a rename in the Finder
/// does; a click in it while it is being typed in places the caret as in any field.
class SelectingField: NSTextField {
    override func mouseDown(with event: NSEvent) {
        guard currentEditor() == nil, isEditable, isEnabled, let window else {
            super.mouseDown(with: event)
            return
        }
        // A field made first responder selects its whole text.
        if window.makeFirstResponder(self) { currentEditor()?.selectAll(nil) }
    }
}
