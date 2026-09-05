import 'proximity.dart';

/// ユーザーが登録した追跡対象デバイスの設定。
///
/// スキャンで得られる生の値（RSSI や最終検出時刻）はここには持たず、
/// [LiveReading] 側で保持する。このクラスは永続化される設定のみを扱う。
class TrackedDevice {
  TrackedDevice({
    required this.id,
    required this.name,
    this.txPowerAt1m = defaultTxPowerAt1m,
    this.environmentFactor = defaultEnvironmentFactor,
    double nearThresholdMeters = 1.5,
    double farThresholdMeters = 10.0,
    this.lostAfterSeconds = 30,
    this.alertMode = AlertMode.whenFar,
    this.enabled = true,
  })  : _nearThresholdMeters = nearThresholdMeters,
        _farThresholdMeters = farThresholdMeters;

  /// 1m 地点で観測される RSSI の一般的な既定値 (dBm)。
  static const int defaultTxPowerAt1m = -59;

  /// 対数距離経路損失モデルの経路損失指数 n。
  /// 2.0 = 見通しの良い自由空間、3.0 前後 = 屋内で遮蔽物あり。
  static const double defaultEnvironmentFactor = 2.0;

  /// プラットフォーム上のデバイス識別子。
  /// Android では MAC アドレス、iOS では CoreBluetooth の UUID。
  final String id;

  /// ユーザーが付けた名前。
  String name;

  /// 1m 地点での実測 RSSI (dBm)。校正で上書きされる。
  int txPowerAt1m;

  /// 経路損失指数 n。大きいほど電波が減衰しやすい環境。
  double environmentFactor;

  double _nearThresholdMeters;
  double _farThresholdMeters;

  /// この距離より内側なら「近く」。
  double get nearThresholdMeters => _nearThresholdMeters;

  /// この距離より外側なら「遠い」。
  double get farThresholdMeters => _farThresholdMeters;

  /// 近接閾値。離脱閾値を超えないように丸める。
  set nearThresholdMeters(double value) {
    _nearThresholdMeters = value.clamp(0.2, 100.0);
    if (_nearThresholdMeters >= _farThresholdMeters) {
      _farThresholdMeters = (_nearThresholdMeters + 0.5).clamp(0.3, 200.0);
    }
  }

  /// 離脱閾値。近接閾値を下回らないように丸める。
  set farThresholdMeters(double value) {
    _farThresholdMeters = value.clamp(0.3, 200.0);
    if (_farThresholdMeters <= _nearThresholdMeters) {
      _nearThresholdMeters = (_farThresholdMeters - 0.5).clamp(0.2, 100.0);
    }
  }

  /// この秒数だけアドバタイズが途絶えたら「見失い」とみなす。
  int lostAfterSeconds;

  AlertMode alertMode;

  /// false の間は追跡も通知も行わない。
  bool enabled;

  TrackedDevice copyWith({String? name}) => TrackedDevice(
        id: id,
        name: name ?? this.name,
        txPowerAt1m: txPowerAt1m,
        environmentFactor: environmentFactor,
        nearThresholdMeters: _nearThresholdMeters,
        farThresholdMeters: _farThresholdMeters,
        lostAfterSeconds: lostAfterSeconds,
        alertMode: alertMode,
        enabled: enabled,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'txPowerAt1m': txPowerAt1m,
        'environmentFactor': environmentFactor,
        'nearThresholdMeters': _nearThresholdMeters,
        'farThresholdMeters': _farThresholdMeters,
        'lostAfterSeconds': lostAfterSeconds,
        'alertMode': alertMode.name,
        'enabled': enabled,
      };

  /// 保存済み JSON から復元する。未知のキーや古い形式は既定値で補う。
  static TrackedDevice fromJson(Map<String, dynamic> json) {
    final near = (json['nearThresholdMeters'] as num?)?.toDouble() ?? 1.5;
    final far = (json['farThresholdMeters'] as num?)?.toDouble() ?? 10.0;
    return TrackedDevice(
      id: json['id'] as String,
      name: (json['name'] as String?)?.trim().isNotEmpty == true
          ? json['name'] as String
          : '名称未設定',
      txPowerAt1m: (json['txPowerAt1m'] as num?)?.toInt() ?? defaultTxPowerAt1m,
      environmentFactor: (json['environmentFactor'] as num?)?.toDouble() ??
          defaultEnvironmentFactor,
      nearThresholdMeters: near,
      farThresholdMeters: far > near ? far : near + 0.5,
      lostAfterSeconds: (json['lostAfterSeconds'] as num?)?.toInt() ?? 30,
      alertMode: AlertMode.values.firstWhere(
        (m) => m.name == json['alertMode'],
        orElse: () => AlertMode.whenFar,
      ),
      enabled: json['enabled'] as bool? ?? true,
    );
  }
}
