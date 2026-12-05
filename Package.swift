// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "laochen-cover",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "laochen-cover", targets: ["CoverStudio"])
    ],
    targets: [
        .executableTarget(
            name: "CoverStudio",
            path: "Sources/CoverStudio"
        )
    ]
)
