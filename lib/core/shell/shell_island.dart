import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shonenx/core/shell/shell_models.dart';
import 'package:shonenx/core/shell/shell_prefs_provider.dart';
import 'package:shonenx/core/shell/shell_theme.dart';
import 'package:shonenx/shared/models/ui_style_enums.dart';
import 'package:shonenx/core/utils/motion.dart';

/// Destination descriptor for [ShellIsland].
class IslandDest {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final int? branchIndex;
  final VoidCallback? onTap;

  const IslandDest({
    required this.icon,
    required this.activeIcon,
    required this.label,
    this.branchIndex,
    this.onTap,
  });
}

/// A floating island navigation bar — inspired by the Dynamic Island aesthetic.
/// Anchors to the bottom, left, or right edge per [ShellPrefsState.islandAnchor].
class ShellIsland extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;
  final List<IslandDest> destinations;

  const ShellIsland({
    super.key,
    required this.navigationShell,
    required this.destinations,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (destinations.isEmpty) return const SizedBox.shrink();

    final cs = Theme.of(context).colorScheme;
    final prefs = ref.watch(shellPrefsProvider);
    final theme = ShellTheme.resolve(prefs.style, GlobalUI.uiRoundness);
    final currentIndex = navigationShell.currentIndex;
    final isVertical =
        prefs.islandAnchor == IslandAnchor.left ||
        prefs.islandAnchor == IslandAnchor.right;

    final alignment = switch (prefs.islandAnchor) {
      IslandAnchor.left => Alignment.centerLeft,
      IslandAnchor.right => Alignment.centerRight,
      IslandAnchor.bottom => Alignment.bottomCenter,
    };

    final padding = switch (prefs.islandAnchor) {
      IslandAnchor.left => const EdgeInsets.only(left: 16),
      IslandAnchor.right => const EdgeInsets.only(right: 16),
      IslandAnchor.bottom => const EdgeInsets.only(bottom: 20),
    };

    final baseBg = theme.backgroundColor(cs);
    final opacity = prefs.barOpacity.clamp(0.4, 1.0);
    final bgColor = baseBg.withValues(alpha: (baseBg.a * opacity).clamp(0.0, 1.0));

    final items = List.generate(destinations.length, (i) {
      final dest = destinations[i];
      final active = dest.branchIndex != null && dest.branchIndex == currentIndex;

      return InkWell(
        borderRadius: BorderRadius.circular(40),
        onTap: () {
          if (dest.onTap != null) {
            dest.onTap!();
          } else if (dest.branchIndex != null) {
            navigationShell.goBranch(
              dest.branchIndex!,
              initialLocation: dest.branchIndex == currentIndex,
            );
          }
        },
        child: AnimatedContainer(
          duration: Motion.duration(context, const Duration(milliseconds: 280)),
          curve: Curves.easeOutCubic,
          margin: isVertical
              ? const EdgeInsets.symmetric(vertical: 4, horizontal: 6)
              : const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          padding: isVertical
              ? EdgeInsets.symmetric(vertical: active ? 14 : 10, horizontal: 10)
              : EdgeInsets.symmetric(horizontal: active ? 16 : 10, vertical: 8),
          decoration: BoxDecoration(
            color: active ? theme.activeItemBackground(cs) : Colors.transparent,
            borderRadius: BorderRadius.circular(40),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                active ? dest.activeIcon : dest.icon,
                size: 22,
                color: active
                    ? theme.activeIconColor(cs)
                    : theme.inactiveIconColor(cs),
              ),
              if (!isVertical)
                ClipRect(
                  child: AnimatedSize(
                    duration: Motion.duration(context, const Duration(milliseconds: 280)),
                    curve: Curves.easeOutCubic,
                    child: active && prefs.showLabels
                        ? Padding(
                            padding: const EdgeInsets.only(left: 6),
                            child: Text(
                              dest.label,
                              style: TextStyle(
                                fontSize: 14,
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
        ),
      );
    });

    final pill = Container(
      height: isVertical ? null : 56,
      padding: isVertical
          ? const EdgeInsets.symmetric(vertical: 6)
          : const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(60),
        border: Border.all(color: theme.borderColor(cs), width: 0.8),
      ),
      child: isVertical
          ? Column(mainAxisSize: MainAxisSize.min, children: items)
          : Row(mainAxisSize: MainAxisSize.min, children: items),
    );

    final blurred = prefs.blurBackground && theme.blurSigma > 0
        ? ClipRRect(
            borderRadius: BorderRadius.circular(60),
            child: BackdropFilter(
              filter: ImageFilter.blur(
                sigmaX: theme.blurSigma,
                sigmaY: theme.blurSigma,
              ),
              child: pill,
            ),
          )
        : pill;

    return SafeArea(
      child: Align(
        alignment: alignment,
        child: Padding(padding: padding, child: blurred),
      ),
    );
  }
}
