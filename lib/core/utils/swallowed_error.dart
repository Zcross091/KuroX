import 'package:shonenx/core/utils/app_logger.dart';

/// Central sink for errors that are intentionally ignored.
///
/// Recovery paths sometimes have to ignore a failure: a cache write that is not
/// critical, a temp file that may already be gone, a cookie sync for a host
/// that is offline. Swallowing those silently makes user bug reports
/// impossible to trace, so every ignored error is recorded here instead.
///
/// Prefer this over an empty catch block:
///
///     try {
///       await file.delete();
///     } catch (e, st) {
///       logSwallowedError(e, st);
///     }
void logSwallowedError(Object error, [StackTrace? stackTrace]) {
  AppLogger.w(
    'IgnoredError',
    'Non-fatal error ignored: $error',
    error,
    stackTrace,
  );
}
