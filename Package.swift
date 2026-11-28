// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "DeathAdder",
    platforms: [.macOS(.v14)],
    targets: [
        .target(
            name: "CRazerUSB",
            linkerSettings: [.linkedFramework("IOKit"), .linkedFramework("CoreFoundation")]
        ),
        .target(name: "DeathAdderKit", dependencies: ["CRazerUSB"]),
        .executableTarget(name: "DeathAdder", dependencies: ["DeathAdderKit"]),
        .testTarget(name: "DeathAdderKitTests", dependencies: ["DeathAdderKit"]),
    ]
)
