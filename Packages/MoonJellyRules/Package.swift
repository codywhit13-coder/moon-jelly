// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MoonJellyRules",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "MoonJellyRules", targets: ["MoonJellyRules"])
    ],
    targets: [
        .target(name: "MoonJellyRules"),
        .testTarget(name: "MoonJellyRulesTests", dependencies: ["MoonJellyRules"])
    ]
)
