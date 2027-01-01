// swift-tools-version: 6.4
import Foundation
import PackageDescription

let compatibilityBuild = ProcessInfo.processInfo.environment["FINCH_DEPLOYMENT"] == "macos14"

let package = Package(
    name: "Finch",
    defaultLocalization: "zh-Hans",
    platforms: [
        .macOS(compatibilityBuild ? .v14 : .v27)
    ],
    products: [
        .library(name: "FinchKit", targets: ["FinchKit"]),
        .executable(name: "Finch", targets: ["Finch"])
    ],
    targets: [
        .target(
            name: "FinchKit",
            path: "Sources/FinchKit",
            resources: [.copy("Resources/AgentDD")],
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
