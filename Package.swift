// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "Finch",
    defaultLocalization: "zh-Hans",
    platforms: [
        .macOS(.v27)
    ],
    products: [
        .library(name: "FinchKit", targets: ["FinchKit"]),
        .executable(name: "Finch", targets: ["Finch"])
    ],
    targets: [
        .target(
            name: "FinchKit",
            path: "Sources/FinchKit",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("EventKit"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("PDFKit"),
                .linkedFramework("Network"),
                .linkedFramework("IOKit"),
                .linkedFramework("UniformTypeIdentifiers"),
                .linkedFramework("QuartzCore"),
                .linkedFramework("ServiceManagement"),
                .linkedFramework("CoreAudio")
            ]
        ),
        .executableTarget(
            name: "Finch",
            dependencies: ["FinchKit"],
            path: "Sources/Finch"
        ),
        .testTarget(
            name: "FinchTests",
            dependencies: ["FinchKit"],
            path: "Tests/FinchTests"
        )
    ]
)
