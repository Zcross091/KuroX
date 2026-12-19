import 'dart:io';

import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:shonenx/core/utils/app_logger.dart';
import 'package:shonenx/core/utils/swallowed_error.dart';
import 'package:shonenx/features/player/domain/media_kit_prefs.dart';

/// Configuration service for MPV (libmpv) engine properties.
///
/// Encapsulates all mpv runtime property configuration so that the
/// [MediaKitEngine] remains focused on playback lifecycle management while
/// mpv-specific tuning lives here.
class MpvEngineService {
  static final _log = AppLogger.scope('MpvEngineService');

  final MediaKitPrefs prefs;

  MpvEngineService(this.prefs);

  /// Applies all mpv runtime properties to the native player platform.
  ///
  /// Safe to call multiple times; already-applied values are re-set (idempotent).
  Future<void> applyProperties(dynamic player) async {
    if (player is! NativePlayer) return;

    Future<void> setPropSafe(String key, String value) async {
      try {
        await player.setProperty(key, value);
      } catch (e) {
        _log.w('Failed to set mpv property $key=$value: $e');
      }
    }

    // Audio
    await setPropSafe('audio-channels', prefs.audioChannel.value);
    await setPropSafe('volume-max', '200');
    try {
      await (player as dynamic).setVolume(prefs.boostVolume ? 140 : 100);
    } catch (e, st) {
      logSwallowedError(e, st);
    }

    // Audio filters
    if (prefs.audioNormalizePreset != MediaKitAudioNormalizePreset.none) {
      await setPropSafe('af', prefs.audioNormalizePreset.filter);
    } else {
      await setPropSafe('af', '');
    }

    // Caching / seeking
    await setPropSafe('cache', 'yes');
    await setPropSafe('demuxer-seekable-cache', 'yes');
    await setPropSafe('force-seekable', 'yes');
    await setPropSafe('hr-seek', prefs.preciseSeek ? 'yes' : 'no');

    // Buffer sizing (mobile vs desktop)
    final bool isMobile = Platform.isAndroid || Platform.isIOS;
    final bufferScale =
        (prefs.maxBuffer.inSeconds / 30).clamp(1.0, 10.0);
    final baseMaxBytes = isMobile ? 150 * 1024 * 1024 : 300 * 1024 * 1024;
    final maxBackBase = isMobile ? 50 * 1024 * 1024 : 100 * 1024 * 1024;

    final maxBytes =
        (baseMaxBytes * bufferScale).toInt().clamp(
          baseMaxBytes,
          isMobile ? 400 * 1024 * 1024 : 1024 * 1024 * 1024,
        );
    final backBytes =
        (maxBackBase * bufferScale).toInt().clamp(
          maxBackBase,
          isMobile ? 150 * 1024 * 1024 : 400 * 1024 * 1024,
        );

    await setPropSafe('demuxer-max-bytes', maxBytes.toString());
    await setPropSafe('demuxer-max-back-bytes', backBytes.toString());
    await setPropSafe('demuxer-lavf-probesize', '5000000');
    await setPropSafe('demuxer-lavf-analyzeduration', '5000000');

    final readaheadSecs = prefs.maxBuffer.inSeconds.clamp(60, 300).toString();
    await setPropSafe('cache-secs', readaheadSecs);
    await setPropSafe('demuxer-readahead-secs', readaheadSecs);
    await setPropSafe('cache-on-disk', 'yes');
    await setPropSafe('autosync', '30');
    await setPropSafe('framedrop', 'no');
    await setPropSafe('seg_max_retry', '5');

    // Color / video adjustments
    await setPropSafe('brightness', prefs.colorPreset.brightness.toString());
    await setPropSafe('contrast', prefs.colorPreset.contrast.toString());
    await setPropSafe('saturation', prefs.colorPreset.saturation.toString());
    await setPropSafe('gamma', prefs.colorPreset.gamma.toString());
    await setPropSafe('hue', prefs.colorPreset.hue.toString());

    // Raw user-provided configuration
    if (prefs.rawConfiguration.isNotEmpty) {
      for (final line in prefs.rawConfiguration.split('\n')) {
        final trimmed = line.trim();
        if (trimmed.isEmpty || trimmed.startsWith('#')) continue;
        final index = trimmed.indexOf('=');
        if (index != -1) {
          final key = trimmed.substring(0, index).trim();
          final value = trimmed.substring(index + 1).trim();
          await setPropSafe(key, value);
        }
      }
    }
  }

  /// Returns the recommended [VideoControllerConfiguration] for this service.
  VideoControllerConfiguration buildControllerConfiguration() {
    return VideoControllerConfiguration(
      hwdec: prefs.hwdec,
      enableHardwareAcceleration: prefs.enableHardwareAcceleration,
      vo: prefs.vo != 'auto' ? prefs.vo : null,
    );
  }
}
