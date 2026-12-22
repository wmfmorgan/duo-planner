// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "DuoPlannerCore",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [.library(name: "DuoPlannerCore", targets: ["DuoPlannerCore"])],
    targets: [
        .target(name: "DuoPlannerCore"),
        .testTarget(name: "DuoPlannerCoreTests", dependencies: ["DuoPlannerCore"]),
    ]
)
