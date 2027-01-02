// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "ShutAwake",
    platforms: [.macOS(.v13)],
    targets: [
        // Pure parsing / policy logic — no AppKit, unit-tested.
        .target(name: "ShutAwakeCore"),
        // Objective-C wrapper for the private CGVirtualDisplay classes (looked up at run time).
        .target(name: "CVirtualDisplay", linkerSettings: [.linkedFramework("CoreGraphics"), .linkedFramework("AppKit")]),
        // The menu bar app itself.
        .executableTarget(name: "ShutAwake", dependencies: ["ShutAwakeCore", "CVirtualDisplay"]),
        .testTarget(name: "ShutAwakeCoreTests", dependencies: ["ShutAwakeCore"]),
    ]
)
