// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "nitro_fold_duo_flutter_ui",
    platforms: [.iOS(.v13)],
    products: [
        .library(
            name: "nitro-fold-duo-flutter-ui",
            targets: ["nitro_fold_duo_flutter_ui"]),
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework"),
        .package(name: "nitro_fold_duo", path: "../nitro_fold_duo"),
    ],
    targets: [
        .target(
            name: "nitro_fold_duo_flutter_ui",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework"),
                .product(name: "nitro-fold-duo", package: "nitro_fold_duo"),
            ],
            path: "Sources/nitro_fold_duo_flutter_ui"
        ),
    ]
)
