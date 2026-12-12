// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "MacWindow",
    defaultLocalization: "de",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .library(
            name: "MacWindowCore",
            targets: ["MacWindowCore"]
        ),
        .executable(
            name: "MacWindow",
            targets: ["MacWindow"]
        )
    ],
    targets: [
        .target(
            name: "MacWindowCore",
            path: "Sources/MacWindowCore"
        ),
        .executableTarget(
            name: "MacWindow",
            dependencies: ["MacWindowCore"],
            path: "Sources/MacWindow"
        ),
        .testTarget(
            name: "MacWindowCoreTests",
            dependencies: ["MacWindowCore"],
            path: "Tests/MacWindowCoreTests"
        )
    ]
)
