// swift-tools-version:5.9
// Liven: motion graphics and stills drawn frame by frame from a scene file and a style file.
//   Underling    a foundational framework for making apps: AI interactions, UI components and more, in AppKit; it
//                imports nothing of Liven's
//   LivenKit     the engine: scenes, shapes, acts, styles, PNG frames and ProRes 4444 movies with alpha (Apple's
//                frameworks alone, painting with Core Graphics or, behind `Painter`, with Metal; nothing fetched
//                to build)
//   liven        the command on top of it: render, still, check, shapes, transcribe and words, which make and read a
//                scene's narration through Underling, and take, which copies a member of the library's cast beside a
//                scene through LivenAppCore's copies
//   LivenAppCore what the app knows without a window (opening a scene), which its tests import
//   LivenApp     the app, Liven.app: AppKit, no SwiftUI (bundled by ./build; Liven.xcodeproj builds the
//                same sources)
import PackageDescription

let package = Package(
    name: "liven",
    platforms: [.macOS(.v13)],
    products: [
        .library(name: "Underling", targets: ["Underling"]),
        .library(name: "LivenKit", targets: ["LivenKit"]),
        .executable(name: "liven", targets: ["liven"]),
        .library(name: "LivenAppCore", targets: ["LivenAppCore"]),
        .executable(name: "LivenApp", targets: ["LivenApp"]),
    ],
    targets: [
        .target(name: "Underling"),
        // IBM Plex, the content face built in: its static OTFs and IBM's license, copied as they are published; and
        // the carried styles, each a folder of its looks, its manner, its starter and its cast, as files.
        .target(name: "LivenKit", resources: [.copy("Fonts/IBMPlex"), .copy("Styles")]),
        .executableTarget(name: "liven", dependencies: ["Underling", "LivenKit", "LivenAppCore"]),
        .target(name: "LivenAppCore", dependencies: ["Underling", "LivenKit"]),
        .executableTarget(name: "LivenApp", dependencies: ["Underling", "LivenKit", "LivenAppCore"]),
        .testTarget(name: "UnderlingTests", dependencies: ["Underling"], exclude: ["Fixtures"]),
        .testTarget(name: "LivenKitTests", dependencies: ["LivenKit"], exclude: ["Fixtures"]),
        .testTarget(name: "LivenAppTests", dependencies: ["Underling", "LivenAppCore", "LivenKit"], exclude: ["Fixtures"]),
    ]
)
