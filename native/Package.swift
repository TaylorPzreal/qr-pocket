// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "QRPocket",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "QR Pocket", targets: ["QRPocket"]),
        .executable(name: "qrcli", targets: ["QRCLI"])
    ],
    targets: [
        .target(name: "QRPocketCore", path: "Sources/Core"),
        .executableTarget(name: "QRPocket", dependencies: ["QRPocketCore"], path: "Sources", exclude: ["Core", "CLI"], sources: ["App"], resources: [.copy("assets/logo.webp")]),
        .executableTarget(name: "QRCLI", dependencies: ["QRPocketCore"], path: "Sources/CLI"),
        .testTarget(name: "CoreTests", dependencies: ["QRPocketCore"], path: "Tests/CoreTests"),
        .testTarget(name: "AppTests", dependencies: ["QRPocket"], path: "Tests/AppTests")
    ]
)
