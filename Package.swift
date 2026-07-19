// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "VideoKit",
    platforms: [
        .iOS(.v15),
    ],
    products: [
        .library(
            name: "VideoKit",
            targets: ["VideoKit"]
        ),
    ],
    dependencies: [
        // Add third-party dependencies here, e.g.:
        // .package(url: "https://github.com/Alamofire/Alamofire.git", from: "5.9.0"),
    ],
    targets: [
        .target(
            name: "VideoKit",
            dependencies: [],
            path: "Sources/VideoKit"
        ),
        .testTarget(
            name: "VideoKitTests",
            dependencies: ["VideoKit"],
            path: "Tests/VideoKitTests"
        ),
    ]
)
