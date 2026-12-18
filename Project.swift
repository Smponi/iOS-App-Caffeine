import ProjectDescription

// MARK: - Identity (single source of truth)

/// ⚠️ PLATZHALTER – REDESIGN § 11, offener Punkt 2: Die Reverse-Domain ist noch nicht entschieden.
/// Sobald sie feststeht, nur diese eine Zeile ändern. Alle Bundle-IDs, die App Group und der
/// Info.plist-Schlüssel, aus dem App, Widgets und Intents die App Group zur Laufzeit lesen,
/// leiten sich davon ab.
let appBundleID = "dev.beanline.app"

let appGroupID = "group.\(appBundleID)"
let deploymentTargets: DeploymentTargets = .iOS("26.0")
let marketingVersion = "1.0.0"
let buildNumber = "1"

// MARK: - Shared build settings

let baseSettings: SettingsDictionary = [
    "SWIFT_VERSION": "6.0",
    "SWIFT_STRICT_CONCURRENCY": "complete",
    "SWIFT_TREAT_WARNINGS_AS_ERRORS": "YES",
    "GCC_TREAT_WARNINGS_AS_ERRORS": "YES",
    "SWIFT_EMIT_LOC_STRINGS": "YES",
    "LOCALIZATION_PREFERS_STRING_CATALOGS": "YES",
    "ENABLE_USER_SCRIPT_SANDBOXING": "YES",
    "MARKETING_VERSION": .string(marketingVersion),
    "CURRENT_PROJECT_VERSION": .string(buildNumber),
    "DEVELOPMENT_TEAM": "",
]

/// Frameworks that are linked into the widget extension must only use extension-safe API.
let frameworkSettings: SettingsDictionary = baseSettings.merging([
    "APPLICATION_EXTENSION_API_ONLY": "YES",
    "BUILD_LIBRARY_FOR_DISTRIBUTION": "NO",
]) { $1 }

/// Info.plist entries every process (app, widgets) needs to find the shared container.
let sharedInfoPlist: [String: Plist.Value] = [
    "BeanlineAppGroupIdentifier": .string(appGroupID),
    "CFBundleShortVersionString": "$(MARKETING_VERSION)",
    "CFBundleVersion": "$(CURRENT_PROJECT_VERSION)",
]

// MARK: - Targets

let caffeineModel: Target = .target(
    name: "CaffeineModel",
    destinations: .iOS,
    product: .framework,
    bundleId: "\(appBundleID).caffeinemodel",
    deploymentTargets: deploymentTargets,
    infoPlist: .default,
    sources: ["CaffeineModel/Sources/**"],
    settings: .settings(base: frameworkSettings)
)

let caffeineModelTests: Target = .target(
    name: "CaffeineModelTests",
    destinations: .iOS,
    product: .unitTests,
    bundleId: "\(appBundleID).caffeinemodel.tests",
    deploymentTargets: deploymentTargets,
    infoPlist: .default,
    sources: ["CaffeineModel/Tests/**"],
    dependencies: [.target(name: "CaffeineModel")],
    settings: .settings(base: baseSettings)
)

let beanlineKit: Target = .target(
    name: "BeanlineKit",
    destinations: .iOS,
    product: .framework,
    bundleId: "\(appBundleID).kit",
    deploymentTargets: deploymentTargets,
    infoPlist: .default,
    sources: ["BeanlineKit/Sources/**"],
    resources: ["BeanlineKit/Resources/**"],
    dependencies: [.target(name: "CaffeineModel")],
    settings: .settings(base: frameworkSettings)
)

let beanlineKitTests: Target = .target(
    name: "BeanlineKitTests",
    destinations: .iOS,
    product: .unitTests,
    bundleId: "\(appBundleID).kit.tests",
    deploymentTargets: deploymentTargets,
    infoPlist: .default,
    sources: ["BeanlineKit/Tests/**"],
    dependencies: [.target(name: "BeanlineKit"), .target(name: "CaffeineModel")],
    settings: .settings(base: baseSettings)
)

let app: Target = .target(
    name: "Beanline",
    destinations: [.iPhone],
    product: .app,
    bundleId: appBundleID,
    deploymentTargets: deploymentTargets,
    infoPlist: .extendingDefault(with: sharedInfoPlist.merging([
        "CFBundleDisplayName": "Beanline",
        "CFBundleDevelopmentRegion": "en",
        "CFBundleLocalizations": ["en", "de"],
        "UILaunchScreen": [
            "UIColorName": "LaunchBackground",
        ],
        "UISupportedInterfaceOrientations": ["UIInterfaceOrientationPortrait"],
        "ITSAppUsesNonExemptEncryption": false,
        "LSApplicationCategoryType": "public.app-category.healthcare-fitness",
    ]) { $1 }),
    sources: ["Beanline/Sources/**"],
    resources: ["Beanline/Resources/**"],
    entitlements: .dictionary([
        "com.apple.security.application-groups": .array([.string(appGroupID)]),
    ]),
    dependencies: [
        .target(name: "CaffeineModel"),
        .target(name: "BeanlineKit"),
    ],
    settings: .settings(base: baseSettings.merging([
        "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
        "TARGETED_DEVICE_FAMILY": "1",
    ]) { $1 })
)

let project = Project(
    name: "Beanline",
    options: .options(
        defaultKnownRegions: ["en", "de", "Base"],
        developmentRegion: "en"
    ),
    settings: .settings(base: [:], defaultSettings: .recommended),
    targets: [app, caffeineModel, caffeineModelTests, beanlineKit, beanlineKitTests],
    schemes: [
        .scheme(
            name: "Beanline",
            shared: true,
            buildAction: .buildAction(targets: ["Beanline"]),
            testAction: .targets(
                ["CaffeineModelTests", "BeanlineKitTests"],
                options: .options(language: "de", region: "DE")
            ),
            runAction: .runAction(configuration: .debug, executable: "Beanline")
        ),
    ]
)
