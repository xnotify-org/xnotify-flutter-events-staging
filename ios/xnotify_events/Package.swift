// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "xnotify_events",
    platforms: [
        .iOS("13.0")
    ],
    products: [
        .library(name: "xnotify-events", targets: ["xnotify_events"])
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework"),
        // The address and version are written by release/set-environment.sh.
        .package(url: "https://github.com/xnotify-org/xnotify-ios-events-staging", exact: "1.2.10"),
    ],
    targets: [
        .target(
            name: "xnotify_events",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework"),
                .product(name: "XNotifyEventTracker", package: "xnotify-ios-events-staging"),
            ]
        )
    ]
)
