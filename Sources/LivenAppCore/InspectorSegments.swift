// Which of the inspector's three panes shows, as Keynote's Format, Animate and Document: chosen in the window's toolbar,
// and moved by the selection. With nothing selected only Document is offered, and shows. Selecting something shows
// Format, unless Acts was the segment last chosen while something was selected, which is kept; selecting nothing again
// goes back to Document. Choosing a segment is the user's, and stands until the selection next changes.

/// One of the inspector's panes.
public enum InspectorSegment: Int, CaseIterable, Sendable {
    /// What is selected: its fields, where it stands, its note; everything but its acts.
    case format
    /// The acts of what is selected.
    case acts
    /// The document: its fields and stills, and its style (a cast member's window: its params).
    case document

    public var title: String {
        switch self {
        case .format: return "Format"
        case .acts: return "Acts"
        case .document: return "Document"
        }
    }
}

/// The segment shown, and what the selection moving does to it.
public struct InspectorSegments: Equatable, Sendable {
    /// The segment that shows.
    public private(set) var shown: InspectorSegment = .document
    /// Whether something is selected, as last told.
    public private(set) var selecting = false
    /// Whether Acts was the segment last chosen while something was selected: the next selection shows it too.
    public private(set) var keepsActs = false

    public init() {}

    /// Whether a segment can be chosen: Format and Acts only while something is selected.
    public func offers(_ segment: InspectorSegment) -> Bool {
        segment == .document || selecting
    }

    /// The selection changed: to something, which shows Format or the kept Acts; or to nothing, which shows Document.
    public mutating func selected(_ something: Bool) {
        selecting = something
        shown = !something ? .document : keepsActs ? .acts : .format
    }

    /// A segment chosen in the toolbar. One not offered is refused; one chosen while something is selected says
    /// whether the next selection keeps Acts.
    public mutating func choose(_ segment: InspectorSegment) {
        guard offers(segment) else { return }
        shown = segment
        if selecting { keepsActs = segment == .acts }
    }
}
