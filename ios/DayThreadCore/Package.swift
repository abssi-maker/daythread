// swift-tools-version:5.9
import PackageDescription

let package = Package(
  name: "DayThreadCore",
  platforms: [.iOS(.v17), .macOS(.v14)],
  products: [.library(name: "DayThreadCore", targets: ["DayThreadCore"])],
  targets: [
    .target(name: "DayThreadCore"),
    .testTarget(name: "DayThreadCoreTests", dependencies: ["DayThreadCore"]),
  ]
)
