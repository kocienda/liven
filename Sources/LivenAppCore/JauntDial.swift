import Foundation
import LivenKit

/// The jaunt dial's slider: its travel from 0 to 1 weighted so the first half covers 0 to 0.5, where a manner's
/// setting lies, and the second half 0.5 to 2. The field beside it takes the number itself, 0 to 2.
public enum JauntDial {
    /// The jaunt at a slider's `travel`, 0 to 1: the travel itself up to a half, then three times as fast.
    public static func jaunt(at travel: Double) -> Double {
        let p = min(max(travel, 0), 1)
        return p <= 0.5 ? p : 0.5 + (p - 0.5) * 3
    }

    /// The travel at which the slider shows `jaunt`, the inverse of `jaunt(at:)`.
    public static func travel(of jaunt: Double) -> Double {
        let j = min(max(jaunt, 0), 2)
        return j <= 0.5 ? j : 0.5 + (j - 0.5) / 3
    }

    /// A jaunt as written: held to 0 to 2 and cut to two places, as the field shows it.
    public static func written(_ jaunt: Double) -> Double {
        (min(max(jaunt, 0), 2) * 100).rounded() / 100
    }
}

public extension ShapeFields {
    /// How far past true a thing moves: the one number every kind of shape, every group and every cast member's use
    /// takes, declared once here as `material` is. The Arrange pane shows it as a weighted slider beside a field.
    static let jaunt = ShapeField("jaunt", "Jaunt", .word)

    /// Whether a thing takes a jaunt: a shape of a kind the engine knows, or, with no kind, a group or a use.
    static func takesJaunt(kind: String?) -> Bool {
        guard let kind else { return Scene.groupKeys.contains(jaunt.key) }
        return ShapeKinds.all.contains { $0.name == kind } && Scene.shapeKeys.contains(jaunt.key)
    }

    /// The row's one edit: the jaunt written on the thing, or nil taking the key out, so it takes the nearest above it.
    static func setJaunt(_ value: Double?, of thing: SceneFile.Address) -> Edit {
        FieldValue.set(jaunt.key, named: jaunt.label, to: value.map(JauntDial.written), of: thing)
    }
}

public extension DocumentFields {
    /// The movie's jaunt: the top-level `jaunt`, or nil taking the key out, so the movie takes its style's.
    static func jaunt(_ value: Double?) -> Edit {
        Edit("Jaunt") { file in
            if let value {
                try file.set(JauntDial.written(value), at: "jaunt")
            } else if file.value(at: "jaunt") != nil {
                try file.remove(at: "jaunt")
            }
        }
    }
}
