// The state a scene window's canvas shows. The canvas shows one picture at a time: the scene in time, at the
// playhead, or one state by name, `[state.<name>]`, drawn as `liven still --state` draws it whatever the playhead
// says. Rest is the scene in time, and Play returns to it. The State control at the right of the Editor Header lists Rest and then
// each state in the order the file writes them; a double-click on a go's marker chooses the state it goes to. A state
// taken out of the file, or renamed there, while it is chosen leaves the canvas on Rest. A cast member has no states.

import Foundation
import LivenKit

public enum StateChoice {
    /// What the control calls the scene in time, which is the state `rest`.
    public static let rest = "Rest"

    /// One item of the control: its title, and the state it chooses, nil for Rest.
    public struct Item: Equatable {
        public let title: String
        public let state: String?

        public init(title: String, state: String?) {
            self.title = title
            self.state = state
        }
    }

    /// The states the file writes, in the order it writes them. `rest` is never one: it is the scene as written.
    public static func states(in file: SceneFile?) -> [String] {
        guard let file, let names = file.keys(at: SceneFile.Address([.key("state")])) else { return [] }
        return names.filter { $0 != "rest" }
    }

    /// What the control offers: Rest, then each state.
    public static func items(in file: SceneFile?) -> [Item] {
        [Item(title: rest, state: nil)] + states(in: file).map { Item(title: $0, state: $0) }
    }

    /// The state chosen as it stands against the file now: one the file no longer writes is Rest, as is `rest`.
    public static func resolved(_ chosen: String?, in file: SceneFile?) -> String? {
        guard let chosen, chosen != "rest", states(in: file).contains(chosen) else { return nil }
        return chosen
    }

    /// What a double-click on the `k`th go's marker chooses: the state it goes to, nil for a go to `rest`, a go to
    /// a use's pose, which is the cast member's and no state of the scene, or one the file does not write.
    public static func chosen(byGo k: Int, in file: SceneFile) -> String? {
        if let at = Goes.address(k, in: file), file.value(at: at + "use") != nil { return nil }
        return resolved(Goes.state(of: k, in: file), in: file)
    }

    /// What the band in the Editor Header says while a state is chosen.
    public static func band(_ state: String) -> String {
        "State \u{201C}\(state)\u{201D}: what you change here is kept in [state.\(state)]. Play or Rest returns to the scene in time."
    }

    /// Whether a window shows the State control: a scene with a file to write states into, not a cast member.
    public static func offered(file: SceneFile?, isCastMember: Bool, isPile: Bool) -> Bool {
        file != nil && !isCastMember && !isPile
    }

    /// Whether a window has the Editor Header, the strip its Stage and Script share: any scene's, since any scene has
    /// both editors, and never a cast member's, which has no Script.
    public static func headed(isCastMember: Bool) -> Bool { !isCastMember }

    /// Whether the State control takes a choice: while the Stage is the editor that is up and a scene is drawn on
    /// it. Under the Script it stays where it is, dimmed.
    public static func live(drawn: Bool, script: Bool) -> Bool { drawn && !script }
}
