// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "LexiLens",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "LexiLens", targets: ["LexiLens"])
    ],
    targets: [
        .executableTarget(
            name: "LexiLens",
            path: "Sources/LexiLens",
            resources: [
                .copy("Resources")
            ],
            linkerSettings: [
                .linkedFramework("Carbon"),
                .linkedFramework("Network"),
                .linkedLibrary("sqlite3")
            ]
        ),
        .testTarget(
            name: "LexiLensTests",
            dependencies: ["LexiLens"],
            path: "Tests/LexiLensTests"
        )
    ]
)
