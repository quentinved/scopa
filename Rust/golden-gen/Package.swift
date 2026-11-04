// swift-tools-version: 6.0
import PackageDescription

// Writes the JSON fixtures the Rust port is held to. Built against the app's own ScopaCore,
// so the fixtures are whatever the iPhone does, not what anybody remembers it doing.
let package = Package(
    name: "GoldenGen",
    platforms: [.macOS(.v14)],
    dependencies: [.package(path: "../../Packages/Scopa")],
    targets: [
        .executableTarget(
            name: "golden-gen",
            dependencies: [.product(name: "ScopaCore", package: "Scopa")],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
    ]
)
