// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "nitro_fold_duo",
    platforms: [.macOS(.v10_15)],
    products: [
        .library(name: "nitro-fold-duo", targets: ["nitro_fold_duo"]),
    ],
    targets: [
        // C/C++ bridge: SPM requires Swift and C++ in separate targets.
        .target(
            name: "NitroFoldDuoCpp",
            path: "Sources/NitroFoldDuoCpp",
            publicHeadersPath: "include",
            cxxSettings: [
                .headerSearchPath("include"),
                .unsafeFlags(["-std=c++17"])
            ]
        ),
        // Swift implementation + generated bridge.
        // No FlutterFramework dependency: the core also runs under DartNative.
        .target(
            name: "nitro_fold_duo",
            dependencies: [
                "NitroFoldDuoCpp",
            ],
            path: "Sources/NitroFoldDuo"
        ),
    ]
)
