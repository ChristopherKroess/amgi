import ProjectDescription
import ProjectDescriptionHelpers

// Keep these flags on both the app and its hosted tests: Swift's dependency
// scanner needs the C++ flag as well as the build setting for CHoshiDicts.
let cxxSettings: SettingsDictionary = [
    "SWIFT_CXX_INTEROPERABILITY_MODE": "default",
    "CLANG_CXX_LANGUAGE_STANDARD": "c++20",
    "CLANG_CXX_LIBRARY": "libc++",
    "OTHER_SWIFT_FLAGS": "$(inherited) -cxx-interoperability-mode=default",
]

// Device signing is opt-in so the default build stays simulator-only and
// team-free. To sign for a device under your own team:
//   TUIST_AMGI_TEAM=<team id> TUIST_AMGI_BUNDLE_PREFIX=com.amgiapp.<you> \
//     tuist generate --path AmgiApp --no-open
// adding TUIST_AMGI_PERSONAL_TEAM=1 for a free Apple ID team.
// Keep the prefix under com.amgiapp: the App Group becomes group.<prefix>,
// and AppGroup.resolve only accepts groups derived from group.com.amgiapp.
let team = Environment.amgiTeam.getString(default: "")
let bundlePrefix = Environment.amgiBundlePrefix.getString(default: "com.amgiapp")
// A free Personal Team can't sign the Enhanced Security (hardened-process)
// entitlements; TUIST_AMGI_PERSONAL_TEAM=1 signs with the App Group alone.
let personalTeam = Environment.amgiPersonalTeam.getBoolean(default: false)
let signing: SettingsDictionary = {
    var settings: SettingsDictionary = ["AMGI_APP_GROUP": .string("group.\(bundlePrefix)")]
    if !team.isEmpty {
        settings["DEVELOPMENT_TEAM"] = .string(team)
        settings["CODE_SIGN_STYLE"] = "Automatic"
    }
    return settings
}()

let project = Project(
    name: "AmgiApp",
    options: .options(
        automaticSchemesOptions: .disabled,
        disableSynthesizedResourceAccessors: true
    ),
    settings: AmgiModule.settings,
    targets: [
        .target(
            name: "AmgiApp",
            destinations: .iOS,
            product: .app,
            bundleId: "\(bundlePrefix).AmgiApp",
            deploymentTargets: .iOS("18.0"),
            infoPlist: .file(path: "Info.plist"),
            sources: [.glob("Sources/**", excluding: ["Sources/Widgets/**", "Sources/Watch/**"])],
            resources: [
                "Resources/Assets.xcassets",
                .folderReference(path: "Resources/mathjax"),
                .folderReference(path: "Resources/Review"),
                .folderReference(path: "Resources/Fonts"),
                .folderReference(path: "Resources/EPUBReader"),
            ],
            entitlements: .file(path: personalTeam ? "AmgiApp.personal.entitlements" : "AmgiApp.entitlements"),
            dependencies: [
                .project(target: "RootFeature", path: .relativeToRoot("AmgiFeatures")),
                .project(target: "IntentsFeature", path: .relativeToRoot("AmgiFeatures")),
                .sdk(name: "WidgetKit", type: .framework),
                .target(name: "AmgiWidget"),
            ],
            settings: .settings(base: cxxSettings.merging(signing) { _, value in value }.merging([
                "ASSETCATALOG_COMPILER_APPICON_NAME": "Ankiple",
                "ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME": "",
                "ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES[sdk=iphone*]": "Handwritten DeepTeal Midnight Celadon Persimmon",
            ]) { _, value in value })
        ),
        .target(
            name: "AmgiWidget",
            destinations: .iOS,
            product: .appExtension,
            bundleId: "\(bundlePrefix).AmgiApp.widget",
            deploymentTargets: .iOS("18.0"),
            infoPlist: .file(path: "Sources/Widgets/Info.plist"),
            sources: ["Sources/Widgets/**"],
            entitlements: .file(path: "AmgiWidget.entitlements"),
            dependencies: [
                .project(target: "WidgetFeature", path: .relativeToRoot("AmgiFeatures")),
                .sdk(name: "WidgetKit", type: .framework),
                .sdk(name: "SwiftUI", type: .framework),
            ],
            settings: .settings(base: signing)
        ),
        .target(
            name: "AmgiWatchApp",
            destinations: [.appleWatch],
            product: .app,
            bundleId: "\(bundlePrefix).AmgiApp.watch",
            deploymentTargets: .watchOS("11.0"),
            infoPlist: .extendingDefault(with: [
                "CFBundleShortVersionString": "$(MARKETING_VERSION)",
                "CFBundleVersion": "$(CURRENT_PROJECT_VERSION)",
                "WKCompanionAppBundleIdentifier": "\(bundlePrefix).AmgiApp",
                "CFBundleDisplayName": "Ankiple",
                // A SwiftUI watch app; the installer refuses one without it.
                "WKApplication": true,
                // The iPhone app does not embed it, so it installs on its own.
                "WKRunsIndependentlyOfCompanionApp": true,
            ]),
            sources: ["Sources/Watch/**"],
            resources: ["Sources/WatchResources/**"],
            dependencies: [
                .project(target: "AnkiKit", path: .relativeToRoot(".")),
                .project(target: "Theme", path: .relativeToRoot("AmgiUI")),
                .project(target: "UI", path: .relativeToRoot("AmgiUI")),
                .project(target: "AnkiServices", path: .relativeToRoot(".")),
                .project(target: "AnkiClients", path: .relativeToRoot(".")),
                .project(target: "AnkiSync", path: .relativeToRoot(".")),
                .project(target: "AnkiBackend", path: .relativeToRoot(".")),
                .project(target: "AmgiCardWeb", path: .relativeToRoot(".")),
                .project(target: "AppCore", path: .relativeToRoot("AmgiFeatures")),
                .project(target: "StatsCharts", path: .relativeToRoot("AmgiFeatures")),
                .project(target: "ReviewCore", path: .relativeToRoot("AmgiFeatures")),
                .project(target: "WatchFeature", path: .relativeToRoot("AmgiFeatures")),
                .external(name: "SwiftNavigation"),
                .external(name: "Sharing"),
            ],
            settings: .settings(base: signing.merging([
                "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
                "ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME": "",
                // The engine ships an arm64 watchOS slice only (see
                // scripts/build-xcframework.sh): Series 9 / Ultra 2 and later.
                "ARCHS[sdk=watchos*]": "arm64",
                // The device slice is a static archive; these are what the
                // simulator's dylib links dynamically.
                "OTHER_LDFLAGS[sdk=watchos*]": "$(inherited) -framework CoreFoundation -liconv",
                "SKIP_INSTALL": "YES",
            ]) { _, value in value })
        ),
        .target(
            name: "AmgiAppTests",
            destinations: .iOS,
            product: .unitTests,
            bundleId: "com.amgiapp.AmgiAppTests",
            deploymentTargets: .iOS("18.0"),
            sources: ["Tests/AmgiAppTests/**"],
            resources: ["Tests/AmgiAppTests/*.mp3", "Tests/AmgiAppTests/*.zip"],
            dependencies: [.target(name: "AmgiApp")],
            settings: .settings(base: cxxSettings)
        ),
        .target(
            name: "AmgiAppUITests",
            destinations: .iOS,
            product: .uiTests,
            bundleId: "com.amgiapp.AmgiAppUITests",
            deploymentTargets: .iOS("18.0"),
            sources: ["Tests/AmgiAppUITests/**"],
            dependencies: [.target(name: "AmgiApp")]
        ),
    ],
    schemes: [
        .scheme(
            name: "AmgiWatchApp",
            buildAction: .buildAction(targets: ["AmgiWatchApp"]),
            runAction: .runAction(configuration: .debug),
            archiveAction: .archiveAction(configuration: .release),
            profileAction: .profileAction(configuration: .release),
            analyzeAction: .analyzeAction(configuration: .debug)
        ),
    ],
    resourceSynthesizers: []
)
