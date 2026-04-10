// swift-tools-version: 5.9
import PackageDescription

let package = Package(
  name: "ReactorKit",
  platforms: [
    .iOS(.v17),
    .macOS(.v14),
    .tvOS(.v17),
    .watchOS(.v10),
  ],
  products: [
    .library(name: "ReactorKit", targets: ["ReactorKit"])
  ],
  targets: [
    .target(
      name: "ReactorKit",
      path: "Sources/ReactorKit"
    ),
    .testTarget(
      name: "ReactorKitTests",
      dependencies: ["ReactorKit"],
      path: "Tests/ReactorKitTests"
    ),
  ]
)
