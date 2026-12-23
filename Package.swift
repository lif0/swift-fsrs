// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "swift-fsrs",
    products: [.library(name: "FSRS", targets: ["FSRS"])],
    targets: [
        .target(name: "FSRS"),
        .testTarget(
            name: "FSRSTests", dependencies: ["FSRS"],
            resources: [.copy("reference.csv")]
        )
    ]
)
