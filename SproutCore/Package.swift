// swift-tools-version:5.9
import PackageDescription

// Platform-neutral session logic. Nothing in here may import an Apple-only
// framework: that keeps it testable on Linux and portable to other clients.
let package = Package(
    name: "SproutCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "SproutCore", targets: ["SproutCore"])],
    targets: [
        .target(name: "SproutCore"),
        .testTarget(name: "SproutCoreTests", dependencies: ["SproutCore"]),
    ]
)
