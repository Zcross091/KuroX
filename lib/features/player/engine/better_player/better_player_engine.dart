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
  bool _disposed = false;

  BetterPlayerEngine(this.ref);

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

    final subtitles = <BetterPlayerSubtitlesSource>[];
    if (subtitle != null && subtitle.url.isNotEmpty) {
      subtitles.add(
        BetterPlayerSubtitlesSource(
          type: BetterPlayerSubtitlesSourceType.network,
          name: subtitle.language ?? 'Default',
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

    _controller = BetterPlayerController(config, betterPlayerDataSource: dataSource);

    _controller!.addEventsListener(_onEvent);

    // Seed initial state
    ref
        .read(videoEngineStateProvider.notifier)
        .updateState(isBuffering: true, isPlaying: false);
  }

  void _onEvent(BetterPlayerEvent event) {
    if (_disposed) return;
    final ctrl = _controller;
    if (ctrl == null) return;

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
        final pos = ctrl.videoPlayerController?.value.position;
        final dur = ctrl.videoPlayerController?.value.duration;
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
            ctrl.videoPlayerController?.value.duration ?? Duration.zero;
        ref.read(videoEngineStateProvider.notifier).updateState(
              duration: dur,
              isBuffering: false,
            );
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
        if (_controller == null) return const ColoredBox(color: Colors.black);
        return AspectRatio(
          aspectRatio: _controller!.getAspectRatio() ?? 16 / 9,
          child: BetterPlayer(controller: _controller!),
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
        name: subtitle.language ?? 'Default',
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
    _controller?.removeEventsListener(_onEvent);
    _controller?.dispose();
    _controller = null;
  }

  @override
  Duration get currentPosition =>
      _controller?.videoPlayerController?.value.position ?? Duration.zero;

  @override
  Duration get currentDuration =>
      _controller?.videoPlayerController?.value.duration ?? Duration.zero;
}
