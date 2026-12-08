// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Pasty",
    platforms: [.macOS(.v26)],
    products: [
        .executable(name: "Pasty", targets: ["Pasty"]),
        .library(name: "PastyCore", targets: ["PastyCore"]),
    ],
    dependencies: [
        .package(url: "https://github.com/groue/GRDB.swift.git", from: "7.12.0"),
    ],
    targets: [
        .target(
            name: "PastyCore",
            dependencies: [.product(name: "GRDB", package: "GRDB.swift")]
        ),
        .executableTarget(
            name: "Pasty",
            dependencies: ["PastyCore"],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
        .testTarget(
            name: "PastyCoreTests",
            dependencies: ["PastyCore", .product(name: "GRDB", package: "GRDB.swift")]
        ),
    ]
)
