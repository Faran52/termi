// swift-tools-version: 5.9
// Pins SwiftLint for the command line and the Xcode "Run SwiftLint" build phase, which run it as a
// package plugin through scripts/swiftlint.sh, so nothing is installed on the machine.
// SwiftLint comes from SwiftLintPlugins, the plugin-only mirror of realm/SwiftLint that its README
// recommends. The plugin acts on every target of this package, so the one target holds a single empty file.
import PackageDescription

let package = Package(
    name: "Tooling",
    platforms: [.macOS(.v13)],
    dependencies: [
        .package(url: "https://github.com/SimplyDanny/SwiftLintPlugins", exact: "0.65.1"),
    ],
    targets: [
        .target(name: "Tooling", path: "Sources"),
    ]
)
