/// スキャンで見えている（まだ登録していない）デバイスの 1 件分。
class DiscoveredDevice {
  DiscoveredDevice({
    required this.id,
    required this.name,
    required this.rssi,
    required this.lastSeen,
    required this.connectable,
    this.vendor,
    this.trackerType,
  });

  final String id;

  /// アドバタイズ名。空文字なら名前を出していないデバイス。
  final String name;
  final int rssi;
  final DateTime lastSeen;
  final bool connectable;

  /// manufacturer data から推定したベンダー名。
  final String? vendor;

  /// service UUID から推定した紛失防止タグの種類。
  final String? trackerType;

  /// 一覧に出す表示名。名前を出さないデバイスは ID の一部で代用する。
  String get displayName {
    if (name.trim().isNotEmpty) return name.trim();
    final tail = id.length > 8 ? id.substring(id.length - 8) : id;
    return '(名前なし) $tail';
  }
}
