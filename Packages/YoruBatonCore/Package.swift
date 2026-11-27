// swift-tools-version: 5.9
import PackageDescription

/// 当番の判定・交代までの時間・睡眠と休息の集計・ペアコードといった、
/// 画面を持たない計算だけをまとめた。アプリとウィジェットの両方が読み、
/// macOS 上で `swift test` を通せるように Foundation だけで書いている。
let package = Package(
    name: "YoruBatonCore",
    platforms: [
        .iOS(.v17),
        .macOS(.v13),
    ],
    products: [
        .library(name: "YoruBatonCore", targets: ["YoruBatonCore"]),
    ],
    targets: [
        .target(
            name: "YoruBatonCore",
            path: "Sources/YoruBatonCore"
        ),
        .testTarget(
            name: "YoruBatonCoreTests",
            dependencies: ["YoruBatonCore"],
            path: "Tests/YoruBatonCoreTests"
        ),
    ]
)
