// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "TimezoneCore",
    platforms: [
        .macOS(.v27)
    ],
    products: [
        .library(name: "TimezoneCore", targets: ["TimezoneCore"])
    ],
    targets: [
        .target(
            name: "TimezoneCore",
            swiftSettings: [.treatAllWarnings(as: .error)]
        ),
        .testTarget(
            name: "TimezoneCoreTests",
            dependencies: ["TimezoneCore"],
            swiftSettings: [.treatAllWarnings(as: .error)]
        ),
    ],
    swiftLanguageModes: [.v6]
)
