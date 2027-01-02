import 'package:shonenx/core/utils/app_logger.dart';
import 'package:shonenx/core/utils/error_reporter.dart';

/// Central sink for errors that are intentionally ignored.
///
/// Recovery paths sometimes have to ignore a failure: a cache write that is not
/// critical, a temp file that may already be gone, a cookie sync for a host
/// that is offline. Swallowing those silently makes user bug reports
/// impossible to trace, so every ignored error is recorded here instead.
///
/// Set [notifyUser] to `true` on critical paths so the user gets a floating
/// snackbar with Copy Log / Report Issue actions instead of a silent failure.
void logSwallowedError(
  Object error, [
  StackTrace? stackTrace,
  bool notifyUser = false,
  String? userMessage,
  String? contextLabel,
]) {
  AppLogger.w(
    contextLabel ?? 'IgnoredError',
    'Non-fatal error ignored: $error',
    error,
    stackTrace,
  );
  if (notifyUser) {
    ErrorReporter.reportCriticalError(
      error,
      stackTrace,
      userMessage,
      contextLabel,
    );
  }
}
