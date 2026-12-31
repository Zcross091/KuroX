import 'package:flutter_test/flutter_test.dart';
import 'package:shonenx/core/shell/shell_models.dart';

void main() {
  group('ShellPrefs & ShellBarConfig', () {
    test('round-trips JSON including containers, styles and overrides', () {
      const original = ShellPrefs(
        layoutMode: ShellLayoutMode.floating,
        style: ShellStyle.liquidGlass,
        navLabelMode: ShellNavLabelMode.selected,
        indicatorStyle: ShellIndicatorStyle.outline,
        hugCurveRadius: 14,
        secondaryBranches: {0, 2},
        hiddenNavBranches: {3},
        navOrder: [0, 2, 1, 3],
        primaryBar: ShellBarConfig(
          edge: ShellEdge.bottom,
          alignment: ShellBarAlignment.center,
          thickness: 60,
          enabled: true,
          containers: [
            ShellContainer(
              items: [ShellItem.navGroup, ShellItem.actions],
              styleOverride: ShellStyle.expressive,
              cornerRadius: 22,
              itemSpacing: 6,
            ),
          ],
        ),
        secondaryBar: ShellBarConfig(
          edge: ShellEdge.top,
          alignment: ShellBarAlignment.spaceBetween,
          thickness: 54,
          enabled: true,
          containers: [
            ShellContainer(items: [ShellItem.logo, ShellItem.greeting]),
          ],
        ),
      );

      final decoded = ShellPrefs.fromJson(original.toJson());
      expect(decoded, equals(original));
      expect(decoded.primaryBar.containers.single.styleOverride,
          ShellStyle.expressive);
    });

    test('ShellBarConfig encode/decode preserves items', () {
      const bar = ShellBarConfig(
        edge: ShellEdge.left,
        alignment: ShellBarAlignment.start,
        thickness: 66,
        enabled: true,
        containers: [
          ShellContainer(items: [
            ShellItem.logo,
            ShellItem.navGroup,
            ShellItem.divider,
            ShellItem.actions,
          ]),
        ],
      );
      final decoded = ShellBarConfig.decode(bar.encode());
      expect(decoded, equals(bar));
    });

    test('default presets expose primary and secondary bars', () {
      final mobile = ShellPreset.defaultPreset(isDesktop: false);
      final desktop = ShellPreset.defaultPreset(isDesktop: true);
      expect(mobile.primaryBar.containers, isNotEmpty);
      expect(desktop.primaryBar.containers, isNotEmpty);
      expect(ShellPreset.mobilePresets, isNotEmpty);
      expect(ShellPreset.desktopPresets, isNotEmpty);
    });
  });
}
