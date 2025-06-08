import ProjectDescription

let project = Project(
    name: "CaffeineTracker",
    targets: [
        .target(
            name: "CaffeineTracker",
            destinations: .iOS,
            product: .app,
            bundleId: "io.tuist.CaffeineTracker",
            infoPlist: .extendingDefault(
                with: [
                    "UILaunchScreen": [
                        "UIColorName": "",
                        "UIImageName": "",
                    ],
                    "UISupportedInterfaceOrientations": ["UIInterfaceOrientationPortrait"],
                    "CFBundleLocalizations": ["en", "de"],
                ]
            ),
            sources: ["CaffeineTracker/Sources/**"],
            resources: ["CaffeineTracker/Resources/**"],
            dependencies: []
        ),
        .target(
            name: "CaffeineTrackerTests",
            destinations: .iOS,
            product: .unitTests,
            bundleId: "io.tuist.CaffeineTrackerTests",
            infoPlist: .default,
            sources: ["CaffeineTracker/Tests/**"],
            resources: [],
            dependencies: [.target(name: "CaffeineTracker")]
        ),
    ]
)
