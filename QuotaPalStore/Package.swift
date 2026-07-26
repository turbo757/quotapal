// swift-tools-version: 5.9
import PackageDescription

// macOS 专属包：隔离 GRDB 依赖，使 QuotaPalKit 保持零远程依赖。
// 未来跨端能力通过独立包接入，不把网络栈混入 1.0 本地核心。
let package = Package(
    name: "QuotaPalStore",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "QuotaPalStore", targets: ["QuotaPalStore"]),
    ],
    dependencies: [
        .package(path: "../QuotaPalKit"),
        .package(url: "https://github.com/groue/GRDB.swift.git", from: "6.29.0"),
    ],
    targets: [
        .target(
            name: "QuotaPalStore",
            dependencies: [
                "QuotaPalKit",
                .product(name: "GRDB", package: "GRDB.swift"),
            ]
        ),
        .testTarget(
            name: "QuotaPalStoreTests",
            dependencies: ["QuotaPalStore", "QuotaPalKit"]
        ),
    ]
)
