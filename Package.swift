// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "MonadPad",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "MonadPad", targets: ["MonadPad"])
    ],
    targets: [
        .executableTarget(
            name: "MonadPad"
        )
    ]
)
