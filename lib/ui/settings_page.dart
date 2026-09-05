import 'package:flutter/material.dart';

import 'tracker_scope.dart';

/// アプリ全体の設定と、仕組み・制約の説明。
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = TrackerScope.of(context);
    final scheme = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        SwitchListTile(
          title: const Text('追跡中は画面を消さない'),
          subtitle: const Text('画面が消えるとスキャンが止まる端末があるため、既定でオンにしています。'),
          value: controller.keepScreenOn,
          onChanged: controller.setKeepScreenOn,
        ),
        const Divider(height: 1),
        ListTile(
          title: const Text('同じデバイスへの通知間隔'),
          subtitle: Text('${controller.alertCooldownSeconds} 秒に 1 回まで'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _pickCooldown(context),
        ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
          child: Text('このアプリについて',
              style: Theme.of(context).textTheme.titleSmall),
        ),
        const _InfoTile(
          icon: Icons.straighten,
          title: '距離はあくまで推定値です',
          body: '電波強度 (RSSI) から対数距離モデルで換算しています。'
              '壁・人体・端末の向きで簡単に倍半分ずれるため、'
              '「近い / 遠い」の目安として使ってください。',
        ),
        const _InfoTile(
          icon: Icons.phonelink_off,
          title: 'バックグラウンドでの動作',
          body: 'このアプリはフォアグラウンド（画面を開いている間）にスキャンします。'
              'アプリを閉じたりバックグラウンドに送ると、OS の制限でスキャンが'
              '停止または大幅に間引かれ、通知が届かなくなることがあります。',
        ),
        const _InfoTile(
          icon: Icons.bluetooth,
          title: '検出できるデバイス',
          body: 'BLE のアドバタイズを出しているデバイスのみ検出できます。'
              '既にペアリング済みで接続中の機器や、classic Bluetooth のみの機器、'
              'プライバシー保護のため ID を頻繁に変える機器は追跡できません。',
        ),
        const _InfoTile(
          icon: Icons.privacy_tip_outlined,
          title: 'データの扱い',
          body: '検出結果と登録内容は端末内にのみ保存され、外部へ送信されません。',
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Text(
            'BLE 近接トラッカー 0.1.0',
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ),
      ],
    );
  }

  Future<void> _pickCooldown(BuildContext context) async {
    final controller = TrackerScope.read(context);
    const options = [30, 60, 120, 300, 600];
    final selected = await showDialog<int>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('通知間隔'),
        children: [
          RadioGroup<int>(
            groupValue: controller.alertCooldownSeconds,
            onChanged: (value) => Navigator.of(dialogContext).pop(value),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final seconds in options)
                  RadioListTile<int>(
                    value: seconds,
                    title:
                        Text(seconds < 60 ? '$seconds 秒' : '${seconds ~/ 60} 分'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    if (selected != null) {
      await controller.setAlertCooldownSeconds(selected);
    }
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      leading: Icon(icon, color: scheme.primary),
      title: Text(title),
      subtitle: Text(body),
      isThreeLine: true,
    );
  }
}
