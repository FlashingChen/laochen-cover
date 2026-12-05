// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "CoverStudio",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "CoverStudio", targets: ["CoverStudio"])
    ],
    targets: [
        .executableTarget(
            name: "CoverStudio",
            path: "Sources/CoverStudio"
        )
    ]
)
