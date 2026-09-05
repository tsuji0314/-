import 'dart:math' as math;

import 'package:flutter/material.dart';

/// 平滑化後 RSSI の推移を折れ線で描く小さなグラフ。
///
/// 距離ではなく RSSI をそのまま描くのは、距離が対数変換後の値で
/// 揺れ方が直感的に読み取りにくいため。上に行くほど電波が強い＝近い。
class RssiSparkline extends StatelessWidget {
  const RssiSparkline({
    super.key,
    required this.values,
    this.height = 72,
    this.minRssi = -100,
    this.maxRssi = -30,
  });

  /// 古い順に並んだ RSSI (dBm)。
  final List<double> values;
  final double height;
  final double minRssi;
  final double maxRssi;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    if (values.length < 2) {
      return SizedBox(
        height: height,
        child: Center(
          child: Text(
            'データを収集中…',
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ),
      );
    }

    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _SparklinePainter(
          values: values,
          minRssi: minRssi,
          maxRssi: maxRssi,
          lineColor: scheme.primary,
          fillColor: scheme.primary.withValues(alpha: 0.12),
          gridColor: scheme.outlineVariant,
        ),
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  _SparklinePainter({
    required this.values,
    required this.minRssi,
    required this.maxRssi,
    required this.lineColor,
    required this.fillColor,
    required this.gridColor,
  });

  final List<double> values;
  final double minRssi;
  final double maxRssi;
  final Color lineColor;
  final Color fillColor;
  final Color gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    // 実データの範囲に合わせて上下を少し広げる（全部同じ値でも潰れないように）。
    final lo = math.min(minRssi, values.reduce(math.min) - 2);
    final hi = math.max(maxRssi, values.reduce(math.max) + 2);
    final span = (hi - lo).abs() < 1 ? 1.0 : hi - lo;

    double yFor(double rssi) => size.height * (1 - (rssi - lo) / span);
    double xFor(int index) =>
        values.length == 1 ? 0 : size.width * index / (values.length - 1);

    // 水平グリッド。
    final grid = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (var i = 0; i <= 2; i++) {
      final y = size.height * i / 2;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    final path = Path()..moveTo(xFor(0), yFor(values.first));
    for (var i = 1; i < values.length; i++) {
      path.lineTo(xFor(i), yFor(values[i]));
    }

    final fill = Path.from(path)
      ..lineTo(xFor(values.length - 1), size.height)
      ..lineTo(xFor(0), size.height)
      ..close();
    canvas.drawPath(fill, Paint()..color = fillColor);

    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..color = lineColor,
    );
  }

  @override
  bool shouldRepaint(_SparklinePainter old) =>
      old.values.length != values.length ||
      (values.isNotEmpty && old.values.isNotEmpty && old.values.last != values.last);
}
