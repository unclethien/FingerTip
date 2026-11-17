// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "Fingertip",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "Fingertip",
            path: "Sources/Fingertip",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(
            name: "FingertipTests",
            dependencies: ["Fingertip"],
            path: "Tests/FingertipTests",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
    ]
)
