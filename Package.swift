// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "StoryProject",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "StoryCore",
            targets: ["StoryCore"]
        ),
        .executable(
            name: "StoryProjectApp",
            targets: ["StoryProjectApp"]
        )
    ],
    targets: [
        .target(
            name: "StoryCore"
        ),
        .executableTarget(
            name: "StoryProjectApp",
            dependencies: ["StoryCore"]
        ),
        .testTarget(
            name: "StoryCoreTests",
            dependencies: ["StoryCore"]
        )
    ]
)
