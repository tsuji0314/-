import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/tracked_device.dart';

/// 登録デバイスとアプリ設定の永続化。
class StorageService {
  StorageService._(this._prefs);

  static const _devicesKey = 'tracked_devices_v1';
  static const _alertCooldownKey = 'alert_cooldown_seconds_v1';
  static const _keepScreenOnKey = 'keep_screen_on_v1';

  final SharedPreferences _prefs;

  static Future<StorageService> create() async {
    return StorageService._(await SharedPreferences.getInstance());
  }

  /// 保存済みの登録デバイスを読み出す。
  /// 壊れたレコードは黙って捨てて、読める分だけ返す。
  List<TrackedDevice> loadDevices() {
    final raw = _prefs.getStringList(_devicesKey);
    if (raw == null) return <TrackedDevice>[];

    final devices = <TrackedDevice>[];
    for (final entry in raw) {
      try {
        final json = jsonDecode(entry) as Map<String, dynamic>;
        devices.add(TrackedDevice.fromJson(json));
      } on Object {
        continue;
      }
    }
    return devices;
  }

  Future<void> saveDevices(Iterable<TrackedDevice> devices) {
    final raw = devices.map((d) => jsonEncode(d.toJson())).toList();
    return _prefs.setStringList(_devicesKey, raw);
  }

  /// 同じデバイスに対して次の通知を出すまでの最短間隔（秒）。
  int get alertCooldownSeconds => _prefs.getInt(_alertCooldownKey) ?? 60;

  Future<void> setAlertCooldownSeconds(int value) =>
      _prefs.setInt(_alertCooldownKey, value.clamp(10, 3600));

  /// 追跡中に画面を点けたままにするか。
  bool get keepScreenOn => _prefs.getBool(_keepScreenOnKey) ?? true;

  Future<void> setKeepScreenOn(bool value) =>
      _prefs.setBool(_keepScreenOnKey, value);
}
