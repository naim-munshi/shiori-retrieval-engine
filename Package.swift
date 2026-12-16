// swift-tools-version: 5.9
import PackageDescription
let package = Package(
    name: "Shiori",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "ShioriCore", targets: ["ShioriCore"]),
        .library(name: "ShioriApple", targets: ["ShioriApple"]),
        .executable(name: "shiori-eval", targets: ["ShioriEval"]),
        .executable(name: "shiori-model-check", targets: ["ShioriModelCheck"]),
        .executable(name: "shiori-benchmark", targets: ["ShioriBenchmark"])
    ],
    targets: [
        .systemLibrary(name: "CSQLite", pkgConfig: "sqlite3", providers: [.apt(["libsqlite3-dev"])]),
        .target(name: "ShioriCore", dependencies: ["CSQLite"]),
        .target(name: "ShioriApple", dependencies: ["ShioriCore"]),
        .executableTarget(name: "ShioriEval", dependencies: ["ShioriCore"]),
        .executableTarget(name: "ShioriModelCheck", dependencies: ["ShioriCore", "ShioriApple"]),
        .executableTarget(name: "ShioriBenchmark", dependencies: ["ShioriCore", "ShioriApple"]),
        .testTarget(name: "ShioriCoreTests", dependencies: ["ShioriCore"])
    ]
)
