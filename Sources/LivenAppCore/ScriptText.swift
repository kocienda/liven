// The Script's text as the app keeps it: the face it is typed in and its size, chosen in the Editor Header while the
// Script is up, the same in every window.

import AppKit

/// The face the Script is typed in.
public enum ScriptFace: String, CaseIterable, Sendable {
    case monospaced, sans, serif

    public var title: String {
        switch self {
        case .monospaced: return "Monospaced"
        case .sans: return "Sans Serif"
        case .serif: return "Serif"
        }
    }
}

/// The Script's face and size.
public struct ScriptText: Equatable, Sendable {
    /// The sizes offered, in points, and the one the app starts on.
    public static let sizes = 11...24
    public static let standardSize = 15

    public var face: ScriptFace
    public var size: Int

    public init(face: ScriptFace = .monospaced, size: Int = ScriptText.standardSize) {
        self.face = face
        self.size = Self.clamp(size)
    }

    /// A size held within the ones offered.
    public static func clamp(_ size: Int) -> Int {
        min(max(size, sizes.lowerBound), sizes.upperBound)
    }

    /// The font the Script is set in.
    public var font: NSFont {
        let size = CGFloat(size)
        switch face {
        case .monospaced: return .monospacedSystemFont(ofSize: size, weight: .regular)
        case .sans: return .systemFont(ofSize: size)
        case .serif:
            let system = NSFont.systemFont(ofSize: size)
            return system.fontDescriptor.withDesign(.serif).flatMap { NSFont(descriptor: $0, size: size) } ?? system
        }
    }
}

public extension Settings {
    /// The Script's face and size: monospaced at 15 pt until the Editor Header says otherwise.
    var scriptText: ScriptText {
        get {
            let size = defaults.integer(forKey: "ScriptTextSize")
            return ScriptText(face: defaults.string(forKey: "ScriptFace").flatMap(ScriptFace.init(rawValue:)) ?? .monospaced,
                              size: size > 0 ? size : ScriptText.standardSize)
        }
        nonmutating set {
            defaults.set(newValue.size, forKey: "ScriptTextSize")
            defaults.set(newValue.face.rawValue, forKey: "ScriptFace")
        }
    }
}
