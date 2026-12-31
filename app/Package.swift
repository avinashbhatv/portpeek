// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "PortPeek",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "PortPeek", targets: ["PortPeek"]),
    ],
    targets: [
        .executableTarget(name: "PortPeek", path: "PortPeek", exclude: ["Resources"]),
        .testTarget(name: "PortPeekTests", dependencies: ["PortPeek"], path: "PortPeekTests"),
    ]
)
