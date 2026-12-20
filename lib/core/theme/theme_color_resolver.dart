import 'package:flex_color_scheme/flex_color_scheme.dart';
import 'package:flutter/material.dart';
import 'package:shonenx/core/theme/exclusive_schemes.dart';
import 'package:shonenx/core/theme/standard_schemes.dart';
import 'package:shonenx/shared/providers/theme_prefs_provider.dart';

/// Resolves the effective [ColorScheme] from [ThemePrefsState] for a given
/// [Brightness]. Used both by [AppTheme] and UI previews in the theme picker.
///
/// Priority (highest wins):
/// 1. Dynamic system colors (passed in externally via [dynamicScheme])
/// 2. Image-extracted seed color (`prefs.useImageColors`)
/// 3. Manual seed color (`prefs.colorSeed`)
/// 4. Manual primary/secondary/tertiary colors
/// 5. Exclusive named scheme (`prefs.exclusiveScheme`)
/// 6. Standard [FlexScheme] (`prefs.flexScheme`)
class ThemeColorResolver {
  ThemeColorResolver._();

  /// Returns a resolved [ColorScheme] using the standard priority chain.
  ///
  /// [dynamicScheme] is typically provided by [DynamicColorBuilder] on
  /// supported platforms. Pass `null` when not available or when
  /// `prefs.useDynamic` is false.
  static ColorScheme? resolve({
    required ThemePrefsState prefs,
    required Brightness brightness,
    ColorScheme? dynamicScheme,
  }) {
    // 1. Dynamic (Material You / monet)
    if (prefs.useDynamic && dynamicScheme != null) {
      return dynamicScheme;
    }

    // 2. Image-extracted seed
    if (prefs.useImageColors &&
        prefs.wallpaperSettings?.imageColorSeed != null) {
      return ColorScheme.fromSeed(
        seedColor: Color(prefs.wallpaperSettings!.imageColorSeed!),
        brightness: brightness,
      );
    }

    // 3. Manual color seed
    if (prefs.colorSeed != null) {
      return ColorScheme.fromSeed(
        seedColor: Color(prefs.colorSeed!),
        brightness: brightness,
      );
    }

    // 4. Manual primary/secondary/tertiary — returns null so AppTheme
    //    builds a FlexSchemeColor from these values directly.
    if (prefs.primaryColor != null) return null;

    // 5. Exclusive named scheme — also returns null; AppTheme handles it.
    if (prefs.exclusiveScheme != null &&
        exclusiveSchemes.containsKey(prefs.exclusiveScheme)) {
      return null;
    }

    // 6. Standard FlexScheme — returns null; FlexThemeData handles it.
    return null;
  }

  /// Builds a preview [ColorScheme] suitable for displaying a color swatch
  /// without constructing a full [ThemeData]. Unlike [resolve], this always
  /// returns a non-null value using a reasonable fallback.
  static ColorScheme preview({
    required ThemePrefsState prefs,
    required Brightness brightness,
  }) {
    final resolved = resolve(prefs: prefs, brightness: brightness);
    if (resolved != null) return resolved;

    // Manual primary color preview (priority 4, above exclusive schemes)
    if (prefs.primaryColor != null) {
      return ColorScheme.fromSeed(
        seedColor: Color(prefs.primaryColor!),
        brightness: brightness,
      );
    }

    // Exclusive scheme preview (priority 5)
    if (prefs.exclusiveScheme != null) {
      final exclusive = exclusiveSchemes[prefs.exclusiveScheme];
      if (exclusive != null) {
        final colors =
            brightness == Brightness.dark ? exclusive.dark : exclusive.light;
        return ColorScheme.fromSeed(
          seedColor: colors.primary,
          brightness: brightness,
        );
      }
    }

    // Standard FlexScheme preview — approximate with fromSeed using the
    // scheme's primary color.
    final schemeData =
        FlexColor.schemesWithCustom[prefs.flexScheme] ??
        FlexColor.schemesWithCustom[kStandardSchemes.first]!;
    final flexColors = FlexSchemeColor.from(
      primary: schemeData.light.primary,
      brightness: brightness,
    );
    return ColorScheme.fromSeed(
      seedColor: flexColors.primary,
      brightness: brightness,
    );
  }

  /// Returns true if the prefs currently point to a custom (non-standard)
  /// color source (image, seed, primary, or exclusive).
  static bool isCustomColor(ThemePrefsState prefs) {
    return prefs.useDynamic ||
        (prefs.useImageColors &&
            prefs.wallpaperSettings?.imageColorSeed != null) ||
        prefs.colorSeed != null ||
        prefs.primaryColor != null ||
        prefs.exclusiveScheme != null;
  }
}
