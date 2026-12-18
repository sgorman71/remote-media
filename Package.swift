// swift-tools-version: 6.0
import PackageDescription
let package = Package(
    name: "RemoteMedia", platforms: [.macOS(.v14)],
    products: [.executable(name: "RemoteMedia", targets: ["RemoteMedia"])],
    targets: [
        .target(name: "RemoteMediaCore"),
        .executableTarget(name: "RemoteMedia", dependencies: ["RemoteMediaCore"]),
        .testTarget(name: "RemoteMediaCoreTests", dependencies: ["RemoteMediaCore"])
    ], swiftLanguageModes: [.v5]
)
