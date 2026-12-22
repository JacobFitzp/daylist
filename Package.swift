// swift-tools-version:5.9
import PackageDescription

// DaylistCore has no UI imports, so its tests also run on Linux.
var targets: [Target] = [
    .target(name: "DaylistCore"),
    .testTarget(name: "DaylistCoreTests", dependencies: ["DaylistCore"]),
]
#if os(macOS)
targets.append(.executableTarget(name: "Daylist", dependencies: ["DaylistCore"]))
#endif

let package = Package(name: "Daylist", platforms: [.macOS(.v14)], targets: targets)
