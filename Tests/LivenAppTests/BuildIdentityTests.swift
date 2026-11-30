import XCTest

/// The identity of each build variant, as `Scripts/build-identity.sh` answers it: the release app is Liven and the
/// debug app Liven-debug, each with a bundle id and an icon of its own, and any other profile is refused. And the
/// `Info.plist` `Scripts/stamp-identity.sh` writes for each from its plist in `App/`, which is the one `build` puts
/// in the bundle: the identity filled in, and the `.liven` type owned by the release app alone. And the Xcode
/// project, whose two configurations spell the same two identities as settings.
final class BuildIdentityTests: XCTestCase {
    private static let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// Runs the script and gives back its exit status and what it printed.
    private func identity(_ arguments: String...) throws -> (status: Int32, output: String) { try identity(arguments) }

    private func identity(_ arguments: [String]) throws -> (status: Int32, output: String) {
        try run("Scripts/build-identity.sh", arguments)
    }

    private func run(_ script: String, _ arguments: [String]) throws -> (status: Int32, output: String) {
        let process = Process()
        process.executableURL = Self.package.appendingPathComponent(script)
        process.arguments = arguments
        let output = Pipe()
        process.standardOutput = output
        process.standardError = Pipe()
        try process.run()
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return (process.terminationStatus, String(decoding: data, as: UTF8.self))
    }

    func testTheReleaseIdentityIsLiven() throws {
        XCTAssertEqual(try identity("release", "bundle-id").output, "com.kocienda.liven\n")
        XCTAssertEqual(try identity("release", "product-name").output, "Liven\n")
        XCTAssertEqual(try identity("release", "icon-name").output, "AppIcon\n")
        XCTAssertEqual(try identity("release").output, "bundle-id com.kocienda.liven\nproduct-name Liven\nicon-name AppIcon\n")
    }

    func testTheDebugIdentityIsLivenDebug() throws {
        XCTAssertEqual(try identity("debug", "bundle-id").output, "com.kocienda.liven.debug\n")
        XCTAssertEqual(try identity("debug", "product-name").output, "Liven-debug\n")
        XCTAssertEqual(try identity("debug", "icon-name").output, "AppIcon-debug\n")
        XCTAssertEqual(try identity("debug").output,
                       "bundle-id com.kocienda.liven.debug\nproduct-name Liven-debug\nicon-name AppIcon-debug\n")
    }

    func testAnythingElseIsRefusedAndAnswersNothing() throws {
        for arguments in [[], ["full"], ["Debug"], ["release", "name"], ["release", "bundle-id", "extra"]] {
            let answer = try identity(arguments)
            XCTAssertEqual(answer.status, 2, "\(arguments)")
            XCTAssertEqual(answer.output, "", "\(arguments)")
        }
    }

    /// The plist the stamping script writes for a profile from that profile's plist in `App/`.
    private func stamped(_ profile: String) throws -> [String: Any] {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("liven-identity-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let out = folder.appendingPathComponent("Info.plist")
        let answer = try run("Scripts/stamp-identity.sh", [profile, out.path])
        XCTAssertEqual(answer.status, 0, profile)
        let plist = try PropertyListSerialization.propertyList(from: Data(contentsOf: out), format: nil)
        return try XCTUnwrap(plist as? [String: Any])
    }

    /// The identifiers of the types a plist declares under a key, in order.
    private func declared(_ plist: [String: Any], _ key: String) -> [String] {
        (plist[key] as? [[String: Any]] ?? []).compactMap { $0["UTTypeIdentifier"] as? String }
    }

    /// The rank at which a plist claims the scene type.
    private func sceneRank(_ plist: [String: Any]) -> String? {
        let types = plist["CFBundleDocumentTypes"] as? [[String: Any]] ?? []
        let scene = types.first { ($0["LSItemContentTypes"] as? [String]) == ["com.kocienda.liven-scene"] }
        return scene?["LSHandlerRank"] as? String
    }

    func testTheReleasePlistIsLivenAndOwnsTheSceneType() throws {
        let plist = try stamped("release")
        XCTAssertEqual(plist["CFBundleIdentifier"] as? String, "com.kocienda.liven")
        XCTAssertEqual(plist["CFBundleName"] as? String, "Liven")
        XCTAssertEqual(plist["CFBundleDisplayName"] as? String, "Liven")
        XCTAssertEqual(plist["CFBundleExecutable"] as? String, "Liven")
        XCTAssertEqual(plist["CFBundleIconFile"] as? String, "AppIcon")
        XCTAssertEqual(declared(plist, "UTExportedTypeDeclarations"), ["com.kocienda.liven-scene"])
        XCTAssertEqual(declared(plist, "UTImportedTypeDeclarations"), ["public.toml"])
        XCTAssertEqual(sceneRank(plist), "Owner")
    }

    func testTheDebugPlistIsLivenDebugAndOnlyOpensTheSceneType() throws {
        let plist = try stamped("debug")
        XCTAssertEqual(plist["CFBundleIdentifier"] as? String, "com.kocienda.liven.debug")
        XCTAssertEqual(plist["CFBundleName"] as? String, "Liven-debug")
        XCTAssertEqual(plist["CFBundleDisplayName"] as? String, "Liven-debug")
        XCTAssertEqual(plist["CFBundleExecutable"] as? String, "Liven-debug")
        XCTAssertEqual(plist["CFBundleIconFile"] as? String, "AppIcon-debug")
        XCTAssertNil(plist["UTExportedTypeDeclarations"])
        XCTAssertEqual(declared(plist, "UTImportedTypeDeclarations"), ["com.kocienda.liven-scene", "public.toml"])
        XCTAssertEqual(sceneRank(plist), "Alternate")
    }

    /// `App/Info-debug.plist` is `App/Info.plist` but for who owns the scene type: with the exported declarations
    /// counted among the imported and the scene's rank made Alternate, the release plist is the debug one.
    func testTheTwoPlistFilesDifferOnlyInWhoOwnsTheSceneType() throws {
        func file(_ name: String) throws -> [String: Any] {
            let data = try Data(contentsOf: Self.package.appendingPathComponent("App/\(name)"))
            return try XCTUnwrap(PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
        }
        var release = try file("Info.plist")
        let debug = try file("Info-debug.plist")
        let exported = try XCTUnwrap(release.removeValue(forKey: "UTExportedTypeDeclarations") as? [[String: Any]])
        release["UTImportedTypeDeclarations"] = exported + (release["UTImportedTypeDeclarations"] as? [[String: Any]] ?? [])
        var types = try XCTUnwrap(release["CFBundleDocumentTypes"] as? [[String: Any]])
        XCTAssertEqual(types[0]["LSItemContentTypes"] as? [String], ["com.kocienda.liven-scene"])
        types[0]["LSHandlerRank"] = "Alternate"
        release["CFBundleDocumentTypes"] = types
        XCTAssertEqual(release as NSDictionary, debug as NSDictionary)
    }

    /// The Xcode project spells each identity as its configuration's settings, with no script between: they are the
    /// mapping's, and each configuration builds from its profile's plist and carries its own icon alone.
    func testTheXcodeProjectsConfigurationsAreTheTwoIdentities() throws {
        let data = try Data(contentsOf: Self.package.appendingPathComponent("Liven.xcodeproj/project.pbxproj"))
        let project = try XCTUnwrap(PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
        let objects = try XCTUnwrap(project["objects"] as? [String: [String: Any]])
        let target = try XCTUnwrap(objects.values.first { $0["isa"] as? String == "PBXNativeTarget" })
        let list = try XCTUnwrap(objects[try XCTUnwrap(target["buildConfigurationList"] as? String)])
        let configurations = try XCTUnwrap(list["buildConfigurations"] as? [String]).compactMap { objects[$0] }
        let rows = [(name: "Release", profile: "release", plist: "App/Info.plist", other: "AppIcon-debug.icns"),
                    (name: "Debug", profile: "debug", plist: "App/Info-debug.plist", other: "AppIcon.icns")]
        for row in rows {
            let configuration = try XCTUnwrap(configurations.first { $0["name"] as? String == row.name }, row.name)
            let settings = try XCTUnwrap(configuration["buildSettings"] as? [String: Any])
            func answer(_ field: String) throws -> String { try identity(row.profile, field).output.trimmingCharacters(in: .newlines) }
            XCTAssertEqual(settings["PRODUCT_BUNDLE_IDENTIFIER"] as? String, try answer("bundle-id"), row.name)
            XCTAssertEqual(settings["PRODUCT_NAME"] as? String, try answer("product-name"), row.name)
            XCTAssertEqual(settings["LIVEN_APP_ICON"] as? String, try answer("icon-name"), row.name)
            XCTAssertEqual(settings["INFOPLIST_FILE"] as? String, row.plist, row.name)
            XCTAssertEqual(settings["EXCLUDED_SOURCE_FILE_NAMES"] as? String, row.other, row.name)
        }
    }

    func testEachIdentitysIconIsInTheAppFolder() throws {
        for profile in ["release", "debug"] {
            let icon = try identity(profile, "icon-name").output.trimmingCharacters(in: .newlines)
            XCTAssertTrue(FileManager.default.fileExists(atPath: Self.package.appendingPathComponent("App/\(icon).icns").path), icon)
        }
    }
}
