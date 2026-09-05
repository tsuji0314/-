import 'package:flutter/material.dart';

import '../models/live_reading.dart';
import '../models/proximity.dart';
import '../models/tracked_device.dart';
import 'device_detail_page.dart';
import 'format.dart';
import 'tracker_scope.dart';

/// 登録済みデバイスの現在の距離と状態の一覧。
class TrackingPage extends StatelessWidget {
  const TrackingPage({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = TrackerScope.of(context);
    final devices = controller.trackedDevices;

    if (devices.isEmpty) {
      return const _EmptyState();
    }

    final now = DateTime.now();
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
      itemCount: devices.length + 1,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        if (index == devices.length) {
          return _TrackingHint(isTracking: controller.isTracking);
        }
        final device = devices[index];
        return _DeviceCard(
          device: device,
          reading: controller.reading(device.id),
          now: now,
          isTracking: controller.isTracking,
        );
      },
    );
  }
}

class _DeviceCard extends StatelessWidget {
  const _DeviceCard({
    required this.device,
    required this.reading,
    required this.now,
    required this.isTracking,
  });

  final TrackedDevice device;
  final LiveReading? reading;
  final DateTime now;
  final bool isTracking;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final controller = TrackerScope.read(context);
    final state = device.enabled ? (reading?.state ?? ProximityState.unknown)
        : ProximityState.unknown;
    final color = proximityColor(state, scheme);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => DeviceDetailPage(deviceId: device.id),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: color.withValues(alpha: 0.15),
                foregroundColor: color,
                child: Icon(proximityIcon(state)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      device.name,
                      style: Theme.of(context).textTheme.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      device.enabled
                          ? '${state.label} · ${formatDistance(reading?.distanceMeters)}'
                          : '追跡オフ',
                      style: Theme.of(context)
                          .textTheme
                          .bodyMedium
                          ?.copyWith(color: color, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      device.enabled
                          ? '${reading?.lastRawRssi ?? '—'} dBm · '
                              '${formatSince(reading?.lastSeen, now)} · '
                              '${device.alertMode.label}'
                          : device.id,
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: scheme.onSurfaceVariant),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Switch(
                value: device.enabled,
                onChanged: (value) => controller.updateDevice(
                  device.id,
                  (d) => d.enabled = value,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TrackingHint extends StatelessWidget {
  const _TrackingHint({required this.isTracking});

  final bool isTracking;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Text(
        isTracking
            ? 'スキャン中です。距離は電波強度からの推定値で、遮蔽物や向きで大きく変わります。'
            : '右上の「開始」を押すとスキャンが始まり、距離の更新と通知が有効になります。',
        textAlign: TextAlign.center,
        style: Theme.of(context)
            .textTheme
            .bodySmall
            ?.copyWith(color: scheme.onSurfaceVariant),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.radar, size: 56, color: scheme.outline),
            const SizedBox(height: 16),
            Text(
              '追跡するデバイスがまだありません',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              '「スキャン」タブで周辺の Bluetooth デバイスを探し、'
              '追跡したいものを登録してください。',
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
