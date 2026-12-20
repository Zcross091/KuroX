import 'package:flutter_test/flutter_test.dart';
import 'package:shonenx/core/shell/shell_models.dart';

void main() {
  group('ShellPrefsState & ShellModuleSlot', () {
    test('equality detects reordered or toggled modules', () {
      const a = ShellPrefsState(
        modules: [
          ShellModuleSlot(type: ShellModuleType.home, visible: true),
          ShellModuleSlot(type: ShellModuleType.search, visible: true),
        ],
      );
      const b = ShellPrefsState(
        modules: [
          ShellModuleSlot(type: ShellModuleType.search, visible: true),
          ShellModuleSlot(type: ShellModuleType.home, visible: true),
        ],
      );
      const c = ShellPrefsState(
        modules: [
          ShellModuleSlot(type: ShellModuleType.home, visible: false),
          ShellModuleSlot(type: ShellModuleType.search, visible: true),
        ],
      );
      const d = ShellPrefsState(
        modules: [
          ShellModuleSlot(type: ShellModuleType.home, visible: true),
          ShellModuleSlot(type: ShellModuleType.search, visible: true),
        ],
      );

      expect(a, isNot(equals(b)));
      expect(a, isNot(equals(c)));
      expect(a, equals(d));
      expect(a.hashCode, equals(d.hashCode));
    });

    test('notifications module maps to the valid settings route', () {
      expect(ShellModuleType.notifications.route, '/settings/notifications');
    });

    test('round-trips JSON including islandAnchor, opacity, and modules', () {
      const original = ShellPrefsState(
        style: ShellStyle.island,
        showLabels: false,
        showDownloadButton: false,
        blurBackground: false,
        barOpacity: 0.65,
        islandAnchor: IslandAnchor.right,
        modules: [
          ShellModuleSlot(type: ShellModuleType.library, visible: true),
          ShellModuleSlot(type: ShellModuleType.home, visible: false),
        ],
      );

      final decoded = ShellPrefsState.fromJson(original.toJson());
      expect(decoded, equals(original));
    });
  });
}
