import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shonenx/core/shell/shell_models.dart';
import 'package:shonenx/core/shell/shell_prefs_provider.dart';
import 'package:shonenx/core/shell/shell_theme.dart';
import 'package:shonenx/shared/models/ui_style_enums.dart';
import 'package:shonenx/core/utils/motion.dart';

/// Navigation destination descriptor for [ShellBar].
class ShellBarDest {
  final IconData icon;
  final IconData? activeIcon;
  final String label;

  const ShellBarDest({
    required this.icon,
    this.activeIcon,
    required this.label,
  });
}

/// A shell-aware navigation bar that reads [shellPrefsProvider] and renders
/// the appropriate style. It replaces the per-style switch logic that was
/// previously inlined in [scaffold_with_nav_bar.dart].
class ShellBar extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;
  final List<ShellBarDest> destinations;

  /// Optional extra widget appended to the right of the bar items.
  final Widget? trailing;

  const ShellBar({
    super.key,
    required this.navigationShell,
    required this.destinations,
    this.trailing,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(shellPrefsProvider);
    final cs = Theme.of(context).colorScheme;
    final uiScale = GlobalUI.uiScaleFactor.clamp(0.85, 1.25);
    final roundness = GlobalUI.uiRoundness;
    final shellTheme = ShellTheme.resolve(prefs.style, roundness);
    final barHeight = 68.0 * uiScale;
    final hPad = 8.0 * uiScale;
    final barRadius = (prefs.style == ShellStyle.material ||
            prefs.style == ShellStyle.minimal)
        ? barHeight / 2
        : roundness;
    final itemRadius = barRadius;

    final barContent = Container(
      height: barHeight,
      padding: EdgeInsets.all(hPad),
      decoration: shellBarDecoration(shellTheme, cs, barRadius),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ...List.generate(destinations.length, (i) {
            final active = navigationShell.currentIndex == i;
            return _ShellBarItem(
              dest: destinations[i],
              active: active,
              theme: shellTheme,
              radius: itemRadius,
              uiScale: uiScale,
              showLabel: prefs.showLabels,
              showDot: shellTheme.showBottomDot,
              onTap: () => navigationShell.goBranch(
                i,
                initialLocation: i == navigationShell.currentIndex,
              ),
            );
          }),
          if (trailing != null) trailing!,
        ],
      ),
    );

    return conditionalBlur(
      child: barContent,
      sigma: prefs.blurBackground ? shellTheme.blurSigma : 0,
      radius: barRadius,
    );
  }
}

class _ShellBarItem extends StatelessWidget {
  final ShellBarDest dest;
  final bool active;
  final ShellTheme theme;
  final double radius;
  final double uiScale;
  final bool showLabel;
  final bool showDot;
  final VoidCallback onTap;

  const _ShellBarItem({
    required this.dest,
    required this.active,
    required this.theme,
    required this.radius,
    required this.uiScale,
    required this.showLabel,
    required this.showDot,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final iconSize = 25.0 * uiScale;
    final fontSize = 14.5;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(radius),
      child: AnimatedContainer(
        duration: Motion.duration(context, const Duration(milliseconds: 300)),
        curve: Curves.easeOutCubic,
        height: double.maxFinite,
        padding: EdgeInsets.symmetric(horizontal: active ? 18 : 14),
        decoration: BoxDecoration(
          color: active ? theme.activeItemBackground(cs) : Colors.transparent,
          borderRadius: BorderRadius.circular(radius),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedScale(
                  scale: active ? 1.15 : 1.0,
                  duration: Motion.duration(context, const Duration(milliseconds: 300)),
                  curve: Curves.easeOutBack,
                  child: AnimatedOpacity(
                    opacity: active ? 1.0 : 0.55,
                    duration: Motion.duration(context, const Duration(milliseconds: 250)),
                    child: Icon(
                      active ? (dest.activeIcon ?? dest.icon) : dest.icon,
                      size: iconSize,
                      color: active
                          ? theme.activeIconColor(cs)
                          : theme.inactiveIconColor(cs),
                    ),
                  ),
                ),
                ClipRect(
                  child: AnimatedSize(
                    duration: Motion.duration(context, const Duration(milliseconds: 300)),
                    curve: Curves.easeOutCubic,
                    child: active && showLabel
                        ? Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: Text(
                              dest.label,
                              style: TextStyle(
                                fontSize: fontSize,
                                fontWeight: FontWeight.w600,
                                color: theme.activeTextColor(cs),
                              ),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                ),
              ],
            ),
            if (showDot && active) ...[
              const SizedBox(height: 3),
              Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(
                  color: cs.primary,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
