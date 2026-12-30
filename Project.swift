import ProjectDescription

let deploymentiOS = "26.0"
let deploymentMac = "26.0"

let project = Project(
    name: "AppBlocker",
    organizationName: "amcreed",
    options: .options(
        automaticSchemesOptions: .enabled(),
        disableBundleAccessors: false,
        disableSynthesizedResourceAccessors: false
    ),
    settings: .settings(
        base: [
            "SWIFT_VERSION": "6.0",
            "SWIFT_STRICT_CONCURRENCY": "complete",
            "ENABLE_USER_SCRIPT_SANDBOXING": "YES",
            "CODE_SIGN_STYLE": "Automatic",
            // Leave DEVELOPMENT_TEAM empty — set locally, never commit a Team ID.
        ]
    ),
    targets: [
        .target(
            name: "AppBlockerCore",
            destinations: [.iPhone, .iPad, .mac],
            product: .framework,
            bundleId: "com.amcreed.AppBlockerCore",
            deploymentTargets: .multiplatform(iOS: deploymentiOS, macOS: deploymentMac),
            infoPlist: .default,
            sources: [
                "Core/**/*.swift",
            ],
            settings: .settings(
                base: [
                    "SWIFT_VERSION": "6.0",
                    "APPLICATION_EXTENSION_API_ONLY": "YES",
                ]
            )
        ),
        .target(
            name: "AppBlocker",
            destinations: [.iPhone, .iPad],
            product: .app,
            bundleId: "com.amcreed.AppBlocker",
            deploymentTargets: .iOS(deploymentiOS),
            infoPlist: .extendingDefault(
                with: [
                    "CFBundleDisplayName": "AppBlocker",
                    "UILaunchScreen": [:],
                    "UISupportedInterfaceOrientations": [
                        "UIInterfaceOrientationPortrait",
                    ],
                    "NSFamilyControlsUsageDescription":
                        "AppBlocker uses Screen Time controls to block the apps and websites you choose during scheduled windows and focus sessions. Everything stays on this iPhone.",
                    "CFBundleURLTypes": [
                        [
                            "CFBundleURLName": "AppBlocker",
                            "CFBundleURLSchemes": ["appblocker"],
                        ],
                    ],
                ]
            ),
            sources: [
                "iOS/**/*.swift",
                "SharedUI/**/*.swift",
                "DesignSystem/**/*.swift",
                "SharedDeviceActivity/**/*.swift",
            ],
            resources: [
                "iOS/Resources/**",
            ],
            entitlements: "iOS/AppBlocker.entitlements",
            dependencies: [
                .target(name: "AppBlockerCore"),
                .target(name: "AppBlockerDeviceActivityMonitor"),
                .target(name: "AppBlockerShieldConfiguration"),
                .target(name: "AppBlockerShieldAction"),
            ],
            settings: .settings(
                base: [
                    "SWIFT_VERSION": "6.0",
                    "TARGETED_DEVICE_FAMILY": "1,2",
                    "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
                    "INFOPLIST_KEY_LSApplicationCategoryType": "public.app-category.productivity",
                ]
            )
        ),
        .target(
            name: "AppBlockerDeviceActivityMonitor",
            destinations: [.iPhone, .iPad],
            product: .appExtension,
            bundleId: "com.amcreed.AppBlocker.DeviceActivityMonitor",
            deploymentTargets: .iOS(deploymentiOS),
            infoPlist: .file(path: "DeviceActivityMonitorExtension/Info.plist"),
            sources: [
                "DeviceActivityMonitorExtension/**/*.swift",
                "SharedDeviceActivity/**/*.swift",
            ],
            entitlements: "DeviceActivityMonitorExtension/AppBlockerDeviceActivityMonitor.entitlements",
            dependencies: [
                .target(name: "AppBlockerCore"),
            ],
            settings: .settings(
                base: [
                    "SWIFT_VERSION": "6.0",
                    "APPLICATION_EXTENSION_API_ONLY": "YES",
                ]
            )
        ),
        .target(
            name: "AppBlockerShieldConfiguration",
            destinations: [.iPhone, .iPad],
            product: .appExtension,
            bundleId: "com.amcreed.AppBlocker.ShieldConfiguration",
            deploymentTargets: .iOS(deploymentiOS),
            infoPlist: .file(path: "ShieldConfigurationExtension/Info.plist"),
            sources: [
                "ShieldConfigurationExtension/**/*.swift",
            ],
            entitlements: "ShieldConfigurationExtension/AppBlockerShieldConfiguration.entitlements",
            dependencies: [
                .target(name: "AppBlockerCore"),
            ],
            settings: .settings(
                base: [
                    "SWIFT_VERSION": "6.0",
                    "APPLICATION_EXTENSION_API_ONLY": "YES",
                ]
            )
        ),
        .target(
            name: "AppBlockerShieldAction",
            destinations: [.iPhone, .iPad],
            product: .appExtension,
            bundleId: "com.amcreed.AppBlocker.ShieldAction",
            deploymentTargets: .iOS(deploymentiOS),
            infoPlist: .file(path: "ShieldActionExtension/Info.plist"),
            sources: [
                "ShieldActionExtension/**/*.swift",
                "SharedDeviceActivity/**/*.swift",
            ],
            entitlements: "ShieldActionExtension/AppBlockerShieldAction.entitlements",
            dependencies: [
                .target(name: "AppBlockerCore"),
            ],
            settings: .settings(
                base: [
                    "SWIFT_VERSION": "6.0",
                    "APPLICATION_EXTENSION_API_ONLY": "YES",
                ]
            )
        ),
        .target(
            name: "AppBlockerMac",
            destinations: [.mac],
            product: .app,
            bundleId: "com.amcreed.AppBlocker.Mac",
            deploymentTargets: .macOS(deploymentMac),
            infoPlist: .extendingDefault(
                with: [
                    "CFBundleDisplayName": "AppBlocker",
                    "LSUIElement": true,
                    "NSPrincipalClass": "NSApplication",
                    "NSAppleEventsUsageDescription":
                        "AppBlocker reads the active browser tab URL during a scheduled block so it can redirect you away from sites on your blocklist. Tabs are never closed and browsers are never quit.",
                    "CFBundleURLTypes": [
                        [
                            "CFBundleURLName": "AppBlocker",
                            "CFBundleURLSchemes": ["appblocker"],
                        ],
                    ],
                ]
            ),
            sources: [
                "macOS/**/*.swift",
                "SharedUI/**/*.swift",
                "DesignSystem/**/*.swift",
            ],
            resources: [
                "macOS/Resources/**",
            ],
            entitlements: "macOS/AppBlockerMac.entitlements",
            dependencies: [
                .target(name: "AppBlockerCore"),
            ],
            settings: .settings(
                base: [
                    "SWIFT_VERSION": "6.0",
                    "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
                    "INFOPLIST_KEY_LSApplicationCategoryType": "public.app-category.productivity",
                    "PRODUCT_NAME": "AppBlocker",
                ]
            )
        ),
    ]
)
