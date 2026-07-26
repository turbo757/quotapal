// swift-tools-version: 5.9
import PackageDescription

// 1.0 macOS 本地核心包：**零远程依赖**。持久化（GRDB）拆到 QuotaPalStore。
// iOS/LAN 能力保存在 2.0 开发分支，不进入 1.0 的源码与构建图。
let package = Package(
    name: "QuotaPalKit",
    // 全部界面与错误文案集中在本包的 String Catalog 里，App target 也从这里取，
    // 避免两个 bundle 各存一份、切换语言时只生效一半。
    defaultLocalization: "zh-Hans",
    platforms: [
        .macOS(.v14),
    ],
    products: [
        .library(name: "QuotaPalKit", targets: ["QuotaPalKit"]),
    ],
    targets: [
        .target(
            name: "QuotaPalKit",
            resources: [.process("Resources")]
        ),
        .testTarget(name: "QuotaPalKitTests", dependencies: ["QuotaPalKit"]),
    ]
)
