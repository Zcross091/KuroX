import 'package:flutter/widgets.dart';

/// Helpers for honoring the platform/accessibility "reduce motion" setting.
///
/// Flutter's built-in controllers and implicit animations keep their configured
/// durations even when `MediaQuery.disableAnimations` is true, so widgets must
/// opt in explicitly. Use [Motion.duration] for implicit animations and
/// [Motion.reduceMotion] to skip decorative transitions altogether.
abstract final class Motion {
  static bool reduceMotion(BuildContext context) =>
      MediaQuery.maybeOf(context)?.disableAnimations ?? false;

  static bool enabled(BuildContext context) => !reduceMotion(context);

  static Duration duration(BuildContext context, Duration normal) =>
      reduceMotion(context) ? Duration.zero : normal;
}
