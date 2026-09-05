/// アドバタイズの中身から「たぶんこの種類のデバイス」を推測する補助。
///
/// BLE のアドバタイズはベンダーが自由に決められるため、ここでの判定は
/// あくまで推定。UI でも「推定」と明示して表示すること。
library;

/// Bluetooth SIG が割り当てている企業識別子（manufacturer data のキー）。
const Map<int, String> _companyIds = {
  0x004C: 'Apple',
  0x0075: 'Samsung',
  0x0006: 'Microsoft',
  0x00E0: 'Google',
  0x0087: 'Garmin',
  0x0157: 'Huawei',
  0x02E5: 'Espressif',
  0x0499: 'Ruuvi',
};

/// 紛失防止タグでよく使われる 16bit サービス UUID。
const Map<String, String> _trackerServiceUuids = {
  'fd44': 'Apple Find My (AirTag など)',
  'feed': 'Tile',
  'feec': 'Tile',
  'fd5a': 'Samsung SmartTag',
  'fd59': 'Samsung SmartTag',
  'fe33': 'Chipolo',
};

/// 推定されるベンダー名。判定できなければ null。
String? guessVendor(Iterable<int> manufacturerIds) {
  for (final id in manufacturerIds) {
    final name = _companyIds[id];
    if (name != null) return name;
  }
  return null;
}

/// 紛失防止タグらしさの推定ラベル。判定できなければ null。
///
/// [serviceUuids] は 128bit 形式（例: `0000fd44-0000-1000-8000-00805f9b34fb`）でも
/// 16bit の短縮形（例: `fd44`）でも受け付ける。
String? guessTrackerType(Iterable<String> serviceUuids) {
  for (final raw in serviceUuids) {
    final uuid = raw.toLowerCase();
    // 128bit 形式なら 16bit 部分だけを取り出す。
    final short = uuid.length >= 8 ? uuid.substring(4, 8) : uuid;
    final hit = _trackerServiceUuids[short] ?? _trackerServiceUuids[uuid];
    if (hit != null) return hit;
  }
  return null;
}
