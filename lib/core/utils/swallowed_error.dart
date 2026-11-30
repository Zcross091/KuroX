import 'package:shonenx/core/utils/app_logger.dart';
import 'package:shonenx/core/utils/swallowed_error.dart';

/// Central sink for errors that are intentionally ignored.
///
/// Replacing bare `catch (e, st) {
  logSwallowedError(e, st);
}` blocks with this helper keeps recovery paths
/// silent for the user while still making the failure observable in debug logs
/// and in the on-disk session log, so a user bug report can be traced back to
/// the operation that actually failed.
///
/// Usage:
/// ```dart
/// try {
///   await file.delete();
/// } catch (e, st) {
///   logSwallowedError(e, st);
/// }
/// ```
void logSwallowedError(Object error, [StackTrace? stackTrace]) {
  AppLogger.w('IgnoredError', 'Non-fatal error ignored: $error', error, stackTrace);
}
