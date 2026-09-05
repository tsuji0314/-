import 'package:flutter/material.dart';

import 'services/ble_service.dart';
import 'services/notification_service.dart';
import 'services/storage_service.dart';
import 'state/tracker_controller.dart';
import 'ui/home_page.dart';
import 'ui/tracker_scope.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final notifications = NotificationService();
  await notifications.init();

  final controller = TrackerController(
    ble: BleService(),
    storage: await StorageService.create(),
    notifications: notifications,
  );
  await controller.load();

  runApp(TrackerApp(controller: controller));
}

class TrackerApp extends StatelessWidget {
  const TrackerApp({super.key, required this.controller});

  final TrackerController controller;

  @override
  Widget build(BuildContext context) {
    return TrackerScope(
      controller: controller,
      child: MaterialApp(
        title: 'BLE 近接トラッカー',
        debugShowCheckedModeBanner: false,
        theme: _theme(Brightness.light),
        darkTheme: _theme(Brightness.dark),
        home: const HomePage(),
      ),
    );
  }

  ThemeData _theme(Brightness brightness) => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2E6BE6),
          brightness: brightness,
        ),
        listTileTheme: const ListTileThemeData(
          contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        ),
      );
}
