import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shonenx/core/utils/app_logger.dart';

/// Edge positions for Picture-in-Picture window placement.
enum PipEdge { topLeft, topRight, bottomLeft, bottomRight }

/// Manages Picture-in-Picture (PiP) mode for the video player.
///
/// On Android, this wraps `enterPictureInPicture()` and handles edge placement
/// of the PiP window. On desktop, PiP is a no-op (window management is handled
/// separately via `window_manager`).
///
/// The PiP service does not block the navigation shell — entering PiP simply
/// backgrounds the player surface while the app shell remains responsive.
class VideoEnginePip {
  static final _log = AppLogger.scope('VideoEnginePip');

  static bool isInPiP = false;
  static bool _autoPipEnabled = false;

  /// True while the app is entering/in PiP mode or auto-PiP is active during
  /// playback so lifecycle handlers skip pausing on PiP transition.
  static bool get shouldPreservePlaybackOnBackground =>
      isInPiP || _autoPipEnabled;

  final PipEdge edge;

  VideoEnginePip({this.edge = PipEdge.bottomRight});

  /// Whether PiP is supported on the current platform.
  bool get isSupported {
    if (kIsWeb) return false;
    if (Platform.isAndroid) return true;
    return false;
  }

  /// Enters Picture-in-Picture mode.
  ///
  /// On Android, this calls `enterPictureInPicture()` with the specified edge
  /// ratio hints. Returns `true` if PiP was entered successfully.
  Future<bool> enterPiP() async {
    if (!isSupported) {
      _log.w('PiP not supported on this platform');
      return false;
    }

    isInPiP = true;
    try {
      if (Platform.isAndroid) {
        await _enterAndroidPiP();
      }
      _log.i('Entered PiP mode at edge: $edge');
      return true;
    } catch (e, st) {
      isInPiP = false;
      _log.e('Failed to enter PiP mode', e, st);
      return false;
    }
  }

  /// Exits Picture-in-Picture mode.
  ///
  /// On Android, this is typically handled automatically when the user taps
  /// the PiP window. This method is provided for symmetry.
  Future<void> exitPiP() async {
    isInPiP = false;
    _log.i('PiP exit requested');
    // On Android, exiting PiP is user-initiated via the PiP window.
    // No programmatic exit is required by the platform API.
  }

  /// Returns the aspect ratio hint for the PiP window based on [edge].
  ///
  /// Android uses `setAspectRatio` to suggest the PiP window dimensions.
  double get aspectRatioHint {
    switch (edge) {
      case PipEdge.topLeft:
      case PipEdge.topRight:
      case PipEdge.bottomLeft:
      case PipEdge.bottomRight:
        // Default PiP aspect ratio (16:9 landscape orientation hint)
        return 16 / 9;
    }
  }

  static const MethodChannel _channel = MethodChannel('shonenx/pip');

  /// Enables or disables Android auto-PiP when the user presses Home.
  /// Should only be enabled while video playback is actively running.
  static Future<void> setAutoPipEnabled(bool enabled) async {
    _autoPipEnabled = enabled;
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('setAutoPipEnabled', enabled);
    } catch (e, st) {
      _log.w('Failed to update auto-PiP state: $e', e, st);
    }
  }

  Future<void> _enterAndroidPiP() async {
    await _channel.invokeMethod('enterPictureInPicture', {
      'aspectRatio': aspectRatioHint,
      'edge': edge.name,
    });
  }
}

/// A simple PiP edge placement helper for computing the PiP window's
/// preferred screen corner based on device size and current orientation.
class PipEdgePlacement {
  /// Computes the PiP edge based on the current device size.
  ///
  /// Prefers the corner opposite to the most recently interacted area.
  static PipEdge computeEdge({
    required double screenWidth,
    required double screenHeight,
    Offset? lastTouchPosition,
  }) {
    if (lastTouchPosition == null) {
      return PipEdge.bottomRight;
    }

    final centerX = screenWidth / 2;
    final centerY = screenHeight / 2;

    // Place PiP in the corner opposite to the last touch.
    final isTouchLeft = lastTouchPosition.dx < centerX;
    final isTouchTop = lastTouchPosition.dy < centerY;

    if (isTouchLeft && isTouchTop) {
      return PipEdge.bottomRight;
    } else if (!isTouchLeft && isTouchTop) {
      return PipEdge.bottomLeft;
    } else if (isTouchLeft && !isTouchTop) {
      return PipEdge.topRight;
    } else {
      return PipEdge.topLeft;
    }
  }
}
