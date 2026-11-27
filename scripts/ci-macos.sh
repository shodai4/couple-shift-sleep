#!/usr/bin/env bash
set -euo pipefail

# GitHub Actions の Secrets を scripts/ci-testflight.sh が期待する名前へ引き継ぐ。
export KEY_ID="${APP_STORE_CONNECT_KEY_ID:?APP_STORE_CONNECT_KEY_ID is missing}"
export ISSUER_ID="${APP_STORE_CONNECT_ISSUER_ID:?APP_STORE_CONNECT_ISSUER_ID is missing}"
export PRIVATE_KEY="${APP_STORE_CONNECT_PRIVATE_KEY:?APP_STORE_CONNECT_PRIVATE_KEY is missing}"
export TEAM_ID="${APPLE_TEAM_ID:?APPLE_TEAM_ID is missing}"
export BUILD_NUMBER="${GITHUB_RUN_NUMBER:-${BUILD_NUMBER:-1}}"

echo "== 1. 計算ロジックの自己点検"
python3 scripts/verify-logic.py

echo "== 2. YoruBatonCore SwiftPM テスト"
swift test --package-path Packages/YoruBatonCore

echo "== 3. TestFlight ビルド・アップロード（build ${BUILD_NUMBER}）"
bash scripts/ci-testflight.sh
