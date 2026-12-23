// swift-tools-version:5.9
import PackageDescription

// Felles kode uten skjermbilder: brukes av appen og Live Activity nå,
// og kan gjenbrukes av en Apple Watch-app senere.
let package = Package(
    name: "LoepeKit",
    platforms: [.iOS(.v17), .watchOS(.v10), .macOS(.v14)],
    products: [.library(name: "LoepeKit", targets: ["LoepeKit"])],
    targets: [
        .target(name: "LoepeKit"),
        .testTarget(name: "LoepeKitTests", dependencies: ["LoepeKit"]),
    ]
)
