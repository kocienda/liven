// The parts of a scene's window, named as Macromedia Director named its windows, which the Window menu lists and
// brings forward: the Stage the scene plays on, the Script written in its place, the Storyboard, a movie's shots as a
// grid of boards in the same place, the Audition, cast members drawn as they were and as they are, the Control Panel (the toolbar's
// transport), the Cast, the Shots tab, which is Liven's own and has no key of Director's, the Score, the Property
// Inspector and the Library Palette. Liven holds them all in one window, so choosing one shows it there and sends it
// nothing else; the keys are Director's where it had one, and the Storyboard's and the Audition's the next free numbers after the Score's.

/// One part of a scene's window, in the order the Window menu lists them.
public enum WindowPart: Int, CaseIterable, Sendable {
    /// Where the scene plays and is edited.
    case stage
    /// The scene's script, written in the Stage's place.
    case script
    /// A movie's shots as a grid of boards, in the Stage's place.
    case storyboard
    /// Cast members on audition, each drawn as it was and as it is, in the Stage's place.
    case audition
    /// The toolbar's transport: play, step and loop.
    case controlPanel
    /// The sidebar's Cast tab.
    case cast
    /// The sidebar's Shots tab: the scene's shots.
    case shots
    /// The timeline under the Stage, expanded.
    case score
    /// The inspector down the window's right side.
    case propertyInspector
    /// The top of the inspector, where the selected sprite's sections begin, among them In Each Frame's behaviors and the library's to add.
    case libraryPalette

    public var title: String {
        switch self {
        case .stage: return "Stage"
        case .script: return "Script"
        case .storyboard: return "Storyboard"
        case .audition: return "Audition"
        case .controlPanel: return "Control Panel"
        case .cast: return "Cast"
        case .shots: return "Shots"
        case .score: return "Score"
        case .propertyInspector: return "Property Inspector"
        case .libraryPalette: return "Library Palette"
        }
    }

    /// The key it is chosen by with Command, Director's own for the five it numbered; none for the rest.
    public var key: String {
        switch self {
        case .stage: return "1"
        case .script: return "0"
        case .controlPanel: return "2"
        case .cast: return "3"
        case .score: return "4"
        case .storyboard: return "5"
        case .audition: return "6"
        case .shots, .propertyInspector, .libraryPalette: return ""
        }
    }
}
