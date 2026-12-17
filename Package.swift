// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "SlidyCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "SlidyCore", targets: ["SlidyCore"]),
    ],
    targets: [
        .target(name: "SlidyCore"),
        .testTarget(name: "SlidyCoreTests", dependencies: ["SlidyCore"]),
    ]
)
