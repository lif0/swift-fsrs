// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "swift-fsrs",
    products: [
        .library(name: "FSRS", targets: ["FSRS"]),
        .library(name: "FSRSOptimizer", targets: ["FSRSOptimizer"])
    ],
    targets: [
        .target(name: "FSRS"),
        .target(name: "FSRSOptimizer", dependencies: ["FSRS"]),
        .testTarget(
            name: "FSRSOptimizerTests", dependencies: ["FSRSOptimizer", "FSRS"],
            resources: [.copy("optimizer.csv")]
        ),
        .testTarget(
            name: "FSRSTests", dependencies: ["FSRS"],
            resources: [.copy("reference.csv")]
        )
    ]
)
