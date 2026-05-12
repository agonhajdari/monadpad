// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "MonadPad",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "MonadPadCore", targets: ["MonadPadCore"]),
        .executable(name: "MonadPad", targets: ["MonadPad"]),
        .executable(name: "MonadPadSmoke", targets: ["MonadPadSmoke"])
    ],
    targets: [
        .target(name: "MonadPadCore"),
        .executableTarget(
            name: "MonadPad",
            dependencies: ["MonadPadCore"]
        ),
        .executableTarget(
            name: "MonadPadSmoke",
            dependencies: ["MonadPadCore"]
        )
    ]
)
