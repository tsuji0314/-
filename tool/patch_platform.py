#!/usr/bin/env python3
"""flutter create が生成したプラットフォーム設定に、BLE に必要な権限を追記する。

何度実行しても結果が変わらない（冪等）ように作ってある。
"""
from __future__ import annotations

import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent

ANDROID_PERMISSIONS = """
    <!-- ▼ BLE スキャンに必要な権限 (tool/patch_platform.py が追記) -->
    <!-- Android 11 以前 -->
    <uses-permission android:name="android.permission.BLUETOOTH" android:maxSdkVersion="30" />
    <uses-permission android:name="android.permission.BLUETOOTH_ADMIN" android:maxSdkVersion="30" />
    <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" android:maxSdkVersion="30" />
    <!-- Android 12 以降。位置の推定には使わないので neverForLocation を宣言する。 -->
    <uses-permission
        android:name="android.permission.BLUETOOTH_SCAN"
        android:usesPermissionFlags="neverForLocation"
        tools:targetApi="s" />
    <uses-permission android:name="android.permission.BLUETOOTH_CONNECT" />
    <!-- 接近・離脱の通知 (Android 13 以降) -->
    <uses-permission android:name="android.permission.POST_NOTIFICATIONS" />
    <!-- 追跡中に画面を点けたままにする -->
    <uses-permission android:name="android.permission.WAKE_LOCK" />
    <!-- BLE 非対応端末をストアの配信対象から外す -->
    <uses-feature android:name="android.hardware.bluetooth_le" android:required="true" />
    <!-- ▲ ここまで -->
"""

IOS_KEYS = {
    'NSBluetoothAlwaysUsageDescription':
        '周辺の Bluetooth デバイスを検出し、登録した持ち物との距離を推定するために使用します。',
    'NSBluetoothPeripheralUsageDescription':
        '周辺の Bluetooth デバイスを検出するために使用します。',
}

MARKER = 'tool/patch_platform.py が追記'


def patch_android_manifest() -> str:
    path = ROOT / 'android/app/src/main/AndroidManifest.xml'
    if not path.exists():
        return f'skip: {path} がありません'

    text = path.read_text(encoding='utf-8')
    if MARKER in text:
        return 'ok (変更なし): AndroidManifest.xml'

    # tools 名前空間が無いと tools:targetApi が解決できない。
    if 'xmlns:tools' not in text:
        text = text.replace(
            '<manifest xmlns:android="http://schemas.android.com/apk/res/android"',
            '<manifest xmlns:android="http://schemas.android.com/apk/res/android"\n'
            '    xmlns:tools="http://schemas.android.com/tools"',
            1,
        )

    match = re.search(r'^\s*<application\b', text, re.MULTILINE)
    if not match:
        return 'ERROR: <application> タグが見つかりません'

    text = text[:match.start()] + ANDROID_PERMISSIONS + text[match.start():]
    path.write_text(text, encoding='utf-8')
    return 'patched: AndroidManifest.xml'


def patch_android_min_sdk() -> str:
    """flutter_blue_plus / permission_handler が要求する minSdk 23 を保証する。"""
    for name in ('build.gradle.kts', 'build.gradle'):
        path = ROOT / 'android/app' / name
        if not path.exists():
            continue
        text = path.read_text(encoding='utf-8')
        patched, count = re.subn(
            r'minSdk(?:Version)?\s*=?\s*(?:flutter\.minSdkVersion|\d+)',
            'minSdk = 23' if name.endswith('.kts') else 'minSdkVersion 23',
            text,
            count=1,
        )
        if count == 0:
            return f'warn: {name} に minSdk の記述が見つかりません（手動で 23 以上にしてください）'
        if patched == text:
            return f'ok (変更なし): {name}'
        path.write_text(patched, encoding='utf-8')
        return f'patched: {name} (minSdk 23)'
    return 'skip: android/app/build.gradle(.kts) がありません'


def patch_ios_plist() -> str:
    path = ROOT / 'ios/Runner/Info.plist'
    if not path.exists():
        return f'skip: {path} がありません'

    text = path.read_text(encoding='utf-8')
    additions = [
        f'\t<key>{key}</key>\n\t<string>{value}</string>\n'
        for key, value in IOS_KEYS.items()
        if f'<key>{key}</key>' not in text
    ]
    if not additions:
        return 'ok (変更なし): Info.plist'

    # ルート <dict> の閉じタグの直前に差し込む。
    index = text.rfind('</dict>')
    if index == -1:
        return 'ERROR: Info.plist の </dict> が見つかりません'

    text = text[:index] + ''.join(additions) + text[index:]
    path.write_text(text, encoding='utf-8')
    return f'patched: Info.plist ({len(additions)} 件のキーを追加)'


def main() -> int:
    results = [
        patch_android_manifest(),
        patch_android_min_sdk(),
        patch_ios_plist(),
    ]
    for line in results:
        print(line)
    return 1 if any(line.startswith('ERROR') for line in results) else 0


if __name__ == '__main__':
    sys.exit(main())
