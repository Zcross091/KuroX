import 'package:flutter/material.dart';
import 'package:shonenx/shared/widgets/liquid_glass.dart';

/// A frosted glass card for settings and UI polish.
///
/// Wraps [LiquidGlass] with conservative, non-interactive defaults suitable
/// for static content containers (settings sections, profile cards, etc.).
/// Provides a subtle blur background with a breathing border highlight.
class FrostedCard extends StatelessWidget {
  final Widget child;
  final double radius;
  final double blurSigma;
  final EdgeInsetsGeometry padding;
  final Color? borderColor;
  final double borderWidth;

  const FrostedCard({
    super.key,
    required this.child,
    this.radius = 16,
    this.blurSigma = 8,
    this.padding = const EdgeInsets.all(16),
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
      child: child,
    );
  }
}

/// A section container that groups settings tiles inside a frosted card.
class FrostedSettingsSection extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<Widget> children;

  const FrostedSettingsSection({
    super.key,
    required this.title,
    this.subtitle,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Text(
            title.toUpperCase(),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.1,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        ),
        if (subtitle != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              subtitle!,
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        const SizedBox(height: 8),
        FrostedCard(
          radius: 14,
          blurSigma: 6,
          padding: const EdgeInsets.all(0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}
