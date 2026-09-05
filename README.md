# BLE 近接トラッカー

登録した Bluetooth (BLE) デバイスを追跡し、電波強度から距離を推定して
**「離れた」「近づいた」を通知する** Flutter アプリです。Android / iOS 両対応。

鍵・財布・リュックなどに付けた BLE タグを登録しておくと、置き忘れたときに
通知が飛び、探すときは距離メーターを見ながら近づけます。

---

## 主な機能

| 画面 | できること |
| --- | --- |
| **追跡** | 登録デバイスの現在の距離・状態・最終受信時刻を一覧。個別に追跡の ON/OFF |
| **スキャン** | 周辺の BLE デバイスを電波強度順に表示し、名前を付けて追跡対象に登録 |
| **詳細** | 距離メーター、RSSI の推移グラフ、しきい値・通知条件・校正の設定 |
| **設定** | 通知間隔、画面の常時点灯、仕組みと制約の説明 |

- **距離推定** — RSSI を中央値フィルタ＋指数移動平均で平滑化し、対数距離経路損失モデルで m に換算
- **状態判定** — `近く / 範囲内 / 遠い / 見失い` の 4 状態。しきい値の境目ではヒステリシスを効かせて通知の連発を防止
- **通知** — デバイスごとに「離れたら」「近づいたら」「両方」「通知しない」を選択。同一デバイスへの通知はクールダウン付き
- **校正** — 対象を約 1m 離した状態でボタンを押すと、その時点の RSSI を基準値に設定
- **推定ヒント** — アドバタイズの manufacturer data / service UUID から、AirTag・Tile・SmartTag などの種類を推測して表示

---

## セットアップ

### 前提

- Flutter **3.27 以上**（動作確認は 3.47.2 / Dart 3.13.2）
- Android は **minSdk 23 以上**、実機必須（エミュレータでは BLE スキャンできません）
- iOS は実機必須（シミュレータでは BLE を扱えません）

### 実行

```bash
flutter pub get
flutter run          # 実機を接続した状態で
```

`android/` と `ios/` は権限を追記済みの状態でコミットしてあるので、
そのまま実行できます。

### プラットフォーム設定を作り直したいとき

```bash
./tool/bootstrap.sh
```

`flutter create` でプラットフォーム側を再生成し、
`tool/patch_platform.py` が以下を自動で追記します（冪等）。

- `AndroidManifest.xml` — `BLUETOOTH_SCAN` (`neverForLocation`) / `BLUETOOTH_CONNECT` /
  Android 11 以前向けの `ACCESS_FINE_LOCATION` / `POST_NOTIFICATIONS` / `WAKE_LOCK`、
  および `android.hardware.bluetooth_le` の `uses-feature`
- `android/app/build.gradle.kts` — `minSdk = 23`
- `ios/Runner/Info.plist` — `NSBluetoothAlwaysUsageDescription` /
  `NSBluetoothPeripheralUsageDescription`

---

## 距離推定の仕組み

RSSI から距離への換算は対数距離経路損失モデルです。

```
d = 10 ^ ((txPowerAt1m - rssi) / (10 * n))
```

- `txPowerAt1m` — 1m 地点で観測される RSSI (dBm)。既定 `-59`、詳細画面で校正可能
- `n` — 環境係数（経路損失指数）。`2.0` = 見通しの良い自由空間、`3.0` 前後 = 屋内で遮蔽物あり

生の RSSI は同じ距離でも数 dBm 単位で跳ねるため、そのまま換算すると推定値が激しく振動します。
そこで `RssiFilter` で

1. 直近 5 サンプルの **中央値** を取って外れ値を落とし、
2. その中央値に **指数移動平均** (α=0.25) をかけて滑らかにする

という 2 段の平滑化を挟んでいます。

### 状態遷移とヒステリシス

`nextProximityState()` が純粋関数として状態遷移を決めます。
`近く` / `遠い` に入っている間だけしきい値を ±15% ずらすことで、
境界付近を行き来しても状態が振動せず、通知が連発しません。

```
        near*0.85   near   near*1.15        far*0.85   far   far*1.15
  ────────┼──────────┼─────────┼───────────────┼────────┼────────┼────────▶ 距離
       ←── 近く ──→                        ←── 遠い ──→
```

---

## 構成

```
lib/
├── main.dart                        エントリポイント / DI / テーマ
├── models/
│   ├── proximity.dart               ProximityState, AlertMode
│   ├── tracked_device.dart          登録デバイスの設定（永続化対象）
│   ├── discovered_device.dart       スキャンで見えた未登録デバイス
│   └── live_reading.dart            実行時のみ持つ計測値（RSSI 履歴・距離・状態）
├── services/
│   ├── ble_service.dart             flutter_blue_plus のラッパ / 権限リクエスト
│   ├── distance_estimator.dart      RssiFilter・距離換算・状態遷移（純粋ロジック）
│   ├── notification_service.dart    ローカル通知
│   ├── storage_service.dart         SharedPreferences への保存
│   └── vendor_hints.dart            アドバタイズからのベンダー / タグ種別の推定
├── state/
│   └── tracker_controller.dart      スキャン結果の取り込み・状態評価・通知発火
├── ui/                              画面（追跡 / スキャン / 詳細 / 設定）
└── widgets/
    ├── proximity_gauge.dart         対数目盛の距離メーター（CustomPainter）
    └── rssi_sparkline.dart          RSSI 推移グラフ（CustomPainter）
```

状態管理はパッケージを増やさず `ChangeNotifier` + `InheritedNotifier`（`TrackerScope`）で組んでいます。
グラフ類も外部ライブラリを使わず `CustomPainter` で描画しています。

---

## 開発

```bash
flutter analyze      # 静的解析
flutter test         # ユニットテスト / ウィジェットテスト
```

距離換算・フィルタ・状態遷移・永続化といった純粋ロジックは
`test/` でカバーしています（36 件）。

---

## 制約と注意

- **距離はあくまで推定値です。** 壁・人体・端末の向きで簡単に倍半分ずれます。
  「近い / 遠い」の目安として使ってください。
- **バックグラウンドでは動きません。** 現状はフォアグラウンド（画面を開いている間）のみスキャンします。
  アプリを閉じたりバックグラウンドに送ると、OS の制限でスキャンが停止または大幅に間引かれ、
  通知が届かなくなります。設定の「追跡中は画面を消さない」は、その緩和策です。
  - 常時監視したい場合は、Android は前面サービス (`foregroundServiceType="connectedDevice"`)、
    iOS は `bluetooth-central` の Background Mode ＋ service UUID を指定した
    復元付きスキャンの実装が別途必要です。
- **検出できるのは BLE のアドバタイズを出しているデバイスのみ**です。
  接続中の機器、classic Bluetooth のみの機器、プライバシー保護のため
  識別子を頻繁に変える機器（Apple の Find My ネットワークなど）は安定して追跡できません。
- **iOS のデバイス ID は端末ごとに異なる UUID** です。同じタグでも別の iPhone では別 ID になります。
- 検出結果と登録内容は端末内にのみ保存され、外部へ送信されません。

## 検証状況

この環境で確認済み:

- `flutter analyze` — 指摘 0 件
- `flutter test` — 36 件すべて成功
- `tool/patch_platform.py` — 生成直後のプロジェクトに対して適用・再適用（冪等性）を確認

未確認:

- **`flutter build apk` / `flutter build ios` は実行していません。**
  この環境では Android SDK の配布元がネットワークポリシーで遮断されており、
  Xcode もないためです。初回ビルド時に Gradle / CocoaPods 側の調整が必要になる可能性があります。
- **実機での BLE スキャン動作は未確認です。** BLE はエミュレータ・シミュレータでは扱えません。
