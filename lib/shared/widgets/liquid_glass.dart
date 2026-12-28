import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:shonenx/core/utils/motion.dart';

/// A theme-aware frosted glass surface container.
///
/// Uses [BackdropFilter] blur combined with a subtle translucent tint, specular
/// top-left sheen, and crisp hairline border so cards remain visually distinct
/// over wallpapers, gradients, and flat light/dark/AMOLED backgrounds alike.
///
/// Unlike shader-backed implementations, this widget requires no external
/// fragment shader asset and runs zero idle animation tickers.
class LiquidGlass extends StatefulWidget {
  final Widget child;
  final double radius;

  /// Controls sheen and border contrast intensity in the range `0.0..1.0`.
  final double strength;
  final double blurSigma;
  final EdgeInsetsGeometry padding;
  final bool interactive;
  final VoidCallback? onTap;
  final Color? surfaceColor;
  final Color? borderColor;
  final double borderWidth;

  const LiquidGlass({
    super.key,
    required this.child,
    this.radius = 24,
    this.strength = 0.5,
    this.blurSigma = 8,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
    this.interactive = true,
    this.onTap,
    this.surfaceColor,
    this.borderColor,
    this.borderWidth = 1.0,
  });

  @override
  State<LiquidGlass> createState() => _LiquidGlassState();
}

class _LiquidGlassState extends State<LiquidGlass> {
  final ValueNotifier<double> _pressScale = ValueNotifier(1.0);

  @override
  void dispose() {
    _pressScale.dispose();
    super.dispose();
  }

  void _setPressed(bool pressed) {
    if (!widget.interactive || widget.onTap == null) return;
    final next = pressed ? 0.985 : 1.0;
    if (_pressScale.value == next) return;
    _pressScale.value = next;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final clampedStrength = widget.strength.clamp(0.0, 1.0);
    final borderRadius = BorderRadius.circular(widget.radius);

    final baseTint =
        widget.surfaceColor ??
        (isDark
            ? Color.alphaBlend(
                cs.surfaceContainerHighest.withValues(alpha: 0.42),
                Colors.white.withValues(alpha: 0.04),
              )
            : Color.alphaBlend(
                cs.surfaceContainerLow.withValues(alpha: 0.85),
                Colors.white.withValues(alpha: 0.35),
              ));

    final highlightAlpha = isDark
        ? 0.04 + 0.06 * clampedStrength
        : 0.35 + 0.25 * clampedStrength;

    final effectiveBorderColor =
        widget.borderColor ??
        (isDark
            ? Colors.white.withValues(alpha: 0.08 + 0.09 * clampedStrength)
            : cs.outlineVariant.withValues(alpha: 0.45 + 0.25 * clampedStrength));

    final decoration = BoxDecoration(
      borderRadius: borderRadius,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color.alphaBlend(
            Colors.white.withValues(alpha: highlightAlpha),
            baseTint,
          ),
          baseTint,
        ],
      ),
      border: widget.borderWidth > 0
          ? Border.all(
              color: effectiveBorderColor,
              width: widget.borderWidth,
            )
          : null,
      boxShadow: isDark
          ? null
          : [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
    );

    Widget content = DecoratedBox(
      decoration: decoration,
      child: Padding(padding: widget.padding, child: widget.child),
    );

    if (widget.blurSigma > 0) {
      content = BackdropFilter(
        filter: ui.ImageFilter.blur(
          sigmaX: widget.blurSigma,
          sigmaY: widget.blurSigma,
        ),
        child: content,
      );
    }

    content = ClipRRect(borderRadius: borderRadius, child: content);

    if (!widget.interactive && widget.onTap == null) {
      return content;
    }

    final reduceMotion = Motion.reduceMotion(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) {
        if (!reduceMotion) _setPressed(true);
      },
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      onTap: widget.onTap,
      child: ValueListenableBuilder<double>(
        valueListenable: _pressScale,
        child: content,
        builder: (context, scale, child) => AnimatedScale(
          scale: reduceMotion ? 1.0 : scale,
          duration: Motion.duration(context, const Duration(milliseconds: 140)),
          curve: Curves.easeOutCubic,
          child: child,
        ),
      ),
    );
  }
}
