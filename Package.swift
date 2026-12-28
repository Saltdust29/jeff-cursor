// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "JeffCursor",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "JeffCursor", targets: ["JeffCursor"])
    ],
    targets: [
        .executableTarget(
            name: "JeffCursor",
            path: "Sources/JeffCursor",
            resources: [
                .copy("Resources")
            ],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SceneKit"),
                .linkedFramework("Metal"),
                .linkedFramework("QuartzCore"),
                .linkedFramework("CoreAudio"),
                .linkedFramework("AudioToolbox")
            ]
        )
    ]
)
