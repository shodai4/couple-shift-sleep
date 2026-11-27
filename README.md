# よるバトン

赤ちゃんの夜を2人で交代する夫婦のための、当番・交代・親の睡眠をまとめるアプリ。
ネイティブ **SwiftUI + WidgetKit + UserNotifications + StoreKit 2 + CloudKit**、iOS 17.0 以上、iPhone（縦向き）。

- Bundle ID: `com.shodai4.coupleshiftsleep`（ウィジェット: `.widget`）
- App Group: `group.com.shodai4.coupleshiftsleep`
- iCloud（CloudKit）: `iCloud.com.shodai4.coupleshiftsleep`
- アプリ内課金: `com.shodai4.coupleshiftsleep.pro`（買い切り）

## 画面

| タブ | 中身 |
| --- | --- |
| 今夜 | いまの当番、次の交代までのカウントダウン、当番の棒、「いま交代」、「限界。代わって」、就寝の様子、さいきんのメモ |
| 記録 | 直近7日／30日の当番・睡眠・フリーDAYの収支、睡眠の開始と終了、フリーDAY、履歴 |
| 引き継ぎ | ミルク・おむつ・薬・機嫌・体温の札付きメモ、限界の合図の履歴 |
| 設定 | 呼び名、この端末の人、ペアリング、シフト（3つの時刻）、通知、Pro、版とリンク |

## 構成

```
.
├── project.yml                  XcodeGen の定義（.xcodeproj は生成物なので置かない）
├── Sources/                     アプリ本体
│   ├── YoruBatonApp.swift
│   ├── AppModel.swift           設定・記録・同期・課金の入口（@MainActor）
│   ├── AppSettings.swift        設定と、App Group への保存
│   ├── Theme.swift              色・書体・部品（暗い藍と月光）
│   ├── Store/
│   │   ├── ProStore.swift       StoreKit 2 の買い切りと復元、試すための切り替え
│   │   ├── SyncService.swift    CloudKit 公開DB＋AES-GCM（鍵はペアコードから）
│   │   └── NotificationScheduler.swift  交代の通知（ローカル）
│   └── Views/                   今夜・記録・引き継ぎ・設定・シフト・ペアリング
├── Widget/                      WidgetKit（小・中・ロック画面3種）
├── Packages/YoruBatonCore/      画面を持たない計算（XCTest 付き）
├── Resources/                   Info.plist（アプリ・ウィジェット）、entitlements、PrivacyInfo、Assets（アイコン）
├── scripts/                     verify-logic.py / check-syntax.py / generate_icon.py / ci-testflight.sh
├── docs/                        GitHub Pages（index・privacy・support・terms・提出用メタデータ）
└── .github/workflows/ios-build.yml
```

## 計算の中身（`Packages/YoruBatonCore`）

画面から切り離してあるので、Xcode なしでも `swift test` で確かめられる。

- **ShiftModels** 2交代の時間帯。日をまたぐ区間、隙間の「ふたりで」埋め、重なりの切り詰め、同じ当番のまとめ。
- **ShiftPlanner** 任意の時刻の当番、交代までの残り、進み具合、手動の交代（その時間帯の残りだけ）の切り分け、通知の時刻。
- **Balance** 当番・睡眠・フリーDAYの集計（期間で切り取る）、偏りの言い方。
- **PairCode / PairDigest** 6桁コードの生成・正規化・検証、鍵（SHA-256 32バイト）、レコード名。SHA-256 は標準の実装。
- **SyncModels** 同期するかたまり、記録ごとの新しいほう勝ち（削除も残す）、JSON。
- **TimeText / WidgetSnapshot** 言い回しの統一と、アプリ→ウィジェットの写し。

```bash
swift test --package-path Packages/YoruBatonCore
```

## ビルド

```bash
brew install xcodegen
xcodegen generate
open YoruBaton.xcodeproj
```

- 署名なしで通るか確かめる:
  ```bash
  xcodebuild build -project YoruBaton.xcodeproj -scheme YoruBaton \
    -destination 'generic/platform=iOS Simulator' \
    CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY=""
  ```
- Xcode で動かすときは、Signing & Capabilities に **App Groups** と **iCloud（CloudKit）** が入っていることを確かめる。
  入っていないと、同期は「つながりません」と出るだけで、端末内の機能はそのまま動く（落ちない設計）。

### App ID に必要な Capability（TestFlight の前に）

| 対象 | Capability |
| --- | --- |
| `com.shodai4.coupleshiftsleep` | App Groups（`group.com.shodai4.coupleshiftsleep`）、iCloud → CloudKit（`iCloud.com.shodai4.coupleshiftsleep`） |
| `com.shodai4.coupleshiftsleep.widget` | App Groups（同じもの） |

CloudKit のレコードタイプは `PairState`、項目は `payload`（String・暗号文）と `updatedAt`（Date）。
初回の書き込みで開発環境にできるので、本番前に CloudKit Dashboard で本番環境へ Deploy する。

## 同期のしくみと限界

- コード → SHA-256 → 32バイトの鍵。中身は **AES-GCM** で暗号化。レコード名も別のハッシュから作る（コードは残さない）。
- 公開DBでは**自分が作ったレコードしか書き換えられない**ため、1台に1件ずつ（`side` 0/1）置く。押し出すのは自分の分だけ、読み出しは両方、突き合わせは `SyncMerger`。
- アプリを開いている間、**20秒ごと**に取り寄せ、変わっていれば押し出す。閉じている間の即時プッシュは 1.0 では入れていない
  （次に開いたときに届く。SOS も同じ）。
- iCloud にサインインしていない・通信できない・公開DBが使えない、のどれでも落ちない。端末内だけで動く。

## 課金

- 無料: シフト、当番とカウントダウン、小さいウィジェット、睡眠・メモ・フリーDAY、7日の収支。
- Pro（買い切り）: ふたりの同期、中くらい＋ロック画面のウィジェット、30日の収支。
- 開発・TestFlight 用に「Proプレビュー」を持つ。**App Store 版では出ない**
  （`BuildChannel.allowsProPreview` = DEBUG か sandbox のレシートのときだけ）。

## 確認と CI

```bash
python3 scripts/verify-logic.py     # 計算の写しと自己点検（Swift と同じ期待値）
python3 scripts/check-syntax.py     # tree-sitter による構文点検（要 tree-sitter / tree-sitter-swift）
python3 scripts/generate_icon.py    # アイコンを作り直す（1024x1024・RGB・透過なし）
swift test --package-path Packages/YoruBatonCore
```

GitHub Actions（`.github/workflows/ios-build.yml`）:

1. `logic`（ubuntu）: verify-logic.py と check-syntax.py
2. `core`（macos-26）: `swift test`
3. `build`（macos-26）: xcodegen → 署名なしビルド
4. `testflight`（main のみ）: `scripts/ci-testflight.sh`
   Secrets: `APP_STORE_CONNECT_KEY_ID` / `APP_STORE_CONNECT_ISSUER_ID` / `APP_STORE_CONNECT_PRIVATE_KEY` / `APPLE_TEAM_ID`

## デザインの決めごと

- 下地は藍（#0A0E15）、文字は青みを落とした白、合図だけ月光（#9DB4D4）とくすんだ赤（#B77A70）。
- 原色の大きなボタンを置かない。押せるものは面の明るさで示す。
- 数字は等幅。単位は「2時間14分」「02:00」のように日本語で書く。英語の補足・絵文字は使わない。
- 1行に収めたい文には `lineLimit(1)` と `minimumScaleFactor` を付け、1〜2文字の孤立改行を避ける。
- 深夜に開く前提で、1画面に収まる密度にする（今夜タブはスクロールしても1画面半まで）。

## 公開前の残り

`docs/app-store-metadata.md` の「6. 公開前に必要な作業」を見る。価格とプライバシー回答は本人の判断が要る。
