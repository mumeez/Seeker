// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Seeker",
    platforms: [.macOS(.v14)],
    targets: [
        .target(
            name: "SeekerCore",
            path: "Sources/SeekerCore"
        ),
        .executableTarget(
            name: "Seeker",
            dependencies: ["SeekerCore"],
            path: "Sources/Seeker"
        ),
        .testTarget(
            name: "SeekerTests",
            dependencies: ["SeekerCore"],
            path: "Tests/SeekerTests"
        )
    ]
)
