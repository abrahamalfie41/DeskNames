// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DeskNames",
    platforms: [.macOS(.v13)],
    products: [.executable(name: "DeskNames", targets: ["DeskNames"])],
    targets: [
        .executableTarget(name: "DeskNames"),
        .testTarget(name: "DeskNamesTests", dependencies: ["DeskNames"])
    ],
    swiftLanguageModes: [.v5]
)
