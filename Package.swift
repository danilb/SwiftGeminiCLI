// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "SwiftGeminiCLI",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .library(name: "SwiftGeminiCLI", targets: ["SwiftGeminiCLI"])
    ],
    targets: [
        .target(
            name: "SwiftGeminiCLI",
            dependencies: []
        ),
        .testTarget(
            name: "SwiftGeminiCLITests",
            dependencies: ["SwiftGeminiCLI"]
        )
    ]
)
