// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "BlobCat",
    platforms: [.macOS(.v13)],
    targets: [
        .target(name: "PetCore"),
        .executableTarget(name: "BlobCat", dependencies: ["PetCore"]),
        .executableTarget(name: "PetCoreTests", dependencies: ["PetCore"], path: "Tests/PetCoreTests"),
    ]
)
