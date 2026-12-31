// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "Jarvis",
    platforms: [.macOS("15.0")],
    targets: [
        .target(name: "JarvisCore"),
        .executableTarget(name: "Jarvis", dependencies: ["JarvisCore"]),
        .testTarget(name: "JarvisCoreTests", dependencies: ["JarvisCore"]),
    ]
)
