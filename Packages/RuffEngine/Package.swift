// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "RuffEngine",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "RuffEngine", targets: ["RuffEngine"]),
    ],
    targets: [
        .target(
            name: "RuffEngine",
            // Die Profi-Bots simulieren tausende Spielzüge pro Entscheidung. Auch im
            // Debug-Build (⌘R in Xcode) optimiert übersetzen, sonst denken sie zu lange.
            swiftSettings: [.unsafeFlags(["-O"], .when(configuration: .debug))]
        ),
        .testTarget(name: "RuffEngineTests", dependencies: ["RuffEngine"]),
    ]
)
