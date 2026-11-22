// The app's appearance, which Settings ▸ General sets: the system's, or always light, or always dark, whatever the
// system is set to.
import Foundation

public enum AppAppearance: String, CaseIterable, Sendable {
    case system, light, dark

    public var title: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }
}

public extension Settings {
    /// The app's appearance: the system's until Settings says otherwise.
    var appearance: AppAppearance {
        get { defaults.string(forKey: "Appearance").flatMap(AppAppearance.init(rawValue:)) ?? .system }
        nonmutating set { defaults.set(newValue.rawValue, forKey: "Appearance") }
    }
}
