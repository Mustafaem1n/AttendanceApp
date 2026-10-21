import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quick_actions/quick_actions.dart';

/// Ana ekran kısayolu (FR-64): simgeye uzun basınca "Yoklamaya Katıl".
abstract class ShortcutService {
  static const scan = 'scan';

  Future<void> init(void Function(String type) onAction);

  /// Yalnızca öğrenci girişliyken gösterilir.
  Future<void> showScan(String title);

  Future<void> clear();
}

class QuickActionsShortcuts implements ShortcutService {
  final _plugin = const QuickActions();

  @override
  Future<void> init(void Function(String type) onAction) => _plugin.initialize(onAction);

  @override
  Future<void> showScan(String title) =>
      _plugin.setShortcutItems([ShortcutItem(type: ShortcutService.scan, localizedTitle: title)]);

  @override
  Future<void> clear() => _plugin.clearShortcutItems();
}

class NoopShortcuts implements ShortcutService {
  @override
  Future<void> init(void Function(String type) onAction) async {}

  @override
  Future<void> showScan(String title) async {}

  @override
  Future<void> clear() async {}
}

final shortcutServiceProvider = Provider<ShortcutService>(
  (ref) => kIsWeb ? NoopShortcuts() : QuickActionsShortcuts(),
);
