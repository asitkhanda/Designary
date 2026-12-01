// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Designary",
    platforms: [.iOS(.v26)],
    products: [
        .library(name: "DesignaryCore", targets: ["DesignaryCore"]),
        .library(name: "DesignaryGlow", targets: ["DesignaryGlow"]),
        .library(name: "DesignaryMicButton", targets: ["DesignaryMicButton"]),
    ],
    targets: [
        .target(name: "DesignaryCore"),
        .target(name: "DesignaryGlow", dependencies: ["DesignaryCore"]),
        .target(name: "DesignaryMicButton", dependencies: ["DesignaryCore"], resources: [.process("Resources")]),
        .testTarget(name: "DesignaryMicButtonTests", dependencies: ["DesignaryMicButton", "DesignaryGlow"]),
        .testTarget(name: "DesignaryGlowTests", dependencies: ["DesignaryGlow"]),
        .testTarget(name: "DesignaryCoreTests", dependencies: ["DesignaryCore"]),
    ],
    swiftLanguageModes: [.v6]
)
