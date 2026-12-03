// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Seek",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "SeekCore"),
        .executableTarget(name: "Seek", dependencies: ["SeekCore"]),
        .testTarget(name: "SeekCoreTests", dependencies: ["SeekCore"]),
    ]
)
