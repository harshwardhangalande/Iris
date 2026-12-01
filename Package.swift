// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Iris",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(
            name: "Iris",
            targets: ["Iris"]
        )
    ],
    dependencies: [],
    targets: [
        .executableTarget(
            name: "Iris",
            dependencies: [],
            path: "Sources/Iris",
            resources: [
                .copy("Resources")
            ]
        ),
        .testTarget(
            name: "IrisTests",
            dependencies: ["Iris"],
            path: "Tests/IrisTests"
        )
    ]
)
