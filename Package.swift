// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Seek",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "SeekCore"),
        .target(name: "SeekObjC"),
        .executableTarget(name: "Seek", dependencies: ["SeekCore", "SeekObjC"]),
        .testTarget(name: "SeekCoreTests", dependencies: ["SeekCore"]),
    ]
)
