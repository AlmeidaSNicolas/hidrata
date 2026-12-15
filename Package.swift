// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Hidrata",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [.library(name: "HidrataCore", targets: ["HidrataCore"])],
    targets: [
        .target(name: "HidrataCore"),
        .executableTarget(name: "HidrataChecks", dependencies: ["HidrataCore"]),
        .testTarget(name: "HidrataCoreTests", dependencies: ["HidrataCore"]),
    ]
)
