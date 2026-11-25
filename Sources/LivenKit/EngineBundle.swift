import Foundation

/// The engine's resource bundle, `liven_LivenKit.bundle`, which holds the built-in faces (`IBMPlex`) and the carried
/// styles (`Styles`). It stands beside the binary for `liven` and a test, in `Contents/Resources` for the app, and
/// beside the executable of any package that builds the engine. One finder serves both, so the fonts and the styles
/// are found, or missed, together.
public enum EngineBundle {
    /// The bundle's name, as SwiftPM makes it: the package's name and the target's.
    public static let name = "liven_LivenKit.bundle"

    /// The bundle's resources folder; nil where no such bundle is found.
    public static let resources: URL? = {
        var bases: [URL] = []
        if let r = Bundle.main.resourceURL { bases.append(r) }
        bases.append(Bundle.main.bundleURL)
        if let exe = Bundle.main.executableURL?.resolvingSymlinksInPath() { bases.append(exe.deletingLastPathComponent()) }
        let own = Bundle(for: Marker.self)
        if let r = own.resourceURL { bases.append(r) }
        bases.append(own.bundleURL.deletingLastPathComponent())
        for base in bases {
            let bundle = base.appendingPathComponent(name, isDirectory: true)
            if let resources = Bundle(url: bundle)?.resourceURL { return resources.standardizedFileURL }
        }
        return nil
    }()

    /// A class of the engine's own, for the bundle the engine's code was loaded from.
    private final class Marker {}
}
