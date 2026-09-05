import 'package:ble_proximity_tracker/models/proximity.dart';
import 'package:ble_proximity_tracker/models/tracked_device.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('TrackedDevice のしきい値', () {
    test('近接閾値を離脱閾値より大きくすると離脱側が押し上げられる', () {
      final device = TrackedDevice(
        id: 'a',
        name: 'x',
        nearThresholdMeters: 1,
        farThresholdMeters: 5,
      );
      device.nearThresholdMeters = 8;
      expect(device.nearThresholdMeters, 8);
      expect(device.farThresholdMeters, greaterThan(8));
    });

    test('離脱閾値を近接閾値より小さくすると近接側が押し下げられる', () {
      final device = TrackedDevice(
        id: 'a',
        name: 'x',
        nearThresholdMeters: 5,
        farThresholdMeters: 20,
      );
      device.farThresholdMeters = 3;
      expect(device.farThresholdMeters, 3);
      expect(device.nearThresholdMeters, lessThan(3));
    });
  });

  group('TrackedDevice の JSON 変換', () {
    test('往復しても値が保たれる', () {
      final original = TrackedDevice(
        id: 'AA:BB:CC:DD:EE:FF',
        name: '鍵',
        txPowerAt1m: -64,
        environmentFactor: 2.7,
        nearThresholdMeters: 1.2,
        farThresholdMeters: 8.5,
        lostAfterSeconds: 45,
        alertMode: AlertMode.both,
        enabled: false,
      );

      final restored = TrackedDevice.fromJson(original.toJson());

      expect(restored.id, original.id);
      expect(restored.name, original.name);
      expect(restored.txPowerAt1m, original.txPowerAt1m);
      expect(restored.environmentFactor, original.environmentFactor);
      expect(restored.nearThresholdMeters, original.nearThresholdMeters);
      expect(restored.farThresholdMeters, original.farThresholdMeters);
      expect(restored.lostAfterSeconds, original.lostAfterSeconds);
      expect(restored.alertMode, original.alertMode);
      expect(restored.enabled, original.enabled);
    });

    test('欠けたキーは既定値で補われる', () {
      final restored = TrackedDevice.fromJson({'id': 'x'});

      expect(restored.name, '名称未設定');
      expect(restored.txPowerAt1m, TrackedDevice.defaultTxPowerAt1m);
      expect(restored.environmentFactor, TrackedDevice.defaultEnvironmentFactor);
      expect(restored.alertMode, AlertMode.whenFar);
      expect(restored.enabled, isTrue);
      expect(restored.nearThresholdMeters, lessThan(restored.farThresholdMeters));
    });

    test('不正な閾値の組み合わせは補正される', () {
      final restored = TrackedDevice.fromJson({
        'id': 'x',
        'nearThresholdMeters': 10.0,
        'farThresholdMeters': 2.0,
      });
      expect(restored.farThresholdMeters, greaterThan(restored.nearThresholdMeters));
    });

    test('未知の alertMode は既定値になる', () {
      final restored =
          TrackedDevice.fromJson({'id': 'x', 'alertMode': 'somethingElse'});
      expect(restored.alertMode, AlertMode.whenFar);
    });
  });

  group('AlertMode', () {
    test('通知対象の判定', () {
      expect(AlertMode.none.alertsOnFar, isFalse);
      expect(AlertMode.none.alertsOnNear, isFalse);
      expect(AlertMode.whenFar.alertsOnFar, isTrue);
      expect(AlertMode.whenFar.alertsOnNear, isFalse);
      expect(AlertMode.whenNear.alertsOnNear, isTrue);
      expect(AlertMode.whenNear.alertsOnFar, isFalse);
      expect(AlertMode.both.alertsOnFar, isTrue);
      expect(AlertMode.both.alertsOnNear, isTrue);
    });
  });
}
