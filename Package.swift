// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "acoustics-room",
    platforms: [.macOS(.v27), .iOS(.v27), .tvOS(.v27), .watchOS(.v27), .visionOS(.v27)],
    products: [.library(name: "Acoustics Room", targets: ["Acoustics Room"])],
    dependencies: [
        .package(url: "https://github.com/rule-codes/acoustics", branch: "main"),
        .package(url: "https://github.com/rule-codes/complex", branch: "main"),
        .package(url: "https://github.com/rule-codes/fourier", branch: "main"),
        .package(url: "https://github.com/rule-codes/iso-9613-1", branch: "main"),
        .package(url: "https://github.com/rule-codes/numeric", branch: "main"),
        .package(url: "https://github.com/rule-codes/point", branch: "main"),
        .package(url: "https://github.com/rule-codes/product", branch: "main", traits: ["Macro"]),
        .package(url: "https://github.com/rule-codes/standard-library-extensions", branch: "main"),
        .package(url: "https://github.com/rule-codes/vector", branch: "main"),
        .package(url: "https://github.com/rule-codes/random", branch: "main"),
    ],
    targets: [
        .target(
            name: "Acoustics Room",
            dependencies: [
                .product(name: "Acoustics", package: "acoustics"),
                .product(name: "Complex", package: "complex"),
                .product(name: "Fourier", package: "fourier"),
                .product(name: "ISO 9613-1", package: "iso-9613-1"),
                .product(name: "Numeric", package: "numeric"),
                .product(name: "Point", package: "point"),
                .product(name: "Product Macro", package: "product"),
                .product(name: "Standard Library Extensions", package: "standard-library-extensions"),
                .product(name: "Vector", package: "vector"),
            ]
        ),
        .testTarget(
            name: "Acoustics Room Tests",
            dependencies: [
                .target(name: "Acoustics Room"),
                .product(name: "Fourier", package: "fourier"),
                .product(name: "Standard Library Extensions Test Support", package: "standard-library-extensions"),
                .product(name: "Random", package: "random"),
            ]
        ),
    ],
    swiftLanguageModes: [.v6]
)

for target in package.targets where ![.system, .binary, .plugin, .macro].contains(target.type) {
    target.swiftSettings =
        (target.swiftSettings ?? []) + [
            .strictMemorySafety(),
            .enableUpcomingFeature("ExistentialAny"),
            .enableUpcomingFeature("InternalImportsByDefault"),
            .enableUpcomingFeature("MemberImportVisibility"),
            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
            .enableUpcomingFeature("InferIsolatedConformances"),
            .enableExperimentalFeature("Lifetimes"),
            .treatAllWarnings(as: .error),
        ]
}
