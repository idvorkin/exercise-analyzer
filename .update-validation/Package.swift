// swift-tools-version: 5.10
import Foundation
import PackageDescription

let package = Package(
  name: "UpdateValidation",
  platforms: [.macOS(.v14)],
  dependencies: [
    .package(name: "BugKit", path: ProcessInfo.processInfo.environment["VALIDATION_BUGKIT"] ?? "bug-kit")
  ],
  targets: [.executableTarget(name: "UpdateValidation", dependencies: [.product(name: "BugKit", package: "BugKit")])]
)
