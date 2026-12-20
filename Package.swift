// swift-tools-version:6.0
// Liven: motion graphics and stills drawn frame by frame from a scene file and a style file.
//   Underling    a foundational framework for making apps: AI interactions, UI components and more, in AppKit; it
//                imports nothing of Liven's
//   LivenEngine  the engine below the movie language: the painter, written in Metal and Liven's only one, and the
//                vector math on simd (Apple's frameworks alone; it imports nothing of LivenKit or Underling, and
//                nothing is fetched to build)
//   LivenKit     the movie language on top of it: scenes, shapes, acts, styles, PNG frames and movies with alpha;
//                it hands the engine each picture to paint and re-exports the engine's public types by name
//   liven        the command on top of it: render, still, check, shapes, transcribe and words, which make and read a
//                scene's narration through Underling, and take, which copies a member of the library's cast beside a
//                scene through LivenAppCore's copies
//   LivenAppCore what the app knows without a window (opening a scene), which its tests import
//   LivenApp     the app, Liven.app: AppKit, no SwiftUI (bundled by ./build; Liven.xcodeproj builds the
//                same sources)
//   LivenShoot   a shoot: the wire, a subject over it, conducting a shoot of one and the recorder that films it; on
//                Foundation, AppKit and ScreenCaptureKit alone, importing nothing of drawing, so a host other than
//                the command can run it
//   LivenAgent   Liven's agent, the windowless app inside Liven.app that holds the grants macOS asks of a
//                recorder and records, opened through LaunchServices so they are its own (bundled by ./build); it
//                writes a recording's movie through LivenKit's writer
//   LivenShootFakes  a fake subject and a fake setup program, for the shoot's tests; liven-shoot-fakes runs either
//                as a process
import PackageDescription

let package = Package(
    name: "liven",
    platforms: [.macOS(.v15)],
    products: [
        .library(name: "Underling", targets: ["Underling"]),
        .library(name: "LivenKit", targets: ["LivenKit"]),
        .executable(name: "liven", targets: ["liven"]),
        .library(name: "LivenAppCore", targets: ["LivenAppCore"]),
        .library(name: "LivenShoot", targets: ["LivenShoot"]),
        .executable(name: "LivenApp", targets: ["LivenApp"]),
        .executable(name: "LivenAgent", targets: ["LivenAgent"]),
    ],
    targets: [
        .target(name: "Underling"),
        .target(name: "LivenEngine"),
        // IBM Plex, the content face built in: its static OTFs and IBM's license, copied as they are published; and
        // the carried styles, each a folder of its looks, its manner, its starter and its cast, as files.
        .target(name: "LivenKit", dependencies: ["LivenEngine"], resources: [.copy("Fonts/IBMPlex"), .copy("Styles")]),
        .executableTarget(name: "liven", dependencies: ["Underling", "LivenKit", "LivenAppCore", "LivenShoot"]),
        .target(name: "LivenAppCore", dependencies: ["Underling", "LivenKit"]),
        .executableTarget(name: "LivenApp", dependencies: ["Underling", "LivenKit", "LivenAppCore"]),
        .target(name: "LivenShoot"),
        .executableTarget(name: "LivenAgent", dependencies: ["LivenShoot", "LivenKit"]),
        .target(name: "LivenShootFakes", dependencies: ["LivenShoot"]),
        .executableTarget(name: "liven-shoot-fakes", dependencies: ["LivenShootFakes"]),
        .testTarget(name: "UnderlingTests", dependencies: ["Underling"], exclude: ["Fixtures"]),
        .testTarget(name: "LivenEngineTests", dependencies: ["LivenEngine"]),
        .testTarget(name: "LivenKitTests", dependencies: ["LivenKit"], exclude: ["Fixtures"]),
        .testTarget(name: "LivenAppTests", dependencies: ["Underling", "LivenAppCore", "LivenKit"], exclude: ["Fixtures"]),
        .testTarget(name: "LivenShootTests", dependencies: ["LivenShoot", "LivenShootFakes", "LivenKit"], exclude: ["Fixtures"]),
    ],
    // Every target is written in Swift 5's language mode, which Swift 6's compilers keep.
    swiftLanguageModes: [.v5]
)
