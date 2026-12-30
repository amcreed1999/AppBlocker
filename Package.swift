// swift-tools-version: 6.0
// Linux/macOS verification package for the pure-Swift AppBlockerCore module.
// The iOS and macOS apps are generated with Tuist (`tuist generate`) on macOS.

import PackageDescription

let package = Package(
    name: "AppBlockerCore",
    platforms: [
        .macOS(.v14),
        .iOS(.v18),
    ],
    products: [
        .library(name: "AppBlockerCore", targets: ["AppBlockerCore"]),
    ],
    targets: [
        .target(
            name: "AppBlockerCore",
            path: ".",
            exclude: [
                "README.md",
                "SECURITY.md",
                "CONTRIBUTING.md",
                "LICENSE",
                "Project.swift",
                "Tuist.swift",
                "DesignSystem",
                "SharedUI",
                "iOS",
                "macOS",
                "DeviceActivityMonitorExtension",
                "ShieldConfigurationExtension",
                "ShieldActionExtension",
                "SharedDeviceActivity",
                "Tests",
                ".github",
                ".gitignore",
                ".git",
                ".build",
                ".swiftpm",
                "docs",
            ],
            sources: [
                "Core",
            ]
        ),
        .testTarget(
            name: "AppBlockerCoreTests",
            dependencies: ["AppBlockerCore"],
            path: "Tests"
        ),
    ]
)
