import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shonenx/core/shell/shell_models.dart';
import 'package:shonenx/core/shell/shell_prefs_provider.dart';
import 'package:shonenx/core/shell/shell_theme.dart';
import 'package:shonenx/shared/models/ui_style_enums.dart';

/// A floating island navigation bar — inspired by the Dynamic Island aesthetic.
/// Renders as a floating pill that expands when tapped and collapses otherwise.
class ShellIsland extends ConsumerStatefulWidget {
  final StatefulNavigationShell navigationShell;
  final List<_IslandDest> destinations;

  const ShellIsland({
    super.key,
    required this.navigationShell,
    required this.destinations,
  });

  @override
  ConsumerState<ShellIsland> createState() => _ShellIslandState();
}

class _ShellIslandState extends ConsumerState<ShellIsland>
    with SingleTickerProviderStateMixin {
  late final AnimationController _expandController;
  late final Animation<double> _expandAnim;

  @override
  void initState() {
    super.initState();
    _expandController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _expandAnim = CurvedAnimation(
      parent: _expandController,
      curve: Curves.easeOutBack,
      reverseCurve: Curves.easeInCubic,
    );
    // Start expanded
    _expandController.forward();
  }

  @override
  void dispose() {
    _expandController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final prefs = ref.watch(shellPrefsProvider);
    final theme = ShellTheme.resolve(prefs.style, GlobalUI.uiRoundness);
    final currentIndex = widget.navigationShell.currentIndex;

    return SafeArea(
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: AnimatedBuilder(
            animation: _expandAnim,
            builder: (context, _) {
              return ClipRRect(
                borderRadius: BorderRadius.circular(60),
                child: BackdropFilter(
                  filter: ImageFilter.blur(
                    sigmaX: theme.blurSigma,
                    sigmaY: theme.blurSigma,
                  ),
                  child: Container(
                    height: 56,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      color: theme.backgroundColor(cs),
                      borderRadius: BorderRadius.circular(60),
                      border: Border.all(
                        color: theme.borderColor(cs),
                        width: 0.8,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: List.generate(widget.destinations.length, (i) {
                        final active = currentIndex == i;
                        return GestureDetector(
                          onTap: () => widget.navigationShell.goBranch(i),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 280),
                            curve: Curves.easeOutCubic,
                            margin: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 8,
                            ),
                            padding: EdgeInsets.symmetric(
                              horizontal: active ? 16 : 10,
                            ),
                            decoration: BoxDecoration(
                              color: active
                                  ? theme.activeItemBackground(cs)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(40),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  active
                                      ? widget.destinations[i].activeIcon
                                      : widget.destinations[i].icon,
                                  size: 22,
                                  color: active
                                      ? theme.activeIconColor(cs)
                                      : theme.inactiveIconColor(cs),
                                ),
                                ClipRect(
                                  child: AnimatedSize(
                                    duration: const Duration(milliseconds: 280),
                                    curve: Curves.easeOutCubic,
                                    child: active && prefs.showLabels
                                        ? Padding(
                                            padding: const EdgeInsets.only(
                                              left: 6,
                                            ),
                                            child: Text(
                                              widget.destinations[i].label,
                                              style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                                color: theme
                                                    .activeTextColor(cs),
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
                      }),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _IslandDest {
  final IconData icon;
  final IconData activeIcon;
  final String label;

  const _IslandDest(this.icon, this.activeIcon, this.label);
}
