import 'dart:async';

import 'package:better_player_plus/better_player_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shonenx/core/utils/app_logger.dart';
import 'package:shonenx/features/player/engine/video_engine.dart';
import 'package:shonenx/features/player/providers/video_engine_provider.dart';
import 'package:shonenx/shared/models/video_stream.dart' as stream;

/// A [VideoEngine] implementation backed by [better_player_plus].
///
/// This engine provides HLS/DASH adaptive streaming with automatic quality
/// selection, hardware-accelerated decoding, and built-in buffering controls.
/// It is offered as an alternative to [MediaKitEngine] for devices or
/// platforms where libmpv is unavailable or causes issues.
class BetterPlayerEngine implements VideoEngine {
  static final _log = AppLogger.scope('BetterPlayerEngine');

  final Ref ref;

  BetterPlayerController? _controller;
  final ValueNotifier<BetterPlayerController?> _controllerNotifier =
      ValueNotifier<BetterPlayerController?>(null);
  void Function(BetterPlayerEvent)? _activeListener;
  Completer<void>? _initCompleter;
  bool _disposed = false;

  BetterPlayerEngine(this.ref);

  void _releaseCurrentController() {
    final old = _controller;
    final oldListener = _activeListener;
    _controller = null;
    _activeListener = null;
    if (_initCompleter != null && !_initCompleter!.isCompleted) {
      _initCompleter!.complete();
    }
    _initCompleter = null;
    if (old != null) {
      if (oldListener != null) {
        old.removeEventsListener(oldListener);
      }
      old.dispose();
    }
  }

  // ---------------------------------------------------------------------------
  // Public API
  // ---------------------------------------------------------------------------

  @override
  Future<void> initialize(
    stream.VideoStream videoStream, {
    stream.SubtitleTrack? subtitle,
    Duration? startAt,
  }) async {
    _log.i('Initializing with URL: ${videoStream.url}');
    if (_disposed) return;

    _releaseCurrentController();

    final subtitles = <BetterPlayerSubtitlesSource>[];
    if (subtitle != null && subtitle.url.isNotEmpty) {
      subtitles.add(
        BetterPlayerSubtitlesSource(
          type: BetterPlayerSubtitlesSourceType.network,
          name: subtitle.language,
          urls: [subtitle.url],
        ),
      );
    }

    final dataSource = BetterPlayerDataSource(
      BetterPlayerDataSourceType.network,
      videoStream.url,
      headers: videoStream.headers,
      subtitles: subtitles.isNotEmpty ? subtitles : null,
      useAsmsTracks: true,
      useAsmsAudioTracks: true,
      useAsmsSubtitles: false,
      liveStream: false,
    );

    final config = BetterPlayerConfiguration(
      autoPlay: true,
      looping: false,
      fullScreenByDefault: false,
      allowedScreenSleep: false,
      startAt: startAt,
      controlsConfiguration: const BetterPlayerControlsConfiguration(
        showControls: false, // KuroX renders its own controls overlay
      ),
      deviceOrientationsAfterFullScreen: const [],
      deviceOrientationsOnFullScreen: const [],
    );

    final completer = Completer<void>();
    _initCompleter = completer;

    final controller = BetterPlayerController(
      config,
      betterPlayerDataSource: dataSource,
    );
    void listener(BetterPlayerEvent event) => _onEvent(controller, event);

    _controller = controller;
    _activeListener = listener;
    controller.addEventsListener(listener);
    _controllerNotifier.value = controller;

    // Seed initial state
    ref
        .read(videoEngineStateProvider.notifier)
        .updateState(isBuffering: true, isPlaying: false);

    return completer.future;
  }

  void _onEvent(BetterPlayerController source, BetterPlayerEvent event) {
    if (_disposed || !identical(source, _controller)) return;

    switch (event.betterPlayerEventType) {
      case BetterPlayerEventType.play:
        ref
            .read(videoEngineStateProvider.notifier)
            .updateState(isPlaying: true);
      case BetterPlayerEventType.pause:
        ref
            .read(videoEngineStateProvider.notifier)
            .updateState(isPlaying: false);
      case BetterPlayerEventType.progress:
        final pos = source.videoPlayerController?.value.position;
        final dur = source.videoPlayerController?.value.duration;
        if (pos != null && dur != null) {
          ref.read(videoEngineStateProvider.notifier).updateState(
                position: pos,
                duration: dur,
              );
        }
      case BetterPlayerEventType.bufferingStart:
        ref
            .read(videoEngineStateProvider.notifier)
            .updateState(isBuffering: true);
      case BetterPlayerEventType.bufferingEnd:
        ref
            .read(videoEngineStateProvider.notifier)
            .updateState(isBuffering: false);
      case BetterPlayerEventType.initialized:
        final dur =
            source.videoPlayerController?.value.duration ?? Duration.zero;
        ref.read(videoEngineStateProvider.notifier).updateState(
              duration: dur,
              isBuffering: false,
            );
        if (_initCompleter != null && !_initCompleter!.isCompleted) {
          _initCompleter!.complete();
        }
      case BetterPlayerEventType.exception:
        final message = event.parameters?['exception']?.toString() ??
            'BetterPlayer failed to load stream';
        ref
            .read(videoEngineStateProvider.notifier)
            .updateState(isBuffering: false, isPlaying: false);
        if (_initCompleter != null && !_initCompleter!.isCompleted) {
          _initCompleter!.completeError(Exception(message));
        }
      default:
        break;
    }
  }

  // ---------------------------------------------------------------------------
  // VideoEngine interface
  // ---------------------------------------------------------------------------

  @override
  Widget buildVideoView() {
    return Consumer(
      builder: (context, ref, _) {
        final fit = ref.watch(videoEngineStateProvider.select((s) => s.fit));
        return ValueListenableBuilder<BetterPlayerController?>(
          valueListenable: _controllerNotifier,
          builder: (context, controller, _) {
            if (controller == null) {
              return const ColoredBox(color: Colors.black);
            }
            final aspectRatio = controller.getAspectRatio() ?? 16 / 9;
            return SizedBox.expand(
              child: FittedBox(
                fit: fit,
                clipBehavior: Clip.hardEdge,
                child: SizedBox(
                  width: 900 * aspectRatio,
                  height: 900,
                  child: BetterPlayer(controller: controller),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget? buildSettingsView(BuildContext context) => null;

  @override
  Future<void> play() async {
    await _controller?.play();
  }

  @override
  Future<void> pause() async {
    await _controller?.pause();
  }

  @override
  Future<void> seekTo(Duration position) async {
    _log.d('Seeking to $position');
    await _controller?.seekTo(position);
  }

  @override
  Future<void> seekRelative(Duration offset) async {
    final current = _controller?.videoPlayerController?.value.position ??
        Duration.zero;
    await seekTo(current + offset);
  }

  @override
  Future<void> changeQuality(stream.VideoStream newStream) async {
    _log.i('Changing quality to: ${newStream.url}');
    final currentPos =
        _controller?.videoPlayerController?.value.position ?? Duration.zero;
    await initialize(newStream, startAt: currentPos);
  }

  @override
  Future<void> setSubtitle(stream.SubtitleTrack? subtitle) async {
    if (_controller == null) return;
    if (subtitle == null || subtitle.url.isEmpty) {
      _controller!.setupSubtitleSource(
        BetterPlayerSubtitlesSource(
          type: BetterPlayerSubtitlesSourceType.none,
        ),
      );
      return;
    }
    _controller!.setupSubtitleSource(
      BetterPlayerSubtitlesSource(
        type: BetterPlayerSubtitlesSourceType.network,
        name: subtitle.language,
        urls: [subtitle.url],
      ),
    );
  }

  @override
  Future<void> setAudioTrack(stream.AudioTrack track) async {
    _log.w('Audio track switching is not directly supported in better_player_plus');
  }

  @override
  Future<void> setSpeed(double speed) async {
    await _controller?.setSpeed(speed);
  }

  @override
  Future<void> dispose() async {
    _log.i('Disposing BetterPlayerEngine');
    _disposed = true;
    _releaseCurrentController();
    _controllerNotifier.dispose();
  }

  @override
  Duration get currentPosition =>
      _controller?.videoPlayerController?.value.position ?? Duration.zero;

  @override
  Duration get currentDuration =>
      _controller?.videoPlayerController?.value.duration ?? Duration.zero;
}
