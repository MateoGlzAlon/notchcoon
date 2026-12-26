// swift-tools-version: 6.2
import PackageDescription

let settings: [SwiftSetting] = [
    .defaultIsolation(MainActor.self),
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
]

let package = Package(
    name: "Notchcoon",
    platforms: [.macOS(.v26)],
    targets: [
        .executableTarget(name: "Notchcoon", swiftSettings: settings),
        .testTarget(name: "NotchcoonTests", dependencies: ["Notchcoon"], swiftSettings: settings),
    ]
)
