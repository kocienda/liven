// swift-tools-version:5.9
// Liven: motion graphics and stills drawn frame by frame from a scene file and a style file.
//   Clay         the native prompt and transcript, Tug's behaviours rebuilt in AppKit; it imports nothing of Liven's
//   LivenKit     the engine: scenes, shapes, acts, styles, PNG frames and ProRes 4444 movies with alpha (AppKit and
//                Core Graphics only, nothing fetched to build)
//   liven        the command on top of it: render, still, check, shapes
//   LivenAppCore what the app knows without a window (opening a scene), which its tests import
//   LivenApp     the app, Liven.app: AppKit, no SwiftUI (bundled by Scripts/bundle-app.sh; Liven.xcodeproj builds the
//                same sources)
import PackageDescription

let package = Package(
    name: "liven",
    platforms: [.macOS(.v13)],
    products: [
        .library(name: "Clay", targets: ["Clay"]),
        .library(name: "LivenKit", targets: ["LivenKit"]),
        .executable(name: "liven", targets: ["liven"]),
        .library(name: "LivenAppCore", targets: ["LivenAppCore"]),
        .executable(name: "LivenApp", targets: ["LivenApp"]),
    ],
    targets: [
        .target(name: "Clay"),
        .target(name: "LivenKit"),
        .executableTarget(name: "liven", dependencies: ["LivenKit"]),
        .target(name: "LivenAppCore", dependencies: ["Clay", "LivenKit"]),
        .executableTarget(name: "LivenApp", dependencies: ["Clay", "LivenKit", "LivenAppCore"]),
        .testTarget(name: "ClayTests", dependencies: ["Clay"]),
        .testTarget(name: "LivenKitTests", dependencies: ["LivenKit"], exclude: ["Fixtures"]),
        .testTarget(name: "LivenAppTests", dependencies: ["Clay", "LivenAppCore", "LivenKit"], exclude: ["Fixtures"]),
    ]
)
