import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import '../state/tracker_controller.dart';
import 'scan_page.dart';
import 'settings_page.dart';
import 'tracker_scope.dart';
import 'tracking_page.dart';

/// 追跡 / スキャン / 設定の 3 タブ。
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _index = 0;

  static const _titles = ['追跡中のデバイス', '周辺をスキャン', '設定'];

  @override
  Widget build(BuildContext context) {
    final controller = TrackerScope.of(context);
    _showStatusMessage(controller);

    return Scaffold(
      appBar: AppBar(
        title: Text(_titles[_index]),
        actions: [
          if (_index != 2)
            _ScanToggle(controller: controller),
        ],
      ),
      body: Column(
        children: [
          if (!controller.isBluetoothOn) _BluetoothBanner(state: controller.adapterState),
          Expanded(
            child: IndexedStack(
              index: _index,
              children: const [TrackingPage(), ScanPage(), SettingsPage()],
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (index) => setState(() => _index = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.radar_outlined),
            selectedIcon: Icon(Icons.radar),
            label: '追跡',
          ),
          NavigationDestination(
            icon: Icon(Icons.bluetooth_searching_outlined),
            selectedIcon: Icon(Icons.bluetooth_searching),
            label: 'スキャン',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: '設定',
          ),
        ],
      ),
    );
  }

  /// コントローラが出したメッセージを SnackBar に流す。
  /// build 中に ScaffoldMessenger を触らないよう次フレームへ回す。
  void _showStatusMessage(TrackerController controller) {
    final message = controller.statusMessage;
    if (message == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(message)));
      controller.clearStatusMessage();
    });
  }
}

/// スキャンの開始 / 停止ボタン。
class _ScanToggle extends StatelessWidget {
  const _ScanToggle({required this.controller});

  final TrackerController controller;

  @override
  Widget build(BuildContext context) {
    if (controller.isBusy) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 20),
        child: Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }

    final tracking = controller.isTracking;
    return TextButton.icon(
      onPressed: controller.toggleTracking,
      icon: Icon(tracking ? Icons.stop_circle_outlined : Icons.play_circle_outline),
      label: Text(tracking ? '停止' : '開始'),
    );
  }
}

/// Bluetooth が使えない状態を知らせる帯。
class _BluetoothBanner extends StatelessWidget {
  const _BluetoothBanner({required this.state});

  final BluetoothAdapterState state;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final message = switch (state) {
      BluetoothAdapterState.off => 'Bluetooth がオフです。オンにしてください。',
      BluetoothAdapterState.unauthorized => 'Bluetooth の使用が許可されていません。',
      BluetoothAdapterState.unavailable => 'この端末では Bluetooth を利用できません。',
      _ => 'Bluetooth の状態を確認しています…',
    };

    return Material(
      color: scheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            Icon(Icons.bluetooth_disabled, size: 18, color: scheme.onErrorContainer),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: TextStyle(color: scheme.onErrorContainer),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
