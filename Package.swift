// swift-tools-version:5.9
import PackageDescription

var targets: [Target] = [
    .target(name: "SpaceloupeCore"),
    .testTarget(name: "SpaceloupeCoreTests", dependencies: ["SpaceloupeCore"]),
]
#if os(macOS)
targets.append(.executableTarget(name: "Spaceloupe", dependencies: ["SpaceloupeCore"]))
#endif

let package = Package(name: "Spaceloupe", platforms: [.macOS(.v13)], targets: targets)
