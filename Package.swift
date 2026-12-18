// swift-tools-version: 6.0
import PackageDescription
let package = Package(
    name: "RemoteMedia", platforms: [.macOS(.v14)],
    products: [.library(name: "RemoteMediaCore", targets: ["RemoteMediaCore"]), .executable(name: "RemoteMedia", targets: ["RemoteMedia"])],
    targets: [
        .target(name: "RemoteMediaCore"),
        .executableTarget(name: "RemoteMedia", dependencies: ["RemoteMediaCore"]),
        .testTarget(name: "RemoteMediaCoreTests", dependencies: ["RemoteMediaCore"]),
        .testTarget(name: "RemoteMediaAppTests", dependencies: ["RemoteMedia"])
    ], swiftLanguageModes: [.v5]
)
