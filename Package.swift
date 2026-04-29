// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "PhotoExplorer",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "PhotoExplorer",
            path: "Sources/PhotoExplorer"
        )
    ]
)
