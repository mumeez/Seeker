// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Seeker",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "Seeker",
            path: "Sources/Seeker"
        )
    ]
)
