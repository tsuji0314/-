#!/usr/bin/env bash
# プラットフォーム側 (android/ ios/) を生成して、BLE に必要な権限を追記する。
#
#   ./tool/bootstrap.sh
#
# 何度実行しても安全。lib/ 以下は flutter create に上書きさせない。
set -euo pipefail

cd "$(dirname "$0")/.."

if ! command -v flutter >/dev/null 2>&1; then
  echo 'flutter が PATH にありません。https://docs.flutter.dev/get-started/install を参照してください。' >&2
  exit 1
fi

echo '==> プラットフォーム側を生成'
# --platforms を指定すると android/ ios/ だけが作られる。
# 既存の lib/ pubspec.yaml は flutter create では上書きされない。
flutter create . \
  --project-name ble_proximity_tracker \
  --org com.example \
  --platforms android,ios

echo '==> 権限と minSdk を追記'
python3 tool/patch_platform.py

echo '==> 依存関係を取得'
flutter pub get

echo
echo '完了しました。次のコマンドで実行できます:'
echo '  flutter run            # 実機に接続して実行'
echo '  flutter test           # ユニットテスト'
echo '  flutter analyze        # 静的解析'
echo
echo '注意: BLE スキャンはエミュレータ/シミュレータでは動きません。実機で確認してください。'
