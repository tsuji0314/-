import 'dart:collection';

import '../services/distance_estimator.dart';
import 'proximity.dart';

/// 追跡中の 1 台について、実行時にだけ持つ計測値。
///
/// 永続化はしない。アプリを再起動したら再びスキャンして埋め直す。
class LiveReading {
  LiveReading({this.historyLength = 60});

  /// グラフ表示用に保持する平滑化 RSSI の点数。
  final int historyLength;

  final RssiFilter _filter = RssiFilter();
  final ListQueue<double> _history = ListQueue<double>();

  DateTime? lastSeen;
  int? lastRawRssi;
  double? smoothedRssi;
  double? distanceMeters;
  ProximityState state = ProximityState.unknown;
  DateTime? lastAlertAt;

  /// 古い順に並んだ平滑化 RSSI の履歴。
  List<double> get history => List<double>.unmodifiable(_history);

  bool get hasReading => smoothedRssi != null;

  /// スキャン結果を 1 件取り込む。
  void addSample({
    required int rssi,
    required DateTime at,
    required int txPowerAt1m,
    required double environmentFactor,
  }) {
    lastRawRssi = rssi;
    lastSeen = at;
    final smoothed = _filter.add(rssi);
    smoothedRssi = smoothed;
    distanceMeters = estimateDistanceMeters(
      rssi: smoothed,
      txPowerAt1m: txPowerAt1m,
      environmentFactor: environmentFactor,
    );

    _history.addLast(smoothed);
    while (_history.length > historyLength) {
      _history.removeFirst();
    }
  }

  /// 校正や閾値変更で推定をやり直したいときに、距離だけ再計算する。
  void recomputeDistance({
    required int txPowerAt1m,
    required double environmentFactor,
  }) {
    final smoothed = smoothedRssi;
    if (smoothed == null) return;
    distanceMeters = estimateDistanceMeters(
      rssi: smoothed,
      txPowerAt1m: txPowerAt1m,
      environmentFactor: environmentFactor,
    );
  }

  /// [lostAfterSeconds] の間アドバタイズが無ければ true。
  bool isStale(DateTime now, int lostAfterSeconds) {
    final seen = lastSeen;
    if (seen == null) return true;
    return now.difference(seen).inSeconds >= lostAfterSeconds;
  }

  void reset() {
    _filter.reset();
    _history.clear();
    lastSeen = null;
    lastRawRssi = null;
    smoothedRssi = null;
    distanceMeters = null;
    state = ProximityState.unknown;
    lastAlertAt = null;
  }
}
