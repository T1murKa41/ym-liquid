// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "YMLiquid",
    platforms: [.macOS(.v26)],
    targets: [
        .executableTarget(
            name: "YMLiquid",
            path: "Sources/YMLiquid",
            swiftSettings: [.swiftLanguageMode(.v5)]
        )
    ]
)
