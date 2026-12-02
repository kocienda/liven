// The state a scene window's canvas shows. The canvas shows one picture at a time: the scene in time, at the
// playhead, or one state by name, `[state.<name>]`, drawn as `liven still --state` draws it whatever the playhead
// says. Rest is the scene in time, and Play returns to it. The Property Inspector's States section lists Rest and then
// each state in the order the file writes them; a double-click on a go's marker chooses the state it goes to. A state
// taken out of the file, or renamed there, while it is chosen leaves the canvas on Rest. A cast member has no states.

import Foundation
import LivenKit

public enum StateChoice {
    /// What the States section calls the scene in time, which is the state `rest`.
    public static let rest = "Rest"

    /// One row of the States section: its title, and the state it chooses, nil for Rest.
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

    /// What the States section lists: Rest, then each state.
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
        "State \u{201C}\(state)\u{201D}: what you change here is kept in [state.\(state)]. Play or Rest returns to the movie in time."
    }

    /// Whether a window has the States section: a scene with a file to write states into, not a cast member or a pile.
    public static func offered(file: SceneFile?, isCastMember: Bool, isPile: Bool) -> Bool {
        file != nil && !isCastMember && !isPile
    }

    /// Whether a window has the Editor Header, the strip its Stage and Script share: any scene's, since any scene has
    /// both editors, and never a cast member's, which has no Script.
    public static func headed(isCastMember: Bool) -> Bool { !isCastMember }

    /// Whether the Editor Header offers the Storyboard as its third editor, and Window ▸ Storyboard takes a choice: a
    /// scene's window whose scene is a breakdown, since a storyboard is a breakdown's shots as boards.
    public static func storyboarded(isCastMember: Bool, breakdown: Bool) -> Bool { !isCastMember && breakdown }

    /// Whether the States section takes a choice: while the Stage is the editor that is up and a scene is drawn on
    /// it, `script` saying another editor is up. Under the Script or the Storyboard it stays where it is, dimmed.
    public static func live(drawn: Bool, script: Bool) -> Bool { drawn && !script }

    /// The state whose picture the Stage shows, which the Editor Header's tint and band say: the one chosen, where the
    /// window has states and takes a choice now; nil at Rest and under the Script.
    public static func shown(_ chosen: String?, offered: Bool, live: Bool) -> String? { offered && live ? chosen : nil }

    /// The row of `items` the States section selects for `chosen`: its state's, else Rest's.
    public static func row(of chosen: String?, in items: [Item]) -> Int { items.firstIndex { $0.state == chosen } ?? 0 }

    /// What the States section's header says while it is closed: the state chosen, or Rest.
    public static func detail(_ chosen: String?) -> String { chosen ?? rest }

    /// Whether a row's name can be renamed in place: a state's can, Rest's cannot, being the scene as written.
    public static func renames(_ item: Item) -> Bool { item.state != nil }
}
