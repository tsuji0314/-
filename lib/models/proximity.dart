/// 追跡デバイスの「近さ」の状態。
///
/// [middle] は [near] と [far] のどちらの閾値も跨いでいない中間帯で、
/// ヒステリシスの緩衝地帯として機能する。
enum ProximityState {
  /// まだ一度も検出していない。
  unknown,

  /// 近接閾値の内側。
  near,

  /// 近接閾値と離脱閾値の間。
  middle,

  /// 離脱閾値の外側（まだ電波は届いている）。
  far,

  /// 一定時間アドバタイズが届いていない。
  lost,
}

extension ProximityStateLabel on ProximityState {
  String get label => switch (this) {
        ProximityState.unknown => '未検出',
        ProximityState.near => '近く',
        ProximityState.middle => '範囲内',
        ProximityState.far => '遠い',
        ProximityState.lost => '見失い',
      };
}

/// どのタイミングで通知するか。
enum AlertMode {
  /// 通知しない（表示のみ）。
  none,

  /// 離れた / 見失ったときに通知（忘れ物防止）。
  whenFar,

  /// 近づいたときに通知（探し物モード）。
  whenNear,

  /// 両方。
  both;

  String get label => switch (this) {
        AlertMode.none => '通知しない',
        AlertMode.whenFar => '離れたら通知',
        AlertMode.whenNear => '近づいたら通知',
        AlertMode.both => '両方通知',
      };

  bool get alertsOnFar => this == AlertMode.whenFar || this == AlertMode.both;
  bool get alertsOnNear => this == AlertMode.whenNear || this == AlertMode.both;
}
