// A scene's gos on the timeline: each `[[go]]` is a marker on the ruler, labeled with the state it goes to, and the
// moves it makes are bars on the rows of the things it moves, labeled with that state. Selected, a go is removed by
// Delete and moved by the arrows or a drag of its marker, its `at` in the terms it is written in, as a still's is: a
// number stays a number, and a go on a beat keeps the beat and changes the offset. Its moves are not dragged, since
// they are where the go and the state put them: the go is moved on the ruler, and the state by choosing it in the States section and moving the thing there.

import Foundation
import LivenKit

public enum Goes {
    /// Where the file writes the `k`th go: `go[k]` in an array of tables, `go` for a lone `[go]` table. Nil where the
    /// file has no such go.
    public static func address(_ k: Int, in file: SceneFile) -> SceneFile.Address? {
        if let list = file.values["go"] as? [Any] {
            return list.indices.contains(k) ? SceneFile.Address([.key("go"), .index(k)]) : nil
        }
        if file.values["go"] is [String: Any], k == 0 { return SceneFile.Address([.key("go")]) }
        return nil
    }

    /// The state the `k`th go goes to, as the file writes it.
    public static func state(of k: Int, in file: SceneFile) -> String? {
        address(k, in: file).flatMap { file.value(at: $0 + "to") as? String }
    }

    /// What a marker says: `→ focus`, or for a go to a use's pose, `→ folder-b: open`. A go that sets its use's face
    /// says the expression, `→ ann: worried`, after the pose where it goes to one too, `→ ann: wave, worried`; one
    /// that writes `face` or `head` alone says `face`. The params a go eases come last, `→ hand: point, curl`, and a
    /// go that eases params alone says them alone, `→ m: walk`. `posed` is whether the go writes `to`.
    public static func label(_ go: SceneSchedule.Go, posed: Bool = true) -> String {
        let said = ([posed || (go.face == nil && go.params.isEmpty) ? go.state : nil, go.face].compactMap { $0 } + go.params).joined(separator: ", ")
        return "\u{2192} \(go.use.map { "\($0): " } ?? "")\(said)"
    }

    /// The marker's words for a go as `file` writes it.
    public static func label(_ go: SceneSchedule.Go, in file: SceneFile?) -> String {
        label(go, posed: file.map { state(of: go.index, in: $0) != nil } ?? true)
    }

    /// Why a move a go made does not drag: the go and its state put it where it is, so the go is moved on the ruler
    /// and the place in the state, by choosing it and moving the thing on the canvas.
    public static func refusal(_ k: Int, in file: SceneFile) -> Placing.Refusal {
        let at = address(k, in: file)?.description ?? "go[\(k)]"
        guard let state = state(of: k, in: file) else {
            // A go with no `to` sets a face: its moves are the face's, and there is no state to choose.
            let expression = address(k, in: file).flatMap { file.value(at: $0 + "expression") as? String }
            let what = expression.map { "the expression \u{201C}\($0)\u{201D}" } ?? "the face it sets"
            return Placing.Refusal(message: "A move made by `\(at)` to \(what): move the go on the ruler")
        }
        return Placing.Refusal(message: "A move made by `\(at)`: move the go on the ruler, or choose “\(state)” in the States section and move the thing there")
    }

    /// Remove Go: the `k`th `[[go]]` taken out of the file, with its note.
    public static func remove(_ k: Int, in file: SceneFile) -> Result<Edit, Placing.Refusal> {
        guard let at = address(k, in: file) else { return .failure(Placing.Refusal(message: "The file has no `go[\(k)]`")) }
        if at.steps.count == 1 {
            // A lone `[go]` table is removed key by key, and its header with the last.
            return .success(Edit("Remove Go", needs: [at]) { file in
                for key in ((file.value(at: at) as? [String: Any]) ?? [:]).keys.sorted() { try file.remove(at: at + key) }
                if file.value(at: at) != nil { try file.remove(at: at) }
            })
        }
        return .success(Edit("Remove Go", needs: [at]) { try $0.remove(at: at) })
    }

    /// Move Go: the go `delta` seconds later, in the terms its `at` is written in, not before 0.
    public static func move(_ k: Int, by delta: Double, in file: SceneFile) -> Result<Edit, Placing.Refusal> {
        guard let go = address(k, in: file) else { return .failure(Placing.Refusal(message: "The file has no `go[\(k)]`")) }
        return Stills.move(at: go + "at", by: delta, in: file, title: "Move Go",
                           unread: "`\(go)` is timed to something the file does not write: change it in the text")
    }
}
