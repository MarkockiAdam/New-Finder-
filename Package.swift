// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Seek",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "SeekCore"),
        .testTarget(name: "SeekCoreTests", dependencies: ["SeekCore"]),
    ]
)

// The app needs AppKit and SwiftUI; elsewhere (Linux) only the core and its tests build.
#if os(macOS)
package.targets += [
    .target(name: "SeekObjC"),
    .executableTarget(name: "Seek", dependencies: ["SeekCore", "SeekObjC"]),
]
#endif
