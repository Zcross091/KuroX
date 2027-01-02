import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shonenx/core/utils/app_logger.dart';
import 'package:url_launcher/url_launcher.dart';

/// User-facing error reporting helper for critical non-fatal failures.
///
/// Surfaces a debounced floating snackbar with actions to copy the recent
/// diagnostic log bundle or open a pre-filled GitHub issue report.
class ErrorReporter {
  ErrorReporter._();

  static final GlobalKey<ScaffoldMessengerState> messengerKey =
      GlobalKey<ScaffoldMessengerState>();

  static const _debounceWindow = Duration(seconds: 5);
  static const _repoIssuesUrl = 'https://github.com/Zcross091/KuroX/issues/new';
  static DateTime? _lastShownAt;

  /// Builds a diagnostic bundle containing app version, platform info, error
  /// details, and the last 50 in-memory log lines.
  static Future<String> buildDiagnosticReport(
    Object error, [
    StackTrace? stackTrace,
    String? contextLabel,
  ]) async {
    String version = 'unknown';
    try {
      final info = await PackageInfo.fromPlatform();
      version = '${info.version}+${info.buildNumber}';
    } catch (_) {}

    final platform = '${Platform.operatingSystem} ${Platform.operatingSystemVersion}';
    final buffer = StringBuffer()
      ..writeln('### KuroX Error Report')
      ..writeln('- **App Version:** $version')
      ..writeln('- **Platform:** $platform');
    if (contextLabel != null && contextLabel.isNotEmpty) {
      buffer.writeln('- **Context:** $contextLabel');
    }
    buffer
      ..writeln('- **Error:** $error')
      ..writeln();

    if (stackTrace != null) {
      final frames = stackTrace.toString().split('\n').take(12).join('\n');
      buffer
        ..writeln('#### Stack Trace')
        ..writeln('```')
        ..writeln(frames)
        ..writeln('```')
        ..writeln();
    }

    buffer
      ..writeln('#### Recent Logs (last 50 lines)')
      ..writeln('```')
      ..writeln(AppLogger.getRecentLogsText(50))
      ..writeln('```');
    return buffer.toString();
  }

  /// Shows a rate-limited snackbar offering "Copy Log" and "Report Issue"
  /// actions for critical errors that would otherwise fail silently.
  static void reportCriticalError(
    Object error, [
    StackTrace? stackTrace,
    String? userMessage,
    String? contextLabel,
  ]) {
    final now = DateTime.now();
    if (_lastShownAt != null && now.difference(_lastShownAt!) < _debounceWindow) {
      return;
    }
    final messenger = messengerKey.currentState;
    if (messenger == null) return;
    _lastShownAt = now;

    final message = userMessage ?? 'Something went wrong: $error';
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 7),
          content: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline_rounded, size: 18, color: Colors.white),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      message,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              TextButton(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                onPressed: () {
                  unawaited(_copyReport(error, stackTrace, contextLabel));
                },
                child: const Text('Copy Log'),
              ),
            ],
          ),
          action: SnackBarAction(
            label: 'Report',
            onPressed: () {
              unawaited(_openIssue(error, stackTrace, contextLabel));
            },
          ),
        ),
      );
  }

  static Future<void> _copyReport(
    Object error,
    StackTrace? stackTrace,
    String? contextLabel,
  ) async {
    final report = await buildDiagnosticReport(error, stackTrace, contextLabel);
    await Clipboard.setData(ClipboardData(text: report));
    messengerKey.currentState?.showSnackBar(
      const SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text('Error log copied to clipboard'),
      ),
    );
  }

  static Future<void> _openIssue(
    Object error,
    StackTrace? stackTrace,
    String? contextLabel,
  ) async {
    final report = await buildDiagnosticReport(error, stackTrace, contextLabel);
    final truncatedBody = report.length > 3500
        ? '${report.substring(0, 3500)}\n...(truncated)'
        : report;
    final uri = Uri.parse(_repoIssuesUrl).replace(
      queryParameters: {
        'title': '[Bug] ${error.toString().split('\n').first}',
        'body': truncatedBody,
      },
    );
    bool launched = false;
    try {
      launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      launched = false;
    }
    if (!launched) {
      await Clipboard.setData(ClipboardData(text: report));
      messengerKey.currentState?.showSnackBar(
        const SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text('Could not open browser. Error log copied to clipboard.'),
        ),
      );
    }
  }
}
