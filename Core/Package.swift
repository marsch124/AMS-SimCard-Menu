// swift-tools-version:5.9
import PackageDescription

// The rules of AMS SimCard Menu that need no screen, so they can be tested in seconds.
let package = Package(
    name: "SimCardCore",
    platforms: [.macOS(.v14)],
    products: [.library(name: "SimCardCore", targets: ["SimCardCore"])],
    targets: [
        .target(name: "SimCardCore"),
        .testTarget(name: "SimCardCoreTests", dependencies: ["SimCardCore"]),
    ]
)
