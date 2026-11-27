#!/usr/bin/env bash
set -euo pipefail

echo "== 1. 計算ロジックの自己点検"
python3 scripts/verify-logic.py

echo "== 2. YoruBatonCore SwiftPM テスト"
swift test --package-path Packages/YoruBatonCore

echo "== 3. TestFlight ビルド・アップロード"
bash scripts/ci-testflight.sh
