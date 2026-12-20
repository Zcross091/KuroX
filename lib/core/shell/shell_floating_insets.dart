import 'package:flutter/widgets.dart';

/// Publishes the space occupied by floating shell chrome (navigation bars,
/// islands, attachment bars) to descendants such as [AppScaffold] and pages.
///
/// Reading this widget outside the shell returns [EdgeInsets.zero], so screens
/// rendered in isolation (widget tests, TV mode, etc.) keep working with the
/// fallback values provided by `AppPageInsets`.
class ShellFloatingInsets extends InheritedWidget {
  final EdgeInsets insets;

  const ShellFloatingInsets({
    super.key,
    required this.insets,
    required super.child,
  });

  static EdgeInsets of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<ShellFloatingInsets>()
          ?.insets ??
      EdgeInsets.zero;

  @override
  bool updateShouldNotify(ShellFloatingInsets oldWidget) =>
      insets != oldWidget.insets;
}
