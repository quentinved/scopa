// swift-tools-version: 6.0
import PackageDescription

// Writes Scopa/Content/puzzles.json: a year of daily puzzles, found in bot games and solved
// exactly against the app's own ScopaCore. Run through Tools/make-puzzles.sh.
let package = Package(
    name: "PuzzleGen",
    platforms: [.macOS(.v14)],
    dependencies: [.package(path: "../../Packages/Scopa")],
    targets: [
        .executableTarget(
            name: "puzzle-gen",
            dependencies: [.product(name: "ScopaCore", package: "Scopa")],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
    ]
)
