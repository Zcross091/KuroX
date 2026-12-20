import 'package:flutter/material.dart';
import 'package:shonenx/shared/widgets/liquid_glass.dart';

/// A frosted glass card for settings and UI polish.
///
/// Wraps [LiquidGlass] with conservative, non-interactive defaults suitable
/// for static content containers (settings sections, profile cards, etc.).
class FrostedCard extends StatelessWidget {
  final Widget child;
  final double radius;
  final double blurSigma;
  final EdgeInsetsGeometry padding;
  final Color? surfaceColor;
  final Color? borderColor;
  final double borderWidth;

  const FrostedCard({
    super.key,
    required this.child,
    this.radius = 16,
    this.blurSigma = 8,
    this.padding = const EdgeInsets.all(16),
    this.surfaceColor,
    this.borderColor,
    this.borderWidth = 1,
  });

  @override
  Widget build(BuildContext context) {
    return LiquidGlass(
      radius: radius,
      strength: 0.5,
      blurSigma: blurSigma,
      padding: padding,
      interactive: false,
      surfaceColor: surfaceColor,
      borderColor: borderColor,
      borderWidth: borderWidth,
      child: child,
    );
  }
}

/// A section container that groups settings tiles inside a frosted card.
class FrostedSettingsSection extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Widget> children;
  final EdgeInsetsGeometry margin;
  final bool showDividers;

  const FrostedSettingsSection({
    super.key,
    required this.title,
    this.subtitle,
    required this.children,
    this.margin = const EdgeInsets.symmetric(horizontal: 12),
    this.showDividers = true,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final items = <Widget>[];

    for (var i = 0; i < children.length; i++) {
      items.add(children[i]);
      if (showDividers && i < children.length - 1) {
        items.add(
          Divider(
            height: 1,
            thickness: 0.8,
            indent: 14,
            endIndent: 14,
            color: cs.outlineVariant.withValues(alpha: 0.25),
          ),
        );
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 6),
          child: Text(
            title.toUpperCase(),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.1,
              color: cs.primary,
            ),
          ),
        ),
        if (subtitle != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 6),
            child: Text(
              subtitle!,
              style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
            ),
          ),
        Padding(
          padding: margin,
          child: FrostedCard(
            radius: 16,
            blurSigma: 8,
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: items,
            ),
          ),
        ),
      ],
    );
  }
}
