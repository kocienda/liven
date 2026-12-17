// swift-tools-version: 6.0
//
// parts: the tools the parts chain (parts/README.md) is held by. A rule of the chain that matters is a command here
// that fails, not a sentence in a page. A package of its own, apart from Liven's, on Apple's frameworks alone: nothing in it
// knows what a nose is, only a part's name and the files the chain keeps for it.

import PackageDescription

let package = Package(
    name: "parts",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "parts", targets: ["parts"]),
    ],
    targets: [
        .target(name: "PartsKit"),
        .executableTarget(name: "parts", dependencies: ["PartsKit"]),
        .testTarget(name: "PartsKitTests", dependencies: ["PartsKit"]),
    ],
    swiftLanguageModes: [.v5]
)
