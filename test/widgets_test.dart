import 'package:ble_proximity_tracker/models/proximity.dart';
import 'package:ble_proximity_tracker/ui/format.dart';
import 'package:ble_proximity_tracker/widgets/proximity_gauge.dart';
import 'package:ble_proximity_tracker/widgets/rssi_sparkline.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap(Widget child) => MaterialApp(
      theme: ThemeData(useMaterial3: true),
      home: Scaffold(body: Center(child: child)),
    );

void main() {
  group('formatDistance', () {
    test('1m 未満は cm 表示', () => expect(formatDistance(0.42), '約 42 cm'));
    test('10m 未満は小数 1 桁', () => expect(formatDistance(3.44), '約 3.4 m'));
    test('10m 以上は整数', () => expect(formatDistance(12.6), '約 13 m'));
    test('未計測は — ', () => expect(formatDistance(null), '—'));
  });

  group('formatSince', () {
    final now = DateTime(2026, 1, 1, 12, 0, 0);
    test('未受信', () => expect(formatSince(null, now), '未受信'));
    test('直近', () {
      expect(formatSince(now.subtract(const Duration(seconds: 1)), now), 'たった今');
    });
    test('秒', () {
      expect(formatSince(now.subtract(const Duration(seconds: 30)), now), '30 秒前');
    });
    test('分', () {
      expect(formatSince(now.subtract(const Duration(minutes: 5)), now), '5 分前');
    });
    test('時間', () {
      expect(formatSince(now.subtract(const Duration(hours: 3)), now), '3 時間前');
    });
  });

  testWidgets('ProximityGauge は距離と状態を表示する', (tester) async {
    await tester.pumpWidget(_wrap(const ProximityGauge(
      distanceMeters: 3.4,
      state: ProximityState.middle,
      nearThreshold: 2,
      farThreshold: 10,
    )));

    expect(find.text('約 3.4 m'), findsOneWidget);
    expect(find.text('範囲内'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ProximityGauge は未計測でも描画できる', (tester) async {
    await tester.pumpWidget(_wrap(const ProximityGauge(
      distanceMeters: null,
      state: ProximityState.unknown,
      nearThreshold: 2,
      farThreshold: 10,
    )));

    expect(find.text('—'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('RssiSparkline はデータ不足のとき案内を出す', (tester) async {
    await tester.pumpWidget(_wrap(const RssiSparkline(values: [])));
    expect(find.text('データを収集中…'), findsOneWidget);
  });

  testWidgets('RssiSparkline は値が同じでも描画できる', (tester) async {
    // 全点が同値だと縦軸のレンジが 0 になるため、ゼロ除算しないことの確認。
    await tester.pumpWidget(_wrap(
      const SizedBox(width: 200, child: RssiSparkline(values: [-70, -70, -70])),
    ));
    expect(tester.takeException(), isNull);
  });
}
