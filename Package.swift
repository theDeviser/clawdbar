// swift-tools-version:5.5
import PackageDescription

let package = Package(
    name: "Clawdbar",
    platforms: [
        .macOS(.v12)
    ],
    targets: [
        .executableTarget(
            name: "Clawdbar",
            path: "Sources/Clawdbar"
        )
    ]
)
