// swift-tools-version: 5.9
import PackageDescription

// Keep module cache locations intact for the linker and dsymutil.
// The bundle script strips and audits the staged release executable.
let package = Package(
    name: "PrismPointer",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "PrismPointer", targets: ["PrismPointer"])],
    targets: [
        .target(name: "Contour", cSettings: [
            .unsafeFlags(["-g0"], .when(configuration: .release))
        ]),
        .executableTarget(name: "PrismPointer", dependencies: ["Contour"], swiftSettings: [
            .unsafeFlags(["-gnone"], .when(configuration: .release))
        ])
    ],
    cLanguageStandard: .c11
)
