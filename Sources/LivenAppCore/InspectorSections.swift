// The Property Inspector's sections: one accordion of today's titled panes, the selection's first and then the
// scene's, each shown only where it applies and keeping its place in the one order where it does not. Which sections
// a window and a selection have, their titles, the order they start in and which start closed are said here, with no
// window; `InspectorView` lays them out in Underling's accordion, which keeps the user's order and what is closed.

/// One section of the inspector. The raw value is the identifier the accordion keeps its arrangement under, so it
/// never changes once written.
public enum InspectorSection: String, CaseIterable, Sendable {
    /// One shape's own fields, titled by its kind; several things' shared fields.
    case fields
    /// A text's face, case, tracking and alignment.
    case font
    /// Several things placed, sized and turned together.
    case arrange
    case position
    case size
    case rotate
    /// A group's or a cast member's use's `clock`.
    case clock
    /// A lone thing's `frame` formulas and behaviors.
    case inEachFrame = "in-each-frame"
    /// The params a cast member's use hands in.
    case params
    /// A sprite's face: its expression, each part's state, its gaze and its head's tilt. In a cast member's window and
    /// in the Audition, the face the member is drawn wearing, set only to look at.
    case face
    case acts
    case note
    /// Rest and the scene's states, the one the Stage shows chosen.
    case states
    /// The scene's size, rate, end and style.
    case document
    /// The markers the Score draws under its time, one row each.
    case markers
    case stills
    case data
    case references
    /// A pile's cells and tray.
    case cells
    /// The look the scene is drawn in, its inner heads kept inside it.
    case style
    /// A cast member's window: the ground and the form it is shown in.
    case view
    /// A cast member's window: the params it declares.
    case castMemberParams = "cast-member-params"

    /// The section's title. `fields` is titled by what is selected (`title(kind:)`); this is its title for several.
    public var title: String {
        switch self {
        case .fields: return "Shared"
        case .font: return "Font"
        case .arrange: return "Arrange"
        case .position: return "Position"
        case .size: return "Size"
        case .rotate: return "Rotate"
        case .clock: return "Clock"
        case .inEachFrame: return "In Each Frame"
        case .params, .castMemberParams: return "Params"
        case .face: return "Face"
        case .acts: return "Acts"
        case .note: return "Note"
        case .states: return "States"
        case .document: return "Document"
        case .markers: return "Markers"
        case .stills: return "Stills"
        case .data: return "Data"
        case .references: return "References"
        case .cells: return "Cells"
        case .style: return "Style"
        case .view: return "View"
        }
    }

    /// The title of one shape's own fields: its kind, capitalized (Text, Rect, Path).
    public static func title(kind: String) -> String { kind.prefix(1).uppercased() + kind.dropFirst() }
}

/// Which sections show for a window and its selection, and how the list starts.
public enum InspectorSections {
    /// The window the inspector is in.
    public enum Window: Equatable, Sendable {
        /// A scene of shapes, read from a file Liven writes.
        case scene
        /// A pile: a scene of windows and the cells they are drawn from.
        case pile
        /// A `.json` scene, which has no file to write through.
        case json
        /// A cast member's file opened as a document.
        case castMember
    }

    /// What is selected, as the sections are chosen by it.
    public enum Selected: Equatable, Sendable {
        case nothing
        /// One shape, by its kind.
        case shape(kind: String)
        case group
        /// One cast member's use; `params` whether it hands any in, `face` whether its member wears a face.
        case castMemberUse(params: Bool, face: Bool = false)
        /// More than one thing; `shared` whether they share any fields.
        case several(shared: Bool)
    }

    /// How a section that applies is shown.
    public enum Presence: Equatable, Sendable {
        case shown
        /// Shown, and taking no choice: States while the Script is up.
        case dimmed
    }

    /// What decides the sections, as the window knows it.
    public struct Situation: Equatable, Sendable {
        public var window: Window
        public var selected: Selected
        /// Whether the scene opened, so it has a drawing to say anything about.
        public var opened: Bool
        /// Whether the scene names any stills.
        public var stills: Bool
        /// Whether the scene draws from any data.
        public var data: Bool
        /// `StateChoice.offered` for the window.
        public var statesOffered: Bool
        /// `StateChoice.live` for the window.
        public var statesLive: Bool
        /// Whether a member is shown alone wearing a face that can be set to look at: a cast member's window showing
        /// its full form, or the Audition with a row selected whose member wears a face.
        public var looking: Bool

        public init(window: Window, selected: Selected = .nothing, opened: Bool = true, stills: Bool = false,
                    data: Bool = false, statesOffered: Bool = false, statesLive: Bool = false, looking: Bool = false) {
            self.window = window
            self.selected = selected
            self.opened = opened
            self.stills = stills
            self.data = data
            self.statesOffered = statesOffered
            self.statesLive = statesLive
            self.looking = looking
        }
    }

    /// Every section in the order the list starts in: the selection's, then the scene's, then a cast member's window's.
    public static let order: [InspectorSection] = [
        .fields, .font, .arrange, .position, .size, .rotate, .clock, .inEachFrame, .params, .face, .acts, .note,
        .states, .document, .markers, .stills, .data, .references, .cells, .style,
        .view, .castMemberParams,
    ]

    /// The sections that start closed; every other starts open.
    public static let closed: Set<InspectorSection> = [.clock, .inEachFrame, .markers, .data, .references, .cells]

    /// The sections that apply, each with how it shows; a section not here is hidden and keeps its place.
    public static func shown(_ s: Situation) -> [InspectorSection: Presence] {
        var shown = Set(selection(s))
        if s.looking { shown.insert(.face) }
        switch s.window {
        case .castMember:
            shown.formUnion([.view, .castMemberParams])
        case .scene, .pile, .json:
            shown.insert(.document)
            shown.insert(.style)
            // A scene's window lists its markers with none too, since the section's plus is how a first is made.
            shown.insert(.markers)
            if s.stills { shown.insert(.stills) }
            if s.opened {
                shown.insert(.references)
                if s.data { shown.insert(.data) }
            }
            if s.window == .pile, s.opened { shown.insert(.cells) }
        }
        var presence = Dictionary(uniqueKeysWithValues: shown.map { ($0, Presence.shown) })
        // State stays the Stage's: no States where the window cannot have one, and dimmed where it takes no choice.
        if s.statesOffered { presence[.states] = s.statesLive ? .shown : .dimmed }
        return presence
    }

    /// The sections shown, in the order the list starts in.
    public static func listed(_ s: Situation) -> [InspectorSection] {
        let shown = shown(s)
        return order.filter { shown[$0] != nil }
    }

    /// The selection's sections.
    private static func selection(_ s: Situation) -> [InspectorSection] {
        let placed: [InspectorSection] = [.position, .size, .rotate]
        switch s.selected {
        case .nothing:
            return []
        case .shape(let kind):
            let fields: [InspectorSection] = ShapeFields.of(kind).isEmpty ? [] : [.fields]
            // A cast member's file sets a text's face among its fields, as a param may hold it.
            let font: [InspectorSection] = kind == "text" && s.window != .castMember ? [.font] : []
            return fields + font + placed + [.inEachFrame, .acts, .note]
        case .group:
            return placed + [.clock, .inEachFrame, .acts, .note]
        case .castMemberUse(let params, let face):
            return placed + [.clock, .inEachFrame] + (params ? [.params] : []) + (face ? [.face] : []) + [.acts, .note]
        case .several(let shared):
            // Several things have no one list of acts and no one note.
            return (shared ? [.fields] : []) + [.arrange]
        }
    }
}
