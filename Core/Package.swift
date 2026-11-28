// swift-tools-version: 6.2
import PackageDescription

// The app's logic, apart from the app target in App/, so that `swift test`
// checks it without a simulator (ADR 0002).
let package = Package(
  name: "PhotoDupCleanerCore",
  platforms: [.iOS(.v26), .macOS(.v26)],
  products: [
    .library(name: "PhotoDupCleanerCore", targets: ["PhotoDupCleanerCore"])
  ],
  targets: [
    .target(
      name: "PhotoDupCleanerCore",
      swiftSettings: [.treatAllWarnings(as: .error)]
    ),
    .testTarget(
      name: "PhotoDupCleanerCoreTests",
      dependencies: ["PhotoDupCleanerCore"],
      swiftSettings: [.treatAllWarnings(as: .error)]
    ),
  ]
)
