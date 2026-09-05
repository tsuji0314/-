import 'dart:math' as math;

import '../models/proximity.dart';
import '../models/tracked_device.dart';

/// 生の RSSI を平滑化するフィルタ。
///
/// BLE の RSSI は同じ距離でも数 dBm 単位で跳ねるため、そのまま距離に変換すると
/// 推定値が激しく振動する。ここでは
///   1. 直近 [windowSize] サンプルの中央値を取って外れ値を落とし、
///   2. その中央値に指数移動平均をかけて滑らかにする
/// の 2 段構えにしている。
class RssiFilter {
  RssiFilter({this.windowSize = 5, this.alpha = 0.25})
      : assert(windowSize > 0),
        assert(alpha > 0 && alpha <= 1);

  /// 中央値を取る窓幅。
  final int windowSize;

  /// 指数移動平均の係数。大きいほど新しい値に素早く追従する。
  final double alpha;

  final List<int> _window = <int>[];
  double? _ema;

  /// 平滑化済み RSSI。まだサンプルが無ければ null。
  double? get value => _ema;

  /// サンプルを 1 つ追加し、平滑化後の値を返す。
  double add(int rssi) {
    _window.add(rssi);
    if (_window.length > windowSize) {
      _window.removeAt(0);
    }
    final sorted = List<int>.from(_window)..sort();
    final median = sorted[sorted.length ~/ 2].toDouble();
    final ema = _ema;
    _ema = ema == null ? median : alpha * median + (1 - alpha) * ema;
    return _ema!;
  }

  void reset() {
    _window.clear();
    _ema = null;
  }
}

/// 対数距離経路損失モデルで RSSI から距離 (m) を推定する。
///
///     d = 10 ^ ((txPowerAt1m - rssi) / (10 * n))
///
/// これはあくまで目安で、遮蔽物・体の向き・端末の個体差で簡単に倍半分ずれる。
/// UI では常に「約 N m」として提示すること。
double estimateDistanceMeters({
  required double rssi,
  required int txPowerAt1m,
  required double environmentFactor,
}) {
  final n = environmentFactor <= 0
      ? TrackedDevice.defaultEnvironmentFactor
      : environmentFactor;
  final ratio = (txPowerAt1m - rssi) / (10 * n);
  final meters = math.pow(10, ratio).toDouble();
  // 0.05m 未満 / 500m 超は物理的に無意味なので丸める。
  return meters.clamp(0.05, 500.0);
}

/// 近さの状態遷移を決める純粋関数。
///
/// 閾値の境目で状態が往復して通知が連発するのを防ぐため、いま [current] が
/// [ProximityState.near] / [ProximityState.far] にいる場合だけ
/// [hysteresis] の分だけ閾値を広げて「抜けにくく」している。
ProximityState nextProximityState({
  required ProximityState current,
  required double? distanceMeters,
  required bool isStale,
  required TrackedDevice device,
  double hysteresis = 0.15,
}) {
  if (isStale || distanceMeters == null) {
    return ProximityState.lost;
  }
  final near = device.nearThresholdMeters;
  final far = device.farThresholdMeters;
  final d = distanceMeters;

  switch (current) {
    case ProximityState.near:
      // 近接状態からは、閾値を hysteresis 分だけ上回るまで抜けない。
      if (d > far * (1 + hysteresis)) return ProximityState.far;
      if (d > near * (1 + hysteresis)) return ProximityState.middle;
      return ProximityState.near;
    case ProximityState.far:
      // 離脱状態からは、閾値を hysteresis 分だけ下回るまで戻らない。
      if (d < near * (1 - hysteresis)) return ProximityState.near;
      if (d < far * (1 - hysteresis)) return ProximityState.middle;
      return ProximityState.far;
    case ProximityState.unknown:
    case ProximityState.middle:
    case ProximityState.lost:
      // 中間帯・未検出・見失いからは素の閾値で判定する。
      if (d <= near) return ProximityState.near;
      if (d >= far) return ProximityState.far;
      return ProximityState.middle;
  }
}
