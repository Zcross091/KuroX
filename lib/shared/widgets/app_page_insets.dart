import 'package:flutter/widgets.dart';
import 'package:shonenx/core/shell/shell_floating_insets.dart';

/// Shared page padding helpers that account for the floating shell chrome.
///
/// [AppScaffold] already reserves `ShellFloatingInsets.bottom` for the shell
/// bar, so scrollable bodies inside it only need the extra breathing room from
/// [gapOf]. Use [bottomOf] when a scrollable renders directly beneath the shell
/// without an [AppScaffold] body reservation. Both fall back to sensible
/// values outside the shell.
abstract final class AppPageInsets {
  static const horizontal = 12.0;
  static const top = 8.0;
  static const paneGap = 28.0;
  static const sides = EdgeInsets.symmetric(horizontal: horizontal);

  /// Total bottom inset needed by content that scrolls all the way under the
  /// shell chrome.
  static double bottomOf(BuildContext context) {
    final navigation = ShellFloatingInsets.of(context).bottom;
    return navigation > 0 ? navigation + 24 : 32;
  }

  /// Extra bottom gap for scrollables whose surrounding `AppScaffold` already
  /// reserves `ShellFloatingInsets.bottom`.
  static double gapOf(BuildContext context) {
    final navigation = ShellFloatingInsets.of(context).bottom;
    return navigation > 0 ? 24 : 32;
  }

  static EdgeInsets scroll(
    BuildContext context, {
    double top = AppPageInsets.top,
    bool besideSidebar = false,
  }) => EdgeInsetsDirectional.fromSTEB(
    besideSidebar ? 0 : horizontal,
    top,
    horizontal,
    bottomOf(context),
  ).resolve(Directionality.of(context));
}
