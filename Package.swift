// swift-tools-version: 5.9
import PackageDescription

let package = Package(
  name: "LumiImageStudio", platforms: [.macOS(.v14)],
  targets: [
    .executableTarget(
      name: "LumiImageStudio", path: ".",
      exclude: ["script", "Windows", "docs", "README.md", "Resources"])
  ])
