# CI

Workflow の実体は `.github/workflows/ios-build.yml` に置いてある（リポジトリ直下に置いたまま push すれば動く）。

- `logic`（ubuntu）: `scripts/verify-logic.py` と `scripts/check-syntax.py`
- `core`（macos-26）: `swift test --package-path Packages/YoruBatonCore`
- `build`（macos-26）: `xcodegen generate` → 署名なしビルド
- `testflight`（main のみ）: `scripts/ci-testflight.sh`（要 Secrets 4つ）

TestFlight の前に、App ID の Capability（App Groups / iCloud → CloudKit）を有効にしておくこと。
