// swift-tools-version:5.9
// Liven: motion graphics and stills drawn frame by frame from a scene file and a style file.
//   LivenKit     the engine: scenes, shapes, acts, styles, PNG frames and ProRes 4444 movies with alpha (AppKit and
//                Core Graphics only, nothing fetched to build)
//   liven        the command on top of it: render, still, check, shapes
import PackageDescription

let package = Package(
    name: "liven",
    platforms: [.macOS(.v13)],
    products: [
        .library(name: "LivenKit", targets: ["LivenKit"]),
        .executable(name: "liven", targets: ["liven"]),
    ],
    targets: [
        .target(name: "LivenKit"),
        .executableTarget(name: "liven", dependencies: ["LivenKit"]),
        .testTarget(name: "LivenKitTests", dependencies: ["LivenKit"], exclude: ["Fixtures"]),
    ]
)
