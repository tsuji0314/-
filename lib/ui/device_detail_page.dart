import 'package:flutter/material.dart';

import '../models/proximity.dart';
import '../models/tracked_device.dart';
import '../widgets/proximity_gauge.dart';
import '../widgets/rssi_sparkline.dart';
import 'format.dart';
import 'tracker_scope.dart';

/// 1 台分の詳細と設定。
class DeviceDetailPage extends StatelessWidget {
  const DeviceDetailPage({super.key, required this.deviceId});

  final String deviceId;

  @override
  Widget build(BuildContext context) {
    final controller = TrackerScope.of(context);
    final device = controller.device(deviceId);

    // 削除直後はこのページを閉じる。
    if (device == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) Navigator.of(context).maybePop();
      });
      return const Scaffold(body: SizedBox.shrink());
    }

    final reading = controller.reading(deviceId);
    final state = reading?.state ?? ProximityState.unknown;

    return Scaffold(
      appBar: AppBar(
        title: Text(device.name),
        actions: [
          IconButton(
            tooltip: '名前を変更',
            icon: const Icon(Icons.drive_file_rename_outline),
            onPressed: () => _rename(context, device),
          ),
          IconButton(
            tooltip: '削除',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _confirmDelete(context, device),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          ProximityGauge(
            distanceMeters: reading?.distanceMeters,
            state: state,
            nearThreshold: device.nearThresholdMeters,
            farThreshold: device.farThresholdMeters,
          ),
          const SizedBox(height: 8),
          _StatsRow(
            rssi: reading?.lastRawRssi,
            smoothed: reading?.smoothedRssi,
            lastSeen: reading?.lastSeen,
          ),
          const SizedBox(height: 16),
          _Section(
            title: '電波強度の推移',
            child: RssiSparkline(values: reading?.history ?? const []),
          ),
          _Section(
            title: '通知',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                InputDecorator(
                  decoration: const InputDecoration(
                    labelText: '通知するタイミング',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<AlertMode>(
                      value: device.alertMode,
                      isExpanded: true,
                      items: [
                        for (final mode in AlertMode.values)
                          DropdownMenuItem<AlertMode>(
                            value: mode,
                            child: Text(mode.label),
                          ),
                      ],
                      onChanged: (mode) {
                        if (mode == null) return;
                        controller.updateDevice(
                          deviceId,
                          (d) => d.alertMode = mode,
                        );
                      },
                    ),
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('このデバイスを追跡する'),
                  value: device.enabled,
                  onChanged: (value) =>
                      controller.updateDevice(deviceId, (d) => d.enabled = value),
                ),
              ],
            ),
          ),
          _Section(
            title: '距離のしきい値',
            child: Column(
              children: [
                _SliderRow(
                  label: '接近とみなす距離',
                  value: device.nearThresholdMeters,
                  min: 0.5,
                  max: 20,
                  format: formatThreshold,
                  onChanged: (value) => controller.updateDevice(
                    deviceId,
                    (d) => d.nearThresholdMeters = value,
                  ),
                ),
                _SliderRow(
                  label: '離脱とみなす距離',
                  value: device.farThresholdMeters,
                  min: 1,
                  max: 60,
                  format: formatThreshold,
                  onChanged: (value) => controller.updateDevice(
                    deviceId,
                    (d) => d.farThresholdMeters = value,
                  ),
                ),
                _SliderRow(
                  label: '見失いと判定するまでの時間',
                  value: device.lostAfterSeconds.toDouble(),
                  min: 10,
                  max: 300,
                  divisions: 29,
                  format: (v) => '${v.round()} 秒',
                  onChanged: (value) => controller.updateDevice(
                    deviceId,
                    (d) => d.lostAfterSeconds = value.round(),
                  ),
                ),
              ],
            ),
          ),
          _Section(
            title: '距離推定の校正',
            subtitle: '距離は RSSI からの推定値です。実際の環境に合わせて調整すると精度が上がります。',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _SliderRow(
                  label: '1m 地点の基準 RSSI',
                  value: device.txPowerAt1m.toDouble(),
                  min: -100,
                  max: -30,
                  divisions: 70,
                  format: (v) => '${v.round()} dBm',
                  onChanged: (value) => controller.updateDevice(
                    deviceId,
                    (d) => d.txPowerAt1m = value.round(),
                  ),
                ),
                _SliderRow(
                  label: '環境係数 n（大きいほど遮蔽が多い）',
                  value: device.environmentFactor,
                  min: 1.6,
                  max: 4.0,
                  divisions: 24,
                  format: (v) => v.toStringAsFixed(1),
                  onChanged: (value) => controller.updateDevice(
                    deviceId,
                    (d) => d.environmentFactor = value,
                  ),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  icon: const Icon(Icons.straighten),
                  label: const Text('いまの位置を 1m として校正'),
                  onPressed: reading?.hasReading == true
                      ? () => controller.calibrateAtOneMeter(deviceId)
                      : null,
                ),
                const SizedBox(height: 4),
                Text(
                  'デバイスを本体から約 1m 離した状態で押してください。',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
              ],
            ),
          ),
          _Section(
            title: 'デバイス ID',
            child: SelectableText(
              device.id,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _rename(BuildContext context, TrackedDevice device) async {
    final controller = TrackerScope.read(context);
    final textController = TextEditingController(text: device.name);
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('名前を変更'),
        content: TextField(controller: textController, autofocus: true),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('キャンセル'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(textController.text.trim()),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    textController.dispose();
    if (name == null || name.isEmpty) return;
    await controller.updateDevice(device.id, (d) => d.name = name);
  }

  Future<void> _confirmDelete(BuildContext context, TrackedDevice device) async {
    final controller = TrackerScope.read(context);
    final navigator = Navigator.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('${device.name} を削除しますか？'),
        content: const Text('追跡設定と校正値が失われます。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('キャンセル'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('削除'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await controller.removeDevice(device.id);
    navigator.maybePop();
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow({
    required this.rssi,
    required this.smoothed,
    required this.lastSeen,
  });

  final int? rssi;
  final double? smoothed;
  final DateTime? lastSeen;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: [
        _Stat(label: '生 RSSI', value: rssi == null ? '—' : '$rssi dBm'),
        _Stat(
          label: '平滑化後',
          value: smoothed == null ? '—' : '${smoothed!.toStringAsFixed(1)} dBm',
        ),
        _Stat(label: '最終受信', value: formatSince(lastSeen, DateTime.now())),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Text(value, style: Theme.of(context).textTheme.titleSmall),
        Text(
          label,
          style: Theme.of(context)
              .textTheme
              .bodySmall
              ?.copyWith(color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child, this.subtitle});

  final String title;
  final String? subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleSmall),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(
              subtitle!,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.format,
    required this.onChanged,
    this.divisions,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final int? divisions;
  final String Function(double) format;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    // 設定値が範囲外でも Slider が assert で落ちないように丸める。
    final clamped = value.clamp(min, max);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(child: Text(label)),
            Text(format(clamped), style: Theme.of(context).textTheme.titleSmall),
          ],
        ),
        Slider(
          value: clamped,
          min: min,
          max: max,
          divisions: divisions,
          onChanged: onChanged,
        ),
      ],
    );
  }
}
