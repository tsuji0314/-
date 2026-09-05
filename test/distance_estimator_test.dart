import 'package:ble_proximity_tracker/models/proximity.dart';
import 'package:ble_proximity_tracker/models/tracked_device.dart';
import 'package:ble_proximity_tracker/services/distance_estimator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('estimateDistanceMeters', () {
    test('基準 RSSI と同じ値なら 1m になる', () {
      final d = estimateDistanceMeters(
        rssi: -59,
        txPowerAt1m: -59,
        environmentFactor: 2.0,
      );
      expect(d, closeTo(1.0, 0.001));
    });

    test('n=2 で 20dB 弱くなると 10 倍の距離になる', () {
      final d = estimateDistanceMeters(
        rssi: -79,
        txPowerAt1m: -59,
        environmentFactor: 2.0,
      );
      expect(d, closeTo(10.0, 0.01));
    });

    test('RSSI が強いほど距離は短くなる', () {
      double at(int rssi) => estimateDistanceMeters(
            rssi: rssi.toDouble(),
            txPowerAt1m: -59,
            environmentFactor: 2.0,
          );
      expect(at(-50), lessThan(at(-70)));
    });

    test('環境係数が大きいほど同じ RSSI でも近いと推定される', () {
      double at(double n) => estimateDistanceMeters(
            rssi: -79,
            txPowerAt1m: -59,
            environmentFactor: n,
          );
      expect(at(3.0), lessThan(at(2.0)));
    });

    test('不正な環境係数は既定値で計算される', () {
      final d = estimateDistanceMeters(
        rssi: -79,
        txPowerAt1m: -59,
        environmentFactor: 0,
      );
      expect(d, closeTo(10.0, 0.01));
    });
  });

  group('RssiFilter', () {
    test('最初のサンプルはそのまま返る', () {
      expect(RssiFilter().add(-60), closeTo(-60, 0.001));
    });

    test('単発の外れ値は中央値フィルタで吸収される', () {
      final filter = RssiFilter(windowSize: 5, alpha: 1.0);
      for (final v in [-60, -60, -60, -60]) {
        filter.add(v);
      }
      // 1 サンプルだけ大きく外れても中央値は -60 のまま。
      expect(filter.add(-95), closeTo(-60, 0.001));
    });

    test('継続的な変化には追従する', () {
      final filter = RssiFilter();
      for (var i = 0; i < 40; i++) {
        filter.add(-90);
      }
      expect(filter.value, closeTo(-90, 1.0));
    });

    test('reset で状態が消える', () {
      final filter = RssiFilter()..add(-60);
      filter.reset();
      expect(filter.value, isNull);
    });
  });

  group('nextProximityState', () {
    final device = TrackedDevice(
      id: 'aa',
      name: 'テスト',
      nearThresholdMeters: 2,
      farThresholdMeters: 10,
    );

    ProximityState next(ProximityState current, double? distance,
            {bool stale = false}) =>
        nextProximityState(
          current: current,
          distanceMeters: distance,
          isStale: stale,
          device: device,
        );

    test('受信が途切れたら見失いになる', () {
      expect(next(ProximityState.near, 1.0, stale: true), ProximityState.lost);
      expect(next(ProximityState.near, null), ProximityState.lost);
    });

    test('未検出からは素の閾値で判定する', () {
      expect(next(ProximityState.unknown, 1.0), ProximityState.near);
      expect(next(ProximityState.unknown, 5.0), ProximityState.middle);
      expect(next(ProximityState.unknown, 12.0), ProximityState.far);
    });

    test('近接状態はヒステリシスの内側では維持される', () {
      // 近接閾値 2m + 15% = 2.3m までは near のまま。
      expect(next(ProximityState.near, 2.2), ProximityState.near);
      expect(next(ProximityState.near, 2.4), ProximityState.middle);
    });

    test('離脱状態はヒステリシスの内側では維持される', () {
      // 離脱閾値 10m - 15% = 8.5m を下回るまで far のまま。
      expect(next(ProximityState.far, 8.8), ProximityState.far);
      expect(next(ProximityState.far, 8.0), ProximityState.middle);
    });

    test('離脱状態から一気に近づけば近接になる', () {
      expect(next(ProximityState.far, 1.0), ProximityState.near);
    });

    test('見失いから復帰したら素の閾値で判定する', () {
      expect(next(ProximityState.lost, 1.5), ProximityState.near);
      expect(next(ProximityState.lost, 20.0), ProximityState.far);
    });

    test('閾値ぎりぎりを往復しても状態が振動しない', () {
      var state = ProximityState.middle;
      // 2m 前後を揺れ動く入力。near に入った後は 2.3m を超えるまで戻らない。
      for (final d in [1.9, 2.1, 1.95, 2.2, 2.05]) {
        state = next(state, d);
      }
      expect(state, ProximityState.near);
    });
  });
}
