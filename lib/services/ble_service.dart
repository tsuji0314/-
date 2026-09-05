import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';

/// 権限リクエストの結果。
class PermissionOutcome {
  const PermissionOutcome({required this.granted, this.message});

  final bool granted;

  /// 拒否された場合にユーザーへ見せる理由。
  final String? message;
}

/// flutter_blue_plus の薄いラッパ。
///
/// スキャンは常に 1 本だけ動かし、その結果を [scanResults] として
/// スキャン画面と追跡ロジックの両方に流す。Android は 30 秒間に 5 回を超えて
/// スキャンを開始するとサイレントに抑制されるため、開始/停止を細かく
/// 繰り返さずに継続スキャンを維持する方針にしている。
class BleService {
  StreamSubscription<List<ScanResult>>? _resultsSub;
  final StreamController<List<ScanResult>> _results =
      StreamController<List<ScanResult>>.broadcast();

  /// 継続的に流れてくるスキャン結果。
  Stream<List<ScanResult>> get scanResults => _results.stream;

  /// Bluetooth アダプタの状態（オン / オフ / 未許可など）。
  Stream<BluetoothAdapterState> get adapterState => FlutterBluePlus.adapterState;

  BluetoothAdapterState get adapterStateNow => FlutterBluePlus.adapterStateNow;

  bool get isScanning => FlutterBluePlus.isScanningNow;

  /// この端末が BLE に対応しているか。
  Future<bool> get isSupported => FlutterBluePlus.isSupported;

  /// スキャンに必要な権限をまとめて要求する。
  ///
  /// Android 12 以降は BLUETOOTH_SCAN / BLUETOOTH_CONNECT、
  /// Android 11 以前は位置情報が必要。permission_handler は端末の
  /// API レベルに応じて実際に必要なものだけを聞いてくるため、
  /// ここでは両方を投げて結果を見る。
  Future<PermissionOutcome> ensurePermissions() async {
    if (Platform.isAndroid) {
      final statuses = await [
        Permission.bluetoothScan,
        Permission.bluetoothConnect,
        Permission.locationWhenInUse,
        Permission.notification,
      ].request();

      final scan = statuses[Permission.bluetoothScan];
      final location = statuses[Permission.locationWhenInUse];
      // Android 12+ では bluetoothScan、11 以前では location のどちらかが
      // 許可されていればスキャン結果が届く。
      final canScan = (scan?.isGranted ?? false) || (location?.isGranted ?? false);
      if (!canScan) {
        final permanentlyDenied = (scan?.isPermanentlyDenied ?? false) ||
            (location?.isPermanentlyDenied ?? false);
        return PermissionOutcome(
          granted: false,
          message: permanentlyDenied
              ? 'Bluetooth のスキャン権限が拒否されています。端末の設定アプリから許可してください。'
              : 'Bluetooth のスキャン権限が必要です。',
        );
      }
      return const PermissionOutcome(granted: true);
    }

    if (Platform.isIOS) {
      final bluetooth = await Permission.bluetooth.request();
      await Permission.notification.request();
      if (bluetooth.isPermanentlyDenied) {
        return const PermissionOutcome(
          granted: false,
          message: 'Bluetooth の使用が拒否されています。設定アプリから許可してください。',
        );
      }
      // iOS は初回スキャン時に OS 側のダイアログが出るため、
      // ここで denied でもスキャン自体は試みる。
      return const PermissionOutcome(granted: true);
    }

    return const PermissionOutcome(granted: true);
  }

  /// Android のみ、Bluetooth をオンにするようユーザーへ促す。
  /// iOS はアプリから切り替えられないため何もしない。
  Future<void> requestAdapterOn() async {
    if (!Platform.isAndroid) return;
    try {
      await FlutterBluePlus.turnOn();
    } on Exception {
      // ユーザーがダイアログを閉じた場合。呼び出し元で adapterState を見て判断する。
    }
  }

  /// 継続スキャンを開始する。すでに動いていれば何もしない。
  Future<void> startScan() async {
    if (FlutterBluePlus.isScanningNow) return;

    _resultsSub ??= FlutterBluePlus.onScanResults.listen(
      _results.add,
      onError: _results.addError,
    );

    await FlutterBluePlus.startScan(
      // timeout を渡さないことで、明示的に止めるまでスキャンし続ける。
      continuousUpdates: true,
      // 同じデバイスの更新を間引かず、毎アドバタイズを受け取る。
      continuousDivisor: 1,
      androidScanMode: AndroidScanMode.lowLatency,
    );
  }

  Future<void> stopScan() async {
    if (FlutterBluePlus.isScanningNow) {
      await FlutterBluePlus.stopScan();
    }
  }

  Future<void> dispose() async {
    await _resultsSub?.cancel();
    _resultsSub = null;
    await stopScan();
    await _results.close();
  }
}
