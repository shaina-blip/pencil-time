// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "PencilTimeCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "PencilTimeCore", targets: ["PencilTimeCore"]),
    ],
    targets: [
        .target(name: "PencilTimeCore"),
        .testTarget(name: "PencilTimeCoreTests", dependencies: ["PencilTimeCore"]),
    ]
)
