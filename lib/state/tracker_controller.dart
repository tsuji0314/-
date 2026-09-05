import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../models/discovered_device.dart';
import '../models/live_reading.dart';
import '../models/proximity.dart';
import '../models/tracked_device.dart';
import '../services/ble_service.dart';
import '../services/distance_estimator.dart';
import '../services/notification_service.dart';
import '../services/storage_service.dart';
import '../services/vendor_hints.dart';

/// アプリ全体の状態を持つコントローラ。
///
/// スキャン結果を受け取り、登録デバイスの距離と状態を更新し、
/// 状態が変わったら通知を出すところまでを担当する。
class TrackerController extends ChangeNotifier {
  TrackerController({
    required BleService ble,
    required StorageService storage,
    required NotificationService notifications,
  })  : _ble = ble,
        _storage = storage,
        _notifications = notifications;

  /// スキャンで見えたが一定時間更新が無いデバイスを一覧から消すまでの時間。
  static const _discoveredTtl = Duration(seconds: 15);

  final BleService _ble;
  final StorageService _storage;
  final NotificationService _notifications;

  final Map<String, TrackedDevice> _tracked = <String, TrackedDevice>{};
  final Map<String, LiveReading> _readings = <String, LiveReading>{};
  final Map<String, DiscoveredDevice> _discovered = <String, DiscoveredDevice>{};

  StreamSubscription<List<ScanResult>>? _scanSub;
  StreamSubscription<BluetoothAdapterState>? _adapterSub;
  Timer? _ticker;

  bool _tracking = false;
  bool _busy = false;
  String? _statusMessage;
  BluetoothAdapterState _adapterState = BluetoothAdapterState.unknown;

  // ---------------------------------------------------------------- getters

  /// 登録済みデバイス（登録順）。
  List<TrackedDevice> get trackedDevices => List.unmodifiable(_tracked.values);

  /// スキャンで見えている未登録デバイスを電波強度の強い順に並べたもの。
  List<DiscoveredDevice> get discoveredDevices {
    final list = _discovered.values
        .where((d) => !_tracked.containsKey(d.id))
        .toList()
      ..sort((a, b) => b.rssi.compareTo(a.rssi));
    return list;
  }

  bool get isTracking => _tracking;

  /// 権限リクエストや Bluetooth 起動待ちで操作を受け付けられない状態。
  bool get isBusy => _busy;

  /// 直近のエラーや案内。表示したら [clearStatusMessage] で消す。
  String? get statusMessage => _statusMessage;

  BluetoothAdapterState get adapterState => _adapterState;

  bool get isBluetoothOn => _adapterState == BluetoothAdapterState.on;

  int get alertCooldownSeconds => _storage.alertCooldownSeconds;

  bool get keepScreenOn => _storage.keepScreenOn;

  TrackedDevice? device(String id) => _tracked[id];

  LiveReading? reading(String id) => _readings[id];

  bool isRegistered(String id) => _tracked.containsKey(id);

  // ------------------------------------------------------------- lifecycle

  /// 保存済みデバイスを読み込み、アダプタ状態の監視を始める。
  Future<void> load() async {
    for (final device in _storage.loadDevices()) {
      _tracked[device.id] = device;
      _readings[device.id] = LiveReading();
    }
    _adapterState = _ble.adapterStateNow;
    _adapterSub = _ble.adapterState.listen((state) {
      _adapterState = state;
      if (state != BluetoothAdapterState.on && _tracking) {
        // Bluetooth が切られたら追跡は継続できない。
        unawaited(stopTracking(
          message: 'Bluetooth がオフになったため追跡を停止しました。',
        ));
      }
      notifyListeners();
    });
    notifyListeners();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    unawaited(_scanSub?.cancel());
    unawaited(_adapterSub?.cancel());
    unawaited(_ble.dispose());
    unawaited(WakelockPlus.disable());
    super.dispose();
  }

  // -------------------------------------------------------------- tracking

  /// スキャンを開始する。権限と Bluetooth の状態を確認してから動かす。
  Future<void> startTracking() async {
    if (_tracking || _busy) return;
    _busy = true;
    notifyListeners();

    try {
      if (!await _ble.isSupported) {
        _fail('この端末は Bluetooth Low Energy に対応していません。');
        return;
      }

      final permission = await _ble.ensurePermissions();
      if (!permission.granted) {
        _fail(permission.message ?? '権限が許可されませんでした。');
        return;
      }

      if (_ble.adapterStateNow != BluetoothAdapterState.on) {
        await _ble.requestAdapterOn();
        if (_ble.adapterStateNow != BluetoothAdapterState.on) {
          _fail('Bluetooth をオンにしてください。');
          return;
        }
      }

      _scanSub ??= _ble.scanResults.listen(
        _onScanResults,
        onError: (Object error) => _fail('スキャンでエラーが発生しました: $error'),
      );

      await _ble.startScan();
      _tracking = true;
      _statusMessage = null;
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());

      if (_storage.keepScreenOn) {
        await WakelockPlus.enable();
      }
    } on Exception catch (error) {
      _fail('スキャンを開始できませんでした: $error');
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  /// スキャンを止める。登録デバイスの計測値はリセットする。
  Future<void> stopTracking({String? message}) async {
    _ticker?.cancel();
    _ticker = null;
    await _ble.stopScan();
    await WakelockPlus.disable();
    _tracking = false;
    _discovered.clear();
    for (final reading in _readings.values) {
      reading.reset();
    }
    if (message != null) _statusMessage = message;
    notifyListeners();
  }

  Future<void> toggleTracking() =>
      _tracking ? stopTracking() : startTracking();

  // ------------------------------------------------------------ scan input

  void _onScanResults(List<ScanResult> results) {
    final now = DateTime.now();

    for (final result in results) {
      final id = result.device.remoteId.str;
      final advName = result.advertisementData.advName.trim();
      final name = advName.isNotEmpty ? advName : result.device.platformName;

      _discovered[id] = DiscoveredDevice(
        id: id,
        name: name,
        rssi: result.rssi,
        lastSeen: now,
        connectable: result.advertisementData.connectable,
        vendor: guessVendor(result.advertisementData.manufacturerData.keys),
        trackerType: guessTrackerType(
          result.advertisementData.serviceUuids.map((g) => g.str),
        ),
      );

      final tracked = _tracked[id];
      if (tracked == null || !tracked.enabled) continue;

      (_readings[id] ??= LiveReading()).addSample(
        rssi: result.rssi,
        at: now,
        txPowerAt1m: tracked.txPowerAt1m,
        environmentFactor: tracked.environmentFactor,
      );
    }

    _pruneDiscovered(now);
    _evaluate(now);
    notifyListeners();
  }

  void _tick() {
    final now = DateTime.now();
    _pruneDiscovered(now);
    // アドバタイズが途絶えた場合、スキャン結果は届かないのでここで
    // 「見失い」への遷移を拾う。
    _evaluate(now);
    notifyListeners();
  }

  void _pruneDiscovered(DateTime now) {
    _discovered.removeWhere(
      (_, device) => now.difference(device.lastSeen) > _discoveredTtl,
    );
  }

  // ------------------------------------------------------- state machine

  void _evaluate(DateTime now) {
    for (final device in _tracked.values) {
      if (!device.enabled) continue;

      final reading = _readings[device.id] ??= LiveReading();
      final stale = reading.isStale(now, device.lostAfterSeconds);
      final previous = reading.state;
      final next = nextProximityState(
        current: previous,
        distanceMeters: stale ? null : reading.distanceMeters,
        isStale: stale,
        device: device,
      );

      if (next == previous) continue;
      reading.state = next;

      // 一度も検出できていない状態から「見失い」へ落ちるのは、単に
      // まだ電波を拾えていないだけなので通知しない。
      if (previous == ProximityState.unknown && next == ProximityState.lost) {
        continue;
      }
      _maybeAlert(device, reading, next, now);
    }
  }

  void _maybeAlert(
    TrackedDevice device,
    LiveReading reading,
    ProximityState state,
    DateTime now,
  ) {
    final mode = device.alertMode;
    final wantsAlert = switch (state) {
      ProximityState.far || ProximityState.lost => mode.alertsOnFar,
      ProximityState.near => mode.alertsOnNear,
      _ => false,
    };
    if (!wantsAlert) return;

    final last = reading.lastAlertAt;
    if (last != null &&
        now.difference(last).inSeconds < _storage.alertCooldownSeconds) {
      return;
    }
    reading.lastAlertAt = now;

    final distance = reading.distanceMeters;
    final approx = distance == null ? '' : '（約 ${_formatMeters(distance)}）';
    final (title, body) = switch (state) {
      ProximityState.lost => (
          '${device.name} を見失いました',
          '${device.lostAfterSeconds} 秒間、電波を受信できていません。',
        ),
      ProximityState.far => (
          '${device.name} が離れました',
          '離脱の目安 ${_formatMeters(device.farThresholdMeters)} を超えました$approx。',
        ),
      ProximityState.near => (
          '${device.name} が近くにあります',
          '接近の目安 ${_formatMeters(device.nearThresholdMeters)} 以内です$approx。',
        ),
      _ => ('', ''),
    };
    if (title.isEmpty) return;

    unawaited(_notifications.show(
      notificationId: _notificationId(device.id),
      title: title,
      body: body,
    ));
  }

  static int _notificationId(String deviceId) => deviceId.hashCode & 0x7fffffff;

  static String _formatMeters(double meters) =>
      meters < 10 ? '${meters.toStringAsFixed(1)} m' : '${meters.round()} m';

  // ------------------------------------------------------- device CRUD

  /// スキャン結果から追跡対象として登録する。
  Future<void> registerDevice(DiscoveredDevice discovered, {String? name}) async {
    final id = discovered.id;
    if (_tracked.containsKey(id)) return;

    _tracked[id] = TrackedDevice(
      id: id,
      name: (name ?? discovered.displayName).trim(),
    );
    _readings[id] = LiveReading();
    await _persist();
  }

  Future<void> removeDevice(String id) async {
    _tracked.remove(id);
    _readings.remove(id);
    await _notifications.cancel(_notificationId(id));
    await _persist();
  }

  /// 設定を書き換える。閾値や校正値を変えた場合は距離を再計算する。
  Future<void> updateDevice(String id, void Function(TrackedDevice) mutate) async {
    final device = _tracked[id];
    if (device == null) return;
    mutate(device);

    final reading = _readings[id];
    if (reading != null) {
      reading.recomputeDistance(
        txPowerAt1m: device.txPowerAt1m,
        environmentFactor: device.environmentFactor,
      );
      if (!device.enabled) reading.reset();
    }
    await _persist();
  }

  /// いま観測している RSSI を「1m 地点の基準値」として取り込む。
  ///
  /// 対象デバイスを本体から約 1m 離した状態で呼ぶこと。
  /// 校正できなければ false を返す。
  Future<bool> calibrateAtOneMeter(String id) async {
    final reading = _readings[id];
    final smoothed = reading?.smoothedRssi;
    if (smoothed == null) {
      _statusMessage = '電波を受信できていないため校正できません。';
      notifyListeners();
      return false;
    }
    await updateDevice(id, (device) => device.txPowerAt1m = smoothed.round());
    _statusMessage = '1m 地点の基準値を ${smoothed.round()} dBm に設定しました。';
    notifyListeners();
    return true;
  }

  // --------------------------------------------------------- app settings

  Future<void> setAlertCooldownSeconds(int seconds) async {
    await _storage.setAlertCooldownSeconds(seconds);
    notifyListeners();
  }

  Future<void> setKeepScreenOn(bool value) async {
    await _storage.setKeepScreenOn(value);
    if (_tracking) {
      value ? await WakelockPlus.enable() : await WakelockPlus.disable();
    }
    notifyListeners();
  }

  void clearStatusMessage() {
    if (_statusMessage == null) return;
    _statusMessage = null;
    notifyListeners();
  }

  // ---------------------------------------------------------------- utils

  Future<void> _persist() async {
    await _storage.saveDevices(_tracked.values);
    notifyListeners();
  }

  void _fail(String message) {
    _statusMessage = message;
    _tracking = false;
  }
}
