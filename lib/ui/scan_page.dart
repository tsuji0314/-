import 'package:flutter/material.dart';

import '../models/discovered_device.dart';
import '../state/tracker_controller.dart';
import 'tracker_scope.dart';

/// 周辺の BLE デバイスを一覧し、追跡対象として登録する画面。
class ScanPage extends StatefulWidget {
  const ScanPage({super.key});

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> {
  /// 名前を出さないデバイスを隠すか。既定では隠す（数が多すぎるため）。
  bool _namedOnly = true;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final controller = TrackerScope.of(context);
    final devices = _filter(controller.discoveredDevices);

    return Column(
      children: [
        _Filters(
          namedOnly: _namedOnly,
          onNamedOnlyChanged: (value) => setState(() => _namedOnly = value),
          onQueryChanged: (value) => setState(() => _query = value),
        ),
        Expanded(
          child: devices.isEmpty
              ? _EmptyScanState(isTracking: controller.isTracking)
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 24),
                  itemCount: devices.length,
                  itemBuilder: (context, index) => _DiscoveredTile(
                    device: devices[index],
                    controller: controller,
                  ),
                ),
        ),
      ],
    );
  }

  List<DiscoveredDevice> _filter(List<DiscoveredDevice> devices) {
    final query = _query.trim().toLowerCase();
    return devices.where((device) {
      if (_namedOnly && device.name.trim().isEmpty) return false;
      if (query.isEmpty) return true;
      return device.displayName.toLowerCase().contains(query) ||
          device.id.toLowerCase().contains(query);
    }).toList();
  }
}

class _Filters extends StatelessWidget {
  const _Filters({
    required this.namedOnly,
    required this.onNamedOnlyChanged,
    required this.onQueryChanged,
  });

  final bool namedOnly;
  final ValueChanged<bool> onNamedOnlyChanged;
  final ValueChanged<String> onQueryChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(
        children: [
          TextField(
            onChanged: onQueryChanged,
            decoration: const InputDecoration(
              isDense: true,
              prefixIcon: Icon(Icons.search),
              hintText: '名前 / ID で絞り込み',
              border: OutlineInputBorder(),
            ),
          ),
          Row(
            children: [
              Checkbox(
                value: namedOnly,
                onChanged: (value) => onNamedOnlyChanged(value ?? true),
              ),
              const Expanded(child: Text('名前のあるデバイスのみ表示')),
            ],
          ),
        ],
      ),
    );
  }
}

class _DiscoveredTile extends StatelessWidget {
  const _DiscoveredTile({required this.device, required this.controller});

  final DiscoveredDevice device;
  final TrackerController controller;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hints = <String>[
      if (device.trackerType != null) '推定: ${device.trackerType}',
      if (device.vendor != null) '推定ベンダー: ${device.vendor}',
      if (!device.connectable) '接続不可',
    ];

    return ListTile(
      leading: _SignalBars(rssi: device.rssi),
      title: Text(device.displayName, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${device.rssi} dBm · ${device.id}',
              maxLines: 1, overflow: TextOverflow.ellipsis),
          if (hints.isNotEmpty)
            Text(
              hints.join(' · '),
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: scheme.primary),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
        ],
      ),
      isThreeLine: hints.isNotEmpty,
      trailing: FilledButton.tonal(
        onPressed: () => _register(context),
        child: const Text('登録'),
      ),
    );
  }

  Future<void> _register(BuildContext context) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _NameDialog(initialName: device.displayName),
    );
    if (name == null) return;

    await controller.registerDevice(device, name: name);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text('$name を追跡対象に登録しました')));
  }
}

/// RSSI をおおまかな 4 段階のバーで表す。
class _SignalBars extends StatelessWidget {
  const _SignalBars({required this.rssi});

  final int rssi;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final level = switch (rssi) {
      >= -55 => 4,
      >= -70 => 3,
      >= -85 => 2,
      _ => 1,
    };

    return SizedBox(
      width: 28,
      height: 28,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(4, (index) {
          final active = index < level;
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 1),
            child: Container(
              width: 4,
              height: 7.0 * (index + 1),
              decoration: BoxDecoration(
                color: active ? scheme.primary : scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.initialName});

  final String initialName;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initialName);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('追跡対象として登録'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        decoration: const InputDecoration(
          labelText: '名前',
          hintText: '例: 鍵、財布、リュック',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('キャンセル'),
        ),
        FilledButton(
          onPressed: () {
            final name = _controller.text.trim();
            Navigator.of(context).pop(name.isEmpty ? widget.initialName : name);
          },
          child: const Text('登録'),
        ),
      ],
    );
  }
}

class _EmptyScanState extends StatelessWidget {
  const _EmptyScanState({required this.isTracking});

  final bool isTracking;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isTracking ? Icons.bluetooth_searching : Icons.bluetooth_disabled,
              size: 56,
              color: scheme.outline,
            ),
            const SizedBox(height: 16),
            Text(
              isTracking ? 'デバイスを探しています…' : 'スキャンが停止しています',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              isTracking
                  ? '見つからない場合は「名前のあるデバイスのみ表示」のチェックを外してみてください。'
                  : '右上の「開始」を押してスキャンを始めてください。',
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
