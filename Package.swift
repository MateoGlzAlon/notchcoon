// swift-tools-version: 6.2
import PackageDescription

let settings: [SwiftSetting] = [
    .defaultIsolation(MainActor.self),
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
]

let package = Package(
    name: "Notchy",
    platforms: [.macOS(.v26)],
    targets: [
        .executableTarget(name: "Notchy", swiftSettings: settings),
        .testTarget(name: "NotchyTests", dependencies: ["Notchy"], swiftSettings: settings),
    ]
)
