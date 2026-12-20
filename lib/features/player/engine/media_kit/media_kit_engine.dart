import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:shonenx/core/utils/app_logger.dart';
import 'package:shonenx/core/utils/swallowed_error.dart';
import 'package:shonenx/features/player/domain/media_kit_prefs.dart';
import 'package:shonenx/features/player/domain/subtitle_prefs.dart';
import 'package:shonenx/features/player/engine/mpv_engine_service.dart';
import 'package:shonenx/features/player/engine/video_engine.dart';
import 'package:shonenx/features/player/presentation/widgets/media_kit/media_kit_settings.dart';
import 'package:shonenx/shared/models/video_stream.dart' as stream;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shonenx/features/player/providers/video_engine_provider.dart';
import 'package:shonenx/features/player/providers/subtitle_prefs_provider.dart';

class MediaKitEngine implements VideoEngine {
  static final _log = AppLogger.scope('MediaKitEngine');

  late final Player _player;
  late final VideoController _controller;

  MediaKitPrefs prefs;
  final Ref ref;
  final MpvEngineService mpvService;

  bool _disposed = false;

  StreamSubscription<Duration>? _positionSubscription;
  final List<StreamSubscription> _subscriptions = [];

  MediaKitEngine(this.prefs, this.ref)
      : mpvService = MpvEngineService(prefs) {
    _player = Player();
    _controller = VideoController(
      _player,
      configuration: mpvService.buildControllerConfiguration(),
    );
    applyPrefs();

    _subscriptions.addAll([
      _player.stream.position.listen((pos) {
        if (!_disposed) {
          ref
              .read(videoEngineStateProvider.notifier)
              .updateState(position: pos);
        }
      }),
      _player.stream.duration.listen((dur) {
        if (!_disposed) {
          ref
              .read(videoEngineStateProvider.notifier)
              .updateState(duration: dur);
        }
      }),
      _player.stream.buffer.listen((buf) {
        if (!_disposed) {
          ref.read(videoEngineStateProvider.notifier).updateState(buffer: buf);
        }
      }),
      _player.stream.playing.listen((playing) {
        if (!_disposed) {
          ref
              .read(videoEngineStateProvider.notifier)
              .updateState(isPlaying: playing);
        }
      }),
      _player.stream.buffering.listen((buffering) {
        if (!_disposed) {
          ref
              .read(videoEngineStateProvider.notifier)
              .updateState(isBuffering: buffering);
        }
      }),
      _player.stream.tracks.listen((tracks) {
        if (!_disposed) {
          final audioList = tracks.audio.map((t) => _mapAudioTrack(t)).toList();
          ref
              .read(videoEngineStateProvider.notifier)
              .updateState(audioTracks: audioList);
        }
      }),
      _player.stream.track.listen((track) {
        if (!_disposed) {
          ref
              .read(videoEngineStateProvider.notifier)
              .updateState(activeAudioTrack: _mapAudioTrack(track.audio));
        }
      }),
    ]);

    Future.microtask(() {
      if (!_disposed) {
        final initialAudioList = _player.state.tracks.audio
            .map((t) => _mapAudioTrack(t))
            .toList();
        ref
            .read(videoEngineStateProvider.notifier)
            .updateState(
              audioTracks: initialAudioList,
              activeAudioTrack: _mapAudioTrack(_player.state.track.audio),
            );
      }
    });
  }

  Future<void> _waitUntilReady(Future<void> Function() onReady) async {
    await _positionSubscription?.cancel();
    _positionSubscription = null;

    final completer = Completer<void>();
    var handled = false;

    _positionSubscription = _player.stream.position.listen((position) async {
      if (handled || position.inMilliseconds <= 0) return;
      handled = true;

      await _positionSubscription?.cancel();
      _positionSubscription = null;

      try {
        await onReady();
      } finally {
        if (!completer.isCompleted) completer.complete();
      }
    });

    try {
      await completer.future.timeout(const Duration(seconds: 4));
    } catch (_) {
      // Timeout reached before position advanced (e.g. stream buffering/paused), run onReady and proceed
      if (!handled) {
        handled = true;
        await _positionSubscription?.cancel();
        _positionSubscription = null;
        try {
          await onReady();
        } catch (e, st) {
          logSwallowedError(e, st);
        }
      }
    }
  }

  Future<void> _waitForSeekableAndSeek(Duration startAt) async {
    try {
      // Wait for stream duration to be established if not already
      if (_player.state.duration <= Duration.zero) {
        await _player.stream.duration
            .firstWhere((dur) => dur > Duration.zero)
            .timeout(const Duration(seconds: 2));
      }
    } catch (_) {
      _log.w('Timeout waiting for stream duration, proceeding with seek');
    }

    // Clamp seek target within known duration if available
    final knownDuration = _player.state.duration;
    Duration target = startAt;
    if (knownDuration > Duration.zero && target >= knownDuration) {
      target = Duration.zero;
    }

    try {
      await _player.seek(target);
    } catch (e) {
      _log.e('Failed to seek to $target: $e');
    }

    // Wait for the position stream to confirm that the seek landed near the target
    try {
      await _player.stream.position
          .firstWhere(
            (pos) => (pos.inMilliseconds - target.inMilliseconds).abs() < 15000,
          )
          .timeout(const Duration(seconds: 1));
      _log.i('Successfully resumed playback near target: ${_player.state.position}');
    } catch (_) {
      // If position has not updated, retry seek once as a fallback
      final currentPos = _player.state.position;
      if ((currentPos.inMilliseconds - target.inMilliseconds).abs() > 15000) {
        _log.w('Position is $currentPos, retrying seek to $target');
        try {
          await _player.seek(target);
        } catch (e, st) {
          logSwallowedError(e, st);
        }
      }
    }
  }

  @override
  Future<void> initialize(
    stream.VideoStream stream, {
    stream.SubtitleTrack? subtitle,
    Duration? startAt,
  }) async {
    _log.i('Initializing player with URL: ${stream.url}, startAt: $startAt');
    final media = Media(stream.url, httpHeaders: stream.headers);

    final bool hasResumePoint = startAt != null && startAt.inSeconds > 2;

    if (!hasResumePoint) {
      // Normal playback from start
      await _player.open(media, play: true);
      await _waitUntilReady(() async {
        if (subtitle != null) {
          await setSubtitle(subtitle);
        }
      });
      return;
    }

    // Playback with resume point:
    // Open in paused state to avoid playing the first frame/audio at 0:00,
    // wait for player to establish duration & ready state before seeking.
    await _player.open(media, play: false);

    if (subtitle != null) {
      await setSubtitle(subtitle);
    }

    await _waitForSeekableAndSeek(startAt);

    // Start playback directly from the resumed position
    await _player.play();
  }

  @override
  Widget buildVideoView() {
    return Consumer(
      builder: (context, ref, _) {
        final fit = ref.watch(videoEngineStateProvider.select((s) => s.fit));
        final subtitlePrefs = ref.watch(subtitlePrefsProvider);
        final screenWidth = MediaQuery.sizeOf(context).width;
        final responsiveFontSize = getResponsiveSubtitleSize(
          screenWidth,
          subtitlePrefs.fontSize,
        );

        return Video(
          controller: _controller,
          controls: NoVideoControls,
          fit: fit,
          pauseUponEnteringBackgroundMode: false,
          resumeUponEnteringForegroundMode: false,
          subtitleViewConfiguration: SubtitleViewConfiguration(
            padding: EdgeInsets.only(bottom: subtitlePrefs.bottomPadding),
            style: getSubtitleStrokeStyleInShadowForm(
              subtitlePrefs,
              responsiveFontSize,
            ),
            textScaler: TextScaler.linear(subtitlePrefs.fontSize / 1.2),
          ),
        );
      },
    );
  }

  @override
  Widget? buildSettingsView(BuildContext context) => MediaKitSettings();

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seekTo(Duration position) async {
    final sw = Stopwatch()..start();
    _log.d('Seeking to $position');
    await _player.seek(position);
    sw.stop();
    _log.d('Seek to $position issued in ${sw.elapsedMilliseconds}ms');
  }

  @override
  Future<void> seekRelative(Duration offset) async {
    final currentPos = _player.state.position;
    final target = currentPos + offset;
    _log.d('Relative seek by $offset -> $target');
    final sw = Stopwatch()..start();
    await _player.seek(target);
    sw.stop();
    _log.d(
      'Relative seek to $target issued in ${sw.elapsedMilliseconds}ms',
    );
  }

  @override
  Future<void> changeQuality(stream.VideoStream newStream) async {
    _log.i('Changing quality to URL: ${newStream.url}');
    final currentPos = _player.state.position;

    await _player.open(Media(newStream.url, httpHeaders: newStream.headers));
    await _waitUntilReady(() async {
      await _player.seek(currentPos);
      await _player.play();
    });
  }

  @override
  Future<void> setSubtitle(stream.SubtitleTrack? subtitle) async {
    if (subtitle == null || subtitle.url.isEmpty) {
      _log.d('Disabling subtitle');
      await _player.setSubtitleTrack(SubtitleTrack.no());
    } else {
      _log.d('Setting subtitle: ${subtitle.url} (lang: ${subtitle.language})');
      final raw = subtitle.url;
      final uriStr = (raw.startsWith('http://') ||
              raw.startsWith('https://') ||
              raw.startsWith('file://'))
          ? raw
          : Uri.file(raw).toString();
      await _player.setSubtitleTrack(
        SubtitleTrack.uri(uriStr, language: subtitle.language),
      );
    }
  }

  stream.AudioTrack _mapAudioTrack(AudioTrack track) {
    if (track.id == 'auto') return stream.AudioTrack.auto;
    if (track.id == 'no') return stream.AudioTrack.none;

    final title = track.title?.trim();
    final lang = track.language?.trim();

    String label;
    if (title != null && title.isNotEmpty) {
      if (lang != null &&
          lang.isNotEmpty &&
          !title.toLowerCase().contains(lang.toLowerCase())) {
        label = '$title ($lang)';
      } else {
        label = title;
      }
    } else if (lang != null && lang.isNotEmpty) {
      label = lang.toUpperCase();
    } else {
      label = 'Track ${track.id}';
    }

    return stream.AudioTrack(id: track.id, label: label, language: lang);
  }

  @override
  Future<void> setAudioTrack(stream.AudioTrack track) async {
    if (track.id == 'auto') {
      _log.d('Setting audio track: auto');
      await _player.setAudioTrack(AudioTrack.auto());
    } else if (track.id == 'no') {
      _log.d('Disabling audio track');
      await _player.setAudioTrack(AudioTrack.no());
    } else {
      final target = _player.state.tracks.audio.firstWhere(
        (t) => t.id == track.id,
        orElse: () => AudioTrack.auto(),
      );
      _log.d('Setting audio track: ${target.id} (${target.title})');
      await _player.setAudioTrack(target);
    }
  }

  @override
  Future<void> setSpeed(double speed) async {
    await _player.setRate(speed);
  }

  @override
  Future<void> dispose() async {
    _log.i('Disposing engine');
    _disposed = true;
    await _positionSubscription?.cancel();
    for (final sub in _subscriptions) {
      await sub.cancel();
    }
    await _player.dispose();
  }

  /// Re-applies MPV preferences after they change at runtime.
  Future<void> applyPrefs([MediaKitPrefs? updatedPrefs]) async {
    _log.d('Applying MPV preferences');
    if (_disposed) return;
    if (updatedPrefs != null) {
      prefs = updatedPrefs;
      mpvService.prefs = updatedPrefs;
    }
    await mpvService.applyProperties(_player.platform);
  }

  @override
  Duration get currentPosition => _player.state.position;

  @override
  Duration get currentDuration => _player.state.duration;
}
