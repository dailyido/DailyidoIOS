// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "DailyIDo",
    platforms: [
        .iOS(.v16)
    ],
    products: [
        .library(
            name: "DailyIDo",
            targets: ["DailyIDo"]),
    ],
    dependencies: [
        .package(url: "https://github.com/supabase/supabase-swift", from: "2.55.7"),
        .package(url: "https://github.com/RevenueCat/purchases-ios-spm.git", from: "5.103.1"),
        .package(url: "https://github.com/superwall/Superwall-iOS", from: "4.19.1"),
        .package(url: "https://github.com/ceeK/Solar", from: "4.0.1"),
        .package(url: "https://github.com/Paydirt-AI/paydirt-ios", from: "2.3.0"),
    ],
    targets: [
        .target(
            name: "DailyIDo",
            dependencies: [
                .product(name: "Supabase", package: "supabase-swift"),
                .product(name: "RevenueCat", package: "purchases-ios-spm"),
                .product(name: "SuperwallKit", package: "Superwall-iOS"),
                .product(name: "Solar", package: "Solar"),
                .product(name: "Paydirt", package: "paydirt-ios"),
            ]),
    ]
)
