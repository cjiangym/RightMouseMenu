// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "RightMouseMenu",
    platforms: [.macOS(.v15)],
    products: [.executable(name: "RightMouseMenu", targets: ["RightMouseMenu"])],
    dependencies: [.package(url: "https://github.com/sparkle-project/Sparkle", exact: "2.10.1")],
    targets: [.executableTarget(name: "RightMouseMenu", dependencies: [.product(name: "Sparkle", package: "Sparkle")], path: "Sources", exclude: ["FinderExtension", "RightMouseMenu/Assets.xcassets"])]
)
