import XCTest

/// Which app a build is, as `Scripts/build-identity.sh` answers it: Liven and Liven Dev, each with a bundle id and an
/// icon of its own, and any other profile refused. And the `Info.plist` `Scripts/stamp-identity.sh` writes for each
/// from its plist in `App/`, which is the one `build` puts in the bundle: the identity filled in, and the `.liven`
/// type owned by Liven alone. And the Xcode project, whose two configurations spell the same two identities as
/// settings. And how a build is compiled, as `Scripts/build-config.sh` answers it, apart from which app it is.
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

    func testTheLivenIdentityIsLiven() throws {
        XCTAssertEqual(try identity("liven", "bundle-id").output, "com.kocienda.liven\n")
        XCTAssertEqual(try identity("liven", "product-name").output, "Liven\n")
        XCTAssertEqual(try identity("liven", "icon-name").output, "AppIcon\n")
        XCTAssertEqual(try identity("liven").output, "bundle-id com.kocienda.liven\nproduct-name Liven\nicon-name AppIcon\n")
    }

    func testTheDevIdentityIsLivenDev() throws {
        XCTAssertEqual(try identity("dev", "bundle-id").output, "com.kocienda.liven.dev\n")
        XCTAssertEqual(try identity("dev", "product-name").output, "Liven Dev\n")
        XCTAssertEqual(try identity("dev", "icon-name").output, "AppIcon-dev\n")
        XCTAssertEqual(try identity("dev").output,
                       "bundle-id com.kocienda.liven.dev\nproduct-name Liven Dev\nicon-name AppIcon-dev\n")
    }

    func testAnythingElseIsRefusedAndAnswersNothing() throws {
        for arguments in [[], ["release"], ["debug"], ["Dev"], ["liven", "name"], ["liven", "bundle-id", "extra"]] {
            let answer = try identity(arguments)
            XCTAssertEqual(answer.status, 2, "\(arguments)")
            XCTAssertEqual(answer.output, "", "\(arguments)")
        }
    }

    /// How a build is compiled: each of the three ways named by what the compiler does, in a scratch folder of the
    /// same name, and any other way refused.
    func testEachWayOfCompilingHasItsArgumentsAndFolder() throws {
        func config(_ arguments: String...) throws -> String { try run("Scripts/build-config.sh", arguments).output }
        let rows = [(name: "optimized", options: "-c debug -Xswiftc -O"),
                    (name: "unoptimized", options: "-c debug"),
                    (name: "whole-module", options: "-c release")]
        for row in rows {
            XCTAssertEqual(try config(row.name, "options"), row.options + "\n", row.name)
            XCTAssertEqual(try config(row.name, "scratch"), ".build/\(row.name)\n", row.name)
            XCTAssertEqual(try config(row.name, "bin"), ".build/\(row.name)/bin\n", row.name)
            XCTAssertEqual(try config(row.name, "args"), "\(row.options) --scratch-path .build/\(row.name)\n", row.name)
        }
        for arguments in [["debug", "args"], ["release", "args"], ["optimized"], ["optimized", "flags"]] {
            let answer = try run("Scripts/build-config.sh", arguments)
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

    func testLivensPlistOwnsTheSceneType() throws {
        let plist = try stamped("liven")
        XCTAssertEqual(plist["CFBundleIdentifier"] as? String, "com.kocienda.liven")
        XCTAssertEqual(plist["CFBundleName"] as? String, "Liven")
        XCTAssertEqual(plist["CFBundleDisplayName"] as? String, "Liven")
        XCTAssertEqual(plist["CFBundleExecutable"] as? String, "Liven")
        XCTAssertEqual(plist["CFBundleIconFile"] as? String, "AppIcon")
        XCTAssertEqual(declared(plist, "UTExportedTypeDeclarations"), ["com.kocienda.liven-scene"])
        XCTAssertEqual(declared(plist, "UTImportedTypeDeclarations"), ["public.toml"])
        XCTAssertEqual(sceneRank(plist), "Owner")
    }

    func testLivenDevsPlistOnlyOpensTheSceneType() throws {
        let plist = try stamped("dev")
        XCTAssertEqual(plist["CFBundleIdentifier"] as? String, "com.kocienda.liven.dev")
        XCTAssertEqual(plist["CFBundleName"] as? String, "Liven Dev")
        XCTAssertEqual(plist["CFBundleDisplayName"] as? String, "Liven Dev")
        XCTAssertEqual(plist["CFBundleExecutable"] as? String, "Liven Dev")
        XCTAssertEqual(plist["CFBundleIconFile"] as? String, "AppIcon-dev")
        XCTAssertNil(plist["UTExportedTypeDeclarations"])
        XCTAssertEqual(declared(plist, "UTImportedTypeDeclarations"), ["com.kocienda.liven-scene", "public.toml"])
        XCTAssertEqual(sceneRank(plist), "Alternate")
    }

    /// `App/Info-dev.plist` is `App/Info.plist` but for who owns the scene type: with the exported declarations
    /// counted among the imported and the scene's rank made Alternate, Liven's plist is Liven Dev's.
    func testTheTwoPlistFilesDifferOnlyInWhoOwnsTheSceneType() throws {
        func file(_ name: String) throws -> [String: Any] {
            let data = try Data(contentsOf: Self.package.appendingPathComponent("App/\(name)"))
            return try XCTUnwrap(PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
        }
        var liven = try file("Info.plist")
        let dev = try file("Info-dev.plist")
        let exported = try XCTUnwrap(liven.removeValue(forKey: "UTExportedTypeDeclarations") as? [[String: Any]])
        liven["UTImportedTypeDeclarations"] = exported + (liven["UTImportedTypeDeclarations"] as? [[String: Any]] ?? [])
        var types = try XCTUnwrap(liven["CFBundleDocumentTypes"] as? [[String: Any]])
        XCTAssertEqual(types[0]["LSItemContentTypes"] as? [String], ["com.kocienda.liven-scene"])
        types[0]["LSHandlerRank"] = "Alternate"
        liven["CFBundleDocumentTypes"] = types
        XCTAssertEqual(liven as NSDictionary, dev as NSDictionary)
    }

    /// The Xcode project spells each identity as its configuration's settings, with no script between: they are the
    /// mapping's, and each configuration builds from its profile's plist and carries its own icon alone. Xcode's own
    /// configuration names stay Release and Debug: Release is Liven, Debug is Liven Dev.
    func testTheXcodeProjectsConfigurationsAreTheTwoIdentities() throws {
        let data = try Data(contentsOf: Self.package.appendingPathComponent("Liven.xcodeproj/project.pbxproj"))
        let project = try XCTUnwrap(PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
        let objects = try XCTUnwrap(project["objects"] as? [String: [String: Any]])
        let target = try XCTUnwrap(objects.values.first { $0["isa"] as? String == "PBXNativeTarget" })
        let list = try XCTUnwrap(objects[try XCTUnwrap(target["buildConfigurationList"] as? String)])
        let configurations = try XCTUnwrap(list["buildConfigurations"] as? [String]).compactMap { objects[$0] }
        let rows = [(name: "Release", profile: "liven", plist: "App/Info.plist", other: "AppIcon-dev.icns"),
                    (name: "Debug", profile: "dev", plist: "App/Info-dev.plist", other: "AppIcon.icns")]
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
        for profile in ["liven", "dev"] {
            let icon = try identity(profile, "icon-name").output.trimmingCharacters(in: .newlines)
            XCTAssertTrue(FileManager.default.fileExists(atPath: Self.package.appendingPathComponent("App/\(icon).icns").path), icon)
        }
    }
}
