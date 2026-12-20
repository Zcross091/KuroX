import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:shonenx/core/shell/shell_models.dart';
import 'package:shonenx/shared/models/ui_style_enums.dart';

/// Resolved visual properties for the current shell style.
class ShellTheme {
  final double blurSigma;
  final double barOpacity;
  final double barRadius;
  final Color Function(ColorScheme cs) backgroundColor;
  final Color Function(ColorScheme cs) borderColor;
  final Color Function(ColorScheme cs) activeIconColor;
  final Color Function(ColorScheme cs) inactiveIconColor;
  final Color Function(ColorScheme cs) activeTextColor;
  final Color Function(ColorScheme cs) activeItemBackground;
  final bool showBottomDot;

  const ShellTheme({
    required this.blurSigma,
    required this.barOpacity,
    required this.barRadius,
    required this.backgroundColor,
    required this.borderColor,
    required this.activeIconColor,
    required this.inactiveIconColor,
    required this.activeTextColor,
    required this.activeItemBackground,
    this.showBottomDot = false,
  });

  static ShellTheme resolve(ShellStyle style, double roundness) {
    switch (style) {
      case ShellStyle.classic:
      case ShellStyle.island:
        return ShellTheme(
          blurSigma: 14.0,
          barOpacity: 0.90,
          barRadius: roundness,
          backgroundColor: (cs) => cs.surface.withValues(alpha: 0.80),
          borderColor: (cs) => cs.outlineVariant.withValues(alpha: 0.45),
          activeIconColor: (cs) => cs.onPrimary,
          inactiveIconColor: (cs) => cs.onSurfaceVariant,
          activeTextColor: (cs) => cs.onPrimary,
          activeItemBackground: (cs) => cs.primary,
        );

      case ShellStyle.minimal:
        return ShellTheme(
          blurSigma: 12.0,
          barOpacity: 0.95,
          barRadius: 999.0,
          backgroundColor: (cs) => cs.surface.withValues(alpha: 0.95),
          borderColor: (cs) => cs.outlineVariant.withValues(alpha: 0.2),
          activeIconColor: (cs) => cs.primary,
          inactiveIconColor: (cs) => cs.onSurfaceVariant.withValues(alpha: 0.5),
          activeTextColor: (cs) => cs.primary,
          activeItemBackground: (cs) => Colors.transparent,
          showBottomDot: true,
        );

      case ShellStyle.frosted:
        return ShellTheme(
          blurSigma: 24.0,
          barOpacity: 0.75,
          barRadius: roundness,
          backgroundColor: (cs) {
            final isDark = cs.brightness == Brightness.dark;
            return cs.surfaceContainerHigh.withValues(
              alpha: isDark ? 0.58 : 0.86,
            );
          },
          borderColor: (cs) {
            final isDark = cs.brightness == Brightness.dark;
            return (isDark ? Colors.white : cs.outlineVariant).withValues(
              alpha: isDark ? 0.15 : 0.4,
            );
          },
          activeIconColor: (cs) => cs.onPrimaryContainer,
          inactiveIconColor: (cs) => cs.onSurface.withValues(alpha: 0.76),
          activeTextColor: (cs) => cs.onPrimaryContainer,
          activeItemBackground: (cs) {
            final isDark = cs.brightness == Brightness.dark;
            return cs.primaryContainer.withValues(
              alpha: isDark ? 0.58 : 0.72,
            );
          },
        );

      case ShellStyle.material:
        return ShellTheme(
          blurSigma: 0,
          barOpacity: 1.0,
          barRadius: 999.0,
          backgroundColor: (cs) => cs.surfaceContainerLow,
          borderColor: (cs) => Colors.transparent,
          activeIconColor: (cs) => cs.onSecondaryContainer,
          inactiveIconColor: (cs) => cs.onSurfaceVariant,
          activeTextColor: (cs) => cs.onSecondaryContainer,
          activeItemBackground: (cs) => cs.secondaryContainer,
        );

      case ShellStyle.sidebar:
      case ShellStyle.hidden:
        return ShellTheme.resolve(ShellStyle.classic, roundness);
    }
  }

  /// Returns whether the shell style uses backdrop blur.
  static bool usesBlur(ShellStyle style) {
    return style != ShellStyle.material &&
        style != ShellStyle.hidden &&
        style != ShellStyle.sidebar;
  }

  /// Maps [ShellStyle] to the legacy [NavBarStyle] enum used in
  /// [scaffold_with_nav_bar.dart] so both APIs remain in sync.
  static NavBarStyle toNavBarStyle(ShellStyle style) => switch (style) {
    ShellStyle.classic || ShellStyle.island => NavBarStyle.classic,
    ShellStyle.minimal => NavBarStyle.minimal,
    ShellStyle.frosted => NavBarStyle.frosted,
    ShellStyle.material => NavBarStyle.material,
    ShellStyle.sidebar || ShellStyle.hidden => NavBarStyle.classic,
  };

  /// Maps a legacy [NavBarStyle] back to its [ShellStyle] counterpart.
  static ShellStyle fromNavBarStyle(NavBarStyle style) => switch (style) {
    NavBarStyle.classic => ShellStyle.classic,
    NavBarStyle.minimal => ShellStyle.minimal,
    NavBarStyle.frosted => ShellStyle.frosted,
    NavBarStyle.material => ShellStyle.material,
  };
}

/// Builds the standard bar [BoxDecoration] for the given theme.
BoxDecoration shellBarDecoration(
  ShellTheme theme,
  ColorScheme cs,
  double radius,
) {
  return BoxDecoration(
    color: theme.backgroundColor(cs),
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: theme.borderColor(cs), width: 0.8),
    boxShadow: theme.blurSigma > 0
        ? null
        : [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 16,
              spreadRadius: 0.5,
            ),
          ],
  );
}

/// Wraps a widget with [BackdropFilter] if [sigma] > 0.
Widget conditionalBlur({
  required Widget child,
  required double sigma,
  required double radius,
}) {
  if (sigma <= 0) return child;
  return ClipRRect(
    borderRadius: BorderRadius.circular(radius),
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
      child: child,
    ),
  );
}
