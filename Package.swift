// swift-tools-version:5.5

import PackageDescription

let package = Package(
    name: "ActiveLookSDK",
    platforms: [
        .iOS(.v13),
        .watchOS(.v6),
        .macOS(.v12)
    ],
    products: [
        .library(
            name: "ActiveLookSDK",
            targets: ["ActiveLookSDK","Heatshrink"])
    ],
    dependencies: [
        .package(
            url: "https://github.com/NordicSemiconductor/IOS-nRF-Connect-Device-Manager.git",
            .upToNextMinor(from: "1.15.2")
        )
    ],
    targets: [
        .target(
            name: "ActiveLookSDK",
            dependencies: [
                "Heatshrink",
                // Nordic's library does not support watchOS.
                .product(
                    name: "iOSMcuManagerLibrary",
                    package: "IOS-nRF-Connect-Device-Manager",
                    condition: .when(platforms: [.iOS, .macCatalyst])
                )
            ],
            path: "Sources",
            exclude: ["Heatshrink"]),
        .target(
            name: "Heatshrink",
            path: "Sources/Heatshrink"),
        .testTarget(
            name: "ActiveLookSDKTests",
            dependencies: ["ActiveLookSDK", "Heatshrink"]),
    ]
)
