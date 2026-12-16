// swift-tools-version: 6.0
//
// imagefind: finds and fetches reference photographs from across the open web into a folder, with a manifest and a
// contact sheet. A package of its own, apart from Liven's, so that network code stays out of the engine. Apple's
// frameworks alone: nothing is fetched to build it.

import PackageDescription

let package = Package(
    name: "imagefind",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "imagefind", targets: ["imagefind"]),
    ],
    targets: [
        .target(name: "ImageFindKit"),
        .executableTarget(name: "imagefind", dependencies: ["ImageFindKit"]),
        .testTarget(
            name: "ImageFindKitTests",
            dependencies: ["ImageFindKit"],
            resources: [.copy("Fixtures")]
        ),
    ],
    swiftLanguageModes: [.v5]
)
