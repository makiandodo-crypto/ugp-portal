// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "UGP",
    platforms: [.iOS(.v17)],
    products: [.library(name: "UGP", targets: ["UGP"])],
    targets: [.target(name: "UGP", path: "Sources/UGP")]
)
