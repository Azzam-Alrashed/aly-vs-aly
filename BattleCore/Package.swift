// swift-tools-version: 6.0
import PackageDescription

let package = Package(
  name: "BattleCore",
  platforms: [.iOS(.v18), .macOS(.v15)],
  products: [.library(name: "BattleCore", targets: ["BattleCore"])],
  targets: [
    .target(name: "BattleCore"),
    .testTarget(name: "BattleCoreTests", dependencies: ["BattleCore"]),
  ]
)
