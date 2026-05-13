// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Breadcrumb",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "Breadcrumb", targets: ["BreadcrumbApp"])
    ],
    dependencies: [
        .package(
            url: "https://github.com/ml-explore/mlx-swift-lm",
            .upToNextMinor(from: "2.30.6")
        )
    ],
    targets: [
        .executableTarget(
            name: "BreadcrumbApp",
            dependencies: [
                .product(name: "MLXVLM", package: "mlx-swift-lm"),
                .product(name: "MLXLMCommon", package: "mlx-swift-lm"),
            ],
            path: "Sources",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        )
    ]
)
