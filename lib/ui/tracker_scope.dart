import 'package:flutter/widgets.dart';

import '../state/tracker_controller.dart';

/// [TrackerController] をウィジェットツリーに配る InheritedNotifier。
///
/// パッケージを増やさずに済ませるため、状態管理は素の
/// ChangeNotifier + InheritedNotifier で組んでいる。
class TrackerScope extends InheritedNotifier<TrackerController> {
  const TrackerScope({
    super.key,
    required TrackerController controller,
    required super.child,
  }) : super(notifier: controller);

  /// 変更を購読しつつコントローラを取り出す。
  static TrackerController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<TrackerScope>();
    assert(scope != null, 'TrackerScope が見つかりません');
    return scope!.notifier!;
  }

  /// 購読せずにコントローラだけ取り出す（コールバックからの操作用）。
  static TrackerController read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<TrackerScope>();
    assert(scope != null, 'TrackerScope が見つかりません');
    return scope!.notifier!;
  }
}
