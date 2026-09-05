import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/proximity.dart';
import '../ui/format.dart';

/// 推定距離を対数目盛の円弧メーターで表示する。
///
/// BLE の距離推定は近距離で分解能が高く遠距離でほぼ潰れるので、
/// 線形目盛ではなく [minMeters]–[maxMeters] の対数目盛にしている。
class ProximityGauge extends StatelessWidget {
  const ProximityGauge({
    super.key,
    required this.distanceMeters,
    required this.state,
    required this.nearThreshold,
    required this.farThreshold,
    this.minMeters = 0.2,
    this.maxMeters = 50,
  });

  final double? distanceMeters;
  final ProximityState state;
  final double nearThreshold;
  final double farThreshold;
  final double minMeters;
  final double maxMeters;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = proximityColor(state, scheme);

    return AspectRatio(
      aspectRatio: 1.6,
      child: CustomPaint(
        painter: _GaugePainter(
          distanceMeters: distanceMeters,
          nearThreshold: nearThreshold,
          farThreshold: farThreshold,
          minMeters: minMeters,
          maxMeters: maxMeters,
          color: color,
          trackColor: scheme.surfaceContainerHighest,
          nearZoneColor: proximityColor(ProximityState.near, scheme),
          farZoneColor: proximityColor(ProximityState.far, scheme),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 24),
              Icon(proximityIcon(state), color: color, size: 28),
              const SizedBox(height: 4),
              Text(
                formatDistance(distanceMeters),
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(color: color, fontWeight: FontWeight.w600),
              ),
              Text(
                state.label,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GaugePainter extends CustomPainter {
  _GaugePainter({
    required this.distanceMeters,
    required this.nearThreshold,
    required this.farThreshold,
    required this.minMeters,
    required this.maxMeters,
    required this.color,
    required this.trackColor,
    required this.nearZoneColor,
    required this.farZoneColor,
  });

  static const _startAngle = math.pi * 0.85;
  static const _sweep = math.pi * 1.3;

  final double? distanceMeters;
  final double nearThreshold;
  final double farThreshold;
  final double minMeters;
  final double maxMeters;
  final Color color;
  final Color trackColor;
  final Color nearZoneColor;
  final Color farZoneColor;

  /// 距離を 0.0–1.0 の目盛位置へ写す（対数）。
  double _fraction(double meters) {
    final clamped = meters.clamp(minMeters, maxMeters);
    final lo = math.log(minMeters);
    final hi = math.log(maxMeters);
    return ((math.log(clamped) - lo) / (hi - lo)).clamp(0.0, 1.0);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.height * 0.11;
    final rect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      size.width - stroke,
      (size.height - stroke) * 2,
    );

    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;

    // 目盛全体。
    canvas.drawArc(rect, _startAngle, _sweep, false, base..color = trackColor);

    // 近接ゾーン（目盛の始まり〜近接閾値）。
    final nearEnd = _fraction(nearThreshold);
    canvas.drawArc(
      rect,
      _startAngle,
      _sweep * nearEnd,
      false,
      base..color = nearZoneColor.withValues(alpha: 0.35),
    );

    // 離脱ゾーン（離脱閾値〜目盛の終わり）。
    final farStart = _fraction(farThreshold);
    canvas.drawArc(
      rect,
      _startAngle + _sweep * farStart,
      _sweep * (1 - farStart),
      false,
      base..color = farZoneColor.withValues(alpha: 0.35),
    );

    // 現在値の針。
    final meters = distanceMeters;
    if (meters == null) return;
    final angle = _startAngle + _sweep * _fraction(meters);
    canvas.drawArc(
      rect,
      angle - 0.02,
      0.04,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke * 1.5
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_GaugePainter old) =>
      old.distanceMeters != distanceMeters ||
      old.nearThreshold != nearThreshold ||
      old.farThreshold != farThreshold ||
      old.color != color;
}
