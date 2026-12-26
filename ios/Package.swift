// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "TransKeyCore",
    platforms: [
        .iOS(.v16),
        .macOS(.v13),
    ],
    products: [
        .library(
            name: "TransKeyCore",
            targets: ["TransKeyCore"]
        ),
    ],
    targets: [
        .target(
            name: "TransKeyCore",
            path: "Shared"
        ),
        .target(
            name: "DeviceSession",
            dependencies: ["TransKeyCore"],
            path: "DeviceSession"
        ),
        .testTarget(
            name: "TransKeyCoreTests",
            dependencies: ["TransKeyCore", "DeviceSession"],
            path: "Tests/TransKeyCoreTests"
        ),
    ]
)
