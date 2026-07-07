// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "FlyBy",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .library(name: "FlyByCore", targets: ["FlyByCore"]),
        .executable(name: "FlyByApp", targets: ["FlyByApp"]),
        .executable(name: "FlyByCLI", targets: ["FlyByCLI"])
    ],
    targets: [
        .target(name: "FlyByCore"),
        .executableTarget(
            name: "FlyByApp",
            dependencies: ["FlyByCore"],
            exclude: ["Resources"]
        ),
        .executableTarget(
            name: "FlyByCLI",
            dependencies: ["FlyByCore"]
        ),
        .testTarget(
            name: "FlyByCoreTests",
            dependencies: ["FlyByCore"]
        )
    ]
)
