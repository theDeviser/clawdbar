// swift-tools-version:6.2
import PackageDescription

let package = Package(
    name: "Clawdbar",
    platforms: [
        .macOS(.v12)
    ],
    dependencies: [
        .package(url: "https://github.com/PostHog/posthog-ios.git", from: "4.0.0")
    ],
    targets: [
        .executableTarget(
            name: "Clawdbar",
            dependencies: [
                .product(name: "PostHog", package: "posthog-ios")
            ],
            path: "Sources/Clawdbar"
        )
    ]
)
