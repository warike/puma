// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "PumaKit",
    platforms: [.macOS(.v26), .iOS(.v26)],
    products: [
        .library(name: "PumaUI", targets: ["PumaUI"]),
        .library(name: "PumaStartup", targets: ["PumaStartup"]),
        .library(name: "PumaLink", targets: ["PumaLink"]),
        .executable(name: "PumaCheck", targets: ["PumaCheck"]),
    ],
    dependencies: [
        // Only the part that tells speakers apart.
        .package(url: "https://github.com/FluidInference/FluidAudio", revision: "07346bf506b60968f88054d58d21e2e0fd66417a", traits: ["Diarizer"]),
    ],
    targets: [
        // Domain types, rules and ports. No I/O.
        .target(name: "PumaCore"),
        // The I/O behind the ports: sound, models, disk, calendars, keys, writers.
        .target(name: "PumaAdapters", dependencies: ["PumaCore", "CTinyASR", .product(name: "FluidAudio", package: "FluidAudio")]),
        // The two files the iPhone app and its keyboard share. The keyboard links only this, PumaUI and PumaCore (ADR 0005).
        .target(name: "PumaLink", dependencies: ["PumaCore"]),
        // In-memory forms of the ports, for tests and the check tool.
        .target(name: "PumaMocks", dependencies: ["PumaCore"]),
        // Theme, components, pages, and the models behind them.
        .target(name: "PumaUI", dependencies: ["PumaCore"]),
        // Builds the app: the one place that knows every module.
        .target(name: "PumaStartup", dependencies: ["PumaCore", "PumaUI", "PumaAdapters", "PumaLink"]),
        // A developer's tool that walks through the real app unseen. Never part of the app.
        .executableTarget(name: "PumaCheck", dependencies: ["PumaCore", "PumaUI", "PumaAdapters", "PumaMocks", "PumaStartup"]),
        // The speech library, compiled from source by tools/native/vendor.sh.
        .binaryTarget(name: "CTinyASR", path: "Vendor/CTinyASR.xcframework"),
        .testTarget(name: "PumaCoreTests", dependencies: ["PumaCore"]),
        .testTarget(name: "PumaAdaptersTests", dependencies: ["PumaAdapters", "PumaLink", "PumaCore", "PumaMocks"]),
        .testTarget(name: "PumaUITests", dependencies: ["PumaUI", "PumaCore", "PumaMocks"]),
    ],
    swiftLanguageModes: [.v6]
)
