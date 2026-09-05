import 'package:flutter/material.dart';

import '../models/proximity.dart';

/// 距離の表示。1m 未満は cm、10m 未満は小数 1 桁、それ以上は整数。
String formatDistance(double? meters) {
  if (meters == null) return '—';
  if (meters < 1) return '約 ${(meters * 100).round()} cm';
  if (meters < 10) return '約 ${meters.toStringAsFixed(1)} m';
  return '約 ${meters.round()} m';
}

/// 閾値スライダーなど、目安値そのものを出すときの短い表記。
String formatThreshold(double meters) =>
    meters < 10 ? '${meters.toStringAsFixed(1)} m' : '${meters.round()} m';

/// 「3 秒前」「2 分前」のような相対時刻。
String formatSince(DateTime? at, DateTime now) {
  if (at == null) return '未受信';
  final seconds = now.difference(at).inSeconds;
  if (seconds <= 1) return 'たった今';
  if (seconds < 60) return '$seconds 秒前';
  final minutes = seconds ~/ 60;
  if (minutes < 60) return '$minutes 分前';
  return '${minutes ~/ 60} 時間前';
}

/// 状態ごとの色。近い＝緑、遠い＝橙、見失い＝赤。
Color proximityColor(ProximityState state, ColorScheme scheme) =>
    switch (state) {
      ProximityState.near => const Color(0xFF2E7D32),
      ProximityState.middle => const Color(0xFF1565C0),
      ProximityState.far => const Color(0xFFEF6C00),
      ProximityState.lost => scheme.error,
      ProximityState.unknown => scheme.outline,
    };

IconData proximityIcon(ProximityState state) => switch (state) {
      ProximityState.near => Icons.my_location,
      ProximityState.middle => Icons.location_searching,
      ProximityState.far => Icons.location_disabled,
      ProximityState.lost => Icons.signal_wifi_off,
      ProximityState.unknown => Icons.help_outline,
    };
