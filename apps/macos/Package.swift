// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Puma",
    platforms: [.macOS(.v26)],
    dependencies: [.package(path: "../../packages/PumaKit")],
    targets: [
        .executableTarget(name: "Puma", dependencies: [
            .product(name: "PumaUI", package: "PumaKit"), .product(name: "PumaStartup", package: "PumaKit"),
        ], path: "Sources"),
    ],
    swiftLanguageModes: [.v6]
)
