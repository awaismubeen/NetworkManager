// swift-tools-version:5.7
import PackageDescription

let package = Package(
    name: "NetworkManager",
    platforms: [
        .macOS(.v13) // or your target version
    ],
    products: [
        .library(
            name: "NetworkManager",
            targets: ["NetworkManager"]
        ),
    ],
    targets: [
        .target(
            name: "NetworkManager",
            path: "Sources/NetworkManager"
        ),
    ]
)

