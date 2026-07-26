// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "icon-render",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "icon-render", path: "Sources/icon-render"),
    ]
)
