// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ClipboardManagerAllInOne",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .executable(name: "ClipboardManagerAllInOne", targets: ["ClipboardManagerAllInOne"])
    ],
    targets: [
        .executableTarget(
            name: "ClipboardManagerAllInOne",
            path: "Sources/ClipboardManagerAllInOne"
        ),
        .testTarget(
            name: "ClipboardManagerAllInOneTests",
            dependencies: ["ClipboardManagerAllInOne"],
            path: "Tests/ClipboardManagerAllInOneTests"
        )
    ]
)
