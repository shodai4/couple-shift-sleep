#!/usr/bin/env bash
# よるバトン: GitHub Actions から App Store Connect（TestFlight）へ配信する。
#
# 必要な Secrets:
#   APP_STORE_CONNECT_KEY_ID / APP_STORE_CONNECT_ISSUER_ID /
#   APP_STORE_CONNECT_PRIVATE_KEY（.p8 の中身）/ APPLE_TEAM_ID
#
# 前提: App ID に次の2つが有効になっていること（自動署名でも初回は手当てが要る）
#   - App Groups: group.com.shodai4.coupleshiftsleep
#   - iCloud（CloudKit）: iCloud.com.shodai4.coupleshiftsleep
set -euo pipefail

APP_NAME="YoruBaton"
SCHEME="YoruBaton"
WIDGET_NAME="YoruBatonWidget"
BUILD_NUMBER="${BUILD_NUMBER:-1}"

: "${KEY_ID:?APP_STORE_CONNECT_KEY_ID is missing}"
: "${ISSUER_ID:?APP_STORE_CONNECT_ISSUER_ID is missing}"
: "${TEAM_ID:?APPLE_TEAM_ID is missing}"
: "${PRIVATE_KEY:?APP_STORE_CONNECT_PRIVATE_KEY is missing}"

echo "== Toolchain"
xcodebuild -version
swift --version

echo "== 計算ロジックの自己点検"
python3 scripts/verify-logic.py

echo "== 申告の確認（暗号化・App Group・ウィジェット）"
grep -A1 '<key>ITSAppUsesNonExemptEncryption</key>' Resources/Info.plist | grep -q '<false/>'
grep -A1 '<key>CFBundleDisplayName</key>' Resources/Info.plist | grep -q 'よるバトン'
grep -q 'com.apple.widgetkit-extension' Resources/WidgetInfo.plist
grep -q 'group.com.shodai4.coupleshiftsleep' Resources/YoruBaton.entitlements
grep -q 'group.com.shodai4.coupleshiftsleep' Resources/YoruBatonWidget.entitlements
grep -q 'iCloud.com.shodai4.coupleshiftsleep' Resources/YoruBaton.entitlements
grep -q 'group.com.shodai4.coupleshiftsleep' Packages/YoruBatonCore/Sources/YoruBatonCore/WidgetSnapshot.swift
test -s Resources/Assets.xcassets/AppIcon.appiconset/icon-1024.png
sips -g pixelWidth -g pixelHeight Resources/Assets.xcassets/AppIcon.appiconset/icon-1024.png | grep -q '1024'

echo "== XcodeGen"
if ! command -v xcodegen >/dev/null 2>&1; then
  brew install xcodegen
fi
xcodegen generate
xcodebuild -list -project "${APP_NAME}.xcodeproj"

echo "== App Store Connect の鍵を置く"
KEY_DIR="$HOME/.appstoreconnect/private_keys"
mkdir -p "$KEY_DIR"
printf '%s\n' "$PRIVATE_KEY" > "$KEY_DIR/AuthKey_${KEY_ID}.p8"
chmod 600 "$KEY_DIR/AuthKey_${KEY_ID}.p8"
KEY_PATH="$RUNNER_TEMP/AuthKey_${KEY_ID}.p8"
printf '%s\n' "$PRIVATE_KEY" > "$KEY_PATH"
chmod 600 "$KEY_PATH"

# 署名なしでアーカイブし、書き出し（export）で配布用に署名する。
echo "== Archive (build ${BUILD_NUMBER}, unsigned)"
ARCHIVE="$RUNNER_TEMP/${APP_NAME}.xcarchive"
rm -rf "$ARCHIVE"
xcodebuild archive \
  -project "${APP_NAME}.xcodeproj" \
  -scheme "$SCHEME" \
  -configuration Release \
  -destination 'generic/platform=iOS' \
  -archivePath "$ARCHIVE" \
  -allowProvisioningUpdates \
  -authenticationKeyPath "$KEY_PATH" \
  -authenticationKeyID "$KEY_ID" \
  -authenticationKeyIssuerID "$ISSUER_ID" \
  DEVELOPMENT_TEAM="$TEAM_ID" \
  CURRENT_PROJECT_VERSION="$BUILD_NUMBER" \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY=""

APP_PATH="$ARCHIVE/Products/Applications/${APP_NAME}.app"
test -d "$APP_PATH/PlugIns/${WIDGET_NAME}.appex"
echo "ウィジェットが入っています: $(basename "$APP_PATH/PlugIns/${WIDGET_NAME}.appex")"

if [ -d "$APP_PATH/Frameworks" ]; then
  for item in "$APP_PATH"/Frameworks/*; do
    [ -e "$item" ] || continue
    /usr/bin/codesign --force --sign - --timestamp=none "$item" >/dev/null 2>&1 || true
    if /usr/bin/codesign --verify --strict "$item" >/dev/null 2>&1; then
      echo "ad-hoc signed: $(basename "$item")"
    else
      echo "WARNING: 仮署名に失敗: $(basename "$item")"
    fi
  done
fi

echo "== ExportOptions"
EXPORT_OPTIONS="$RUNNER_TEMP/ExportOptions.plist"
rm -f "$EXPORT_OPTIONS"
plutil -create xml1 "$EXPORT_OPTIONS"
plutil -insert method -string app-store-connect "$EXPORT_OPTIONS"
plutil -insert teamID -string "$TEAM_ID" "$EXPORT_OPTIONS"
plutil -insert signingStyle -string automatic "$EXPORT_OPTIONS"
plutil -insert destination -string export "$EXPORT_OPTIONS"
plutil -insert manageAppVersionAndBuildNumber -bool false "$EXPORT_OPTIONS"
plutil -insert uploadSymbols -bool true "$EXPORT_OPTIONS"
plutil -insert stripSwiftSymbols -bool true "$EXPORT_OPTIONS"
plutil -lint "$EXPORT_OPTIONS"

echo "== Export IPA (cloud signing)"
EXPORT_DIR="$RUNNER_TEMP/export"
rm -rf "$EXPORT_DIR"
mkdir -p "$EXPORT_DIR"
xcodebuild -exportArchive \
  -archivePath "$ARCHIVE" \
  -exportOptionsPlist "$EXPORT_OPTIONS" \
  -exportPath "$EXPORT_DIR" \
  -allowProvisioningUpdates \
  -authenticationKeyPath "$KEY_PATH" \
  -authenticationKeyID "$KEY_ID" \
  -authenticationKeyIssuerID "$ISSUER_ID"

IPA=$(ls -1 "$EXPORT_DIR"/*.ipa | head -n 1)
test -n "$IPA"
echo "IPA: $IPA"
unzip -p "$IPA" "Payload/*.app/Info.plist" > "$RUNNER_TEMP/ipa-info.plist" || true
plutil -extract CFBundleIdentifier raw -o - "$RUNNER_TEMP/ipa-info.plist" || true
plutil -extract CFBundleShortVersionString raw -o - "$RUNNER_TEMP/ipa-info.plist" || true
plutil -extract CFBundleVersion raw -o - "$RUNNER_TEMP/ipa-info.plist" || true

echo "== ウィジェットの入れ子を確認"
CHECK_DIR="$RUNNER_TEMP/ipa-check"
rm -rf "$CHECK_DIR"
mkdir -p "$CHECK_DIR"
unzip -q "$IPA" -d "$CHECK_DIR"
test -d "$CHECK_DIR/Payload/${APP_NAME}.app/PlugIns/${WIDGET_NAME}.appex"

echo "== Upload to TestFlight"
xcrun altool --upload-app -f "$IPA" -t ios \
  --apiKey "$KEY_ID" --apiIssuer "$ISSUER_ID" --output-format json

echo "== Done: build ${BUILD_NUMBER} uploaded"
