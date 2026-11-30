// The running app's product name, and the folders named from it. Each build identity is an app of its own name
// (`Scripts/build-identity.sh`), and what an app keeps for itself, its drafts, its transcripts, the folder its
// Claude Code runs work in and its temporary pictures, is kept under that name, so Liven-debug cannot touch what
// the user's Liven holds. Where there is no app bundle, in the `liven` command and in the tests, the name is Liven.

import Foundation

public enum Product {
    /// The name where there is no app bundle, and the release app's own.
    public static let standard = "Liven"

    /// The running app's name.
    public static let name = name(bundle: Bundle.main.bundleURL, info: Bundle.main.infoDictionary)

    /// The name of the app at `bundle` whose `Info.plist` is `info`: its `CFBundleName`, and `Liven` for anything
    /// that is not an app bundle or names nothing.
    public static func name(bundle: URL, info: [String: Any]?) -> String {
        guard bundle.pathExtension == "app", let name = info?["CFBundleName"] as? String, !name.isEmpty else { return standard }
        return name
    }

    /// `~/Library/Application Support/<product>`.
    public static func support(product: String = Product.name) -> URL {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        return support.appendingPathComponent(product, isDirectory: true)
    }
}
