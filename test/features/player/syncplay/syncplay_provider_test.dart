import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shonenx/features/player/engine/video_engine.dart';
import 'package:shonenx/features/player/providers/video_engine_provider.dart';
import 'package:shonenx/features/player/syncplay/domain/models/syncplay_message.dart';
import 'package:shonenx/features/player/syncplay/providers/syncplay_provider.dart';
import 'package:shonenx/shared/models/video_stream.dart';

/// A scriptable [VideoEngine] so the provider tests can run without real
/// media players: every method is a no-op that just records the call.
class FakeEngine implements VideoEngine {
  final List<Duration> seekCalls = [];
  int playCalls = 0;
  int pauseCalls = 0;
  Duration _currentPosition = Duration.zero;

  @override
  Future<void> play() async => playCalls++;

  @override
  Future<void> pause() async => pauseCalls++;

  @override
  Future<void> seekTo(Duration position) async {
    seekCalls.add(position);
    _currentPosition = position;
  }

  @override
  Duration get currentPosition => _currentPosition;

  @override
  Duration get currentDuration => const Duration();

  // --- Unused by the tests, but required by the interface ---

  @override
  Future<void> initialize(
    VideoStream stream, {
    SubtitleTrack? subtitle,
    Duration? startAt,
  }) async {}

  @override
  Widget buildVideoView() => const SizedBox();

  @override
  Widget? buildSettingsView(BuildContext context) => null;

  @override
  Future<void> seekRelative(Duration offset) async {}

  @override
  Future<void> changeQuality(VideoStream newStream) async {}

  @override
  Future<void> setSubtitle(SubtitleTrack? subtitle) async {}

  @override
  Future<void> setAudioTrack(AudioTrack track) async {}

  @override
  Future<void> setSpeed(double speed) async {}

  @override
  Future<void> dispose() async {}
}

Future<void> waitFor(
  bool Function() predicate, {
  Duration timeout = const Duration(seconds: 5),
  String message = 'condition not met',
}) async {
  final deadline = DateTime.now().add(timeout);
  while (!predicate()) {
    if (DateTime.now().isAfter(deadline)) {
      fail('$message (timeout ${timeout.inSeconds}s)');
    }
    await Future.delayed(const Duration(milliseconds: 25));
  }
}

void main() {
  group('SyncPlayNotifier handshake', () {
    test('host answers a guest hello with joinAccept and peers are tracked',
        () async {
      final hostEngine = FakeEngine();
      final guestEngine = FakeEngine();
      final hostContainer = ProviderContainer(
        overrides: [
          videoEngineProvider.overrideWith((ref) => hostEngine),
        ],
      );
      final guestContainer = ProviderContainer(
        overrides: [
          videoEngineProvider.overrideWith((ref) => guestEngine),
        ],
      );

      final hostNotifier = hostContainer.read(syncPlayRoomProvider.notifier);
      final hostService = hostContainer.read(syncPlayServiceProvider);
      final guestNotifier = guestContainer.read(syncPlayRoomProvider.notifier);
      final guestService = guestContainer.read(syncPlayServiceProvider);

      addTearDown(
        () async {
          await hostService.leaveRoom();
          await guestService.leaveRoom();
          hostContainer.dispose();
          guestContainer.dispose();
        },
      );

      final roomCode = await hostNotifier.createRoom(username: 'Host');
      expect(roomCode, contains(':'));
      final hostPort = int.parse(roomCode.split(':').last);
      final hostState = hostContainer.read(syncPlayRoomProvider);
      expect(hostState.isInRoom, isTrue);
      expect(hostState.isHost, isTrue);

      final joined = await guestNotifier.joinRoomByAddress(
        host: '127.0.0.1',
        port: hostPort,
        username: 'Guest',
      );
      expect(joined, isTrue);

      // The host must answer the guest's hello with joinAccept, which
      // flips the guest into the room and registers the host as a peer.
      await waitFor(
        () {
          final gState = guestContainer.read(syncPlayRoomProvider);
          return gState.isInRoom && gState.peers.length == 1;
        },
        message: 'guest should be in the room after joinAccept',
      );
      final guestState = guestContainer.read(syncPlayRoomProvider);
      expect(guestState.peers.single.isHost, isTrue);
      expect(guestState.isHost, isFalse);

      // The host must track the guest as a second peer.
      await waitFor(
        () => hostContainer.read(syncPlayRoomProvider).peers.length == 2,
        message: 'host should list the guest as a peer',
      );
    });

    test('host play command drives the guest engine to align and play',
        () async {
      final hostEngine = FakeEngine();
      final guestEngine = FakeEngine();
      final hostContainer = ProviderContainer(
        overrides: [
          videoEngineProvider.overrideWith((ref) => hostEngine),
        ],
      );
      final guestContainer = ProviderContainer(
        overrides: [
          videoEngineProvider.overrideWith((ref) => guestEngine),
        ],
      );

      final hostNotifier = hostContainer.read(syncPlayRoomProvider.notifier);
      final hostService = hostContainer.read(syncPlayServiceProvider);
      final guestNotifier = guestContainer.read(syncPlayRoomProvider.notifier);
      final guestService = guestContainer.read(syncPlayServiceProvider);

      addTearDown(
        () async {
          await hostService.leaveRoom();
          await guestService.leaveRoom();
          hostContainer.dispose();
          guestContainer.dispose();
        },
      );

      final roomCode = await hostNotifier.createRoom(username: 'Host');
      final hostPort = int.parse(roomCode.split(':').last);
      expect(await guestNotifier.joinRoomByAddress(host: '127.0.0.1', port: hostPort, username: 'Guest'), isTrue);

      // Let the guest finish the join handshake first.
      await waitFor(
        () => guestContainer.read(syncPlayRoomProvider).isInRoom &&
            guestContainer.read(syncPlayRoomProvider).peers.length == 1,
        message: 'guest should have joined',
      );

      hostService.sendMessage(
        SyncPlayMessage(
          type: SyncPlayMessageType.play,
          senderId: hostService.localPeerId,
          senderName: 'Host',
          timestamp: DateTime.now().millisecondsSinceEpoch,
          payload: {'positionMs': 5000},
        ),
      );

      // Drift (5000 - 0) exceeds the 250ms threshold, so the guest engine
      // must seek to 5s and then start playing.
      await waitFor(
        () => guestEngine.playCalls > 0,
        message: 'guest engine should have been told to play',
      );
      expect(guestEngine.seekCalls.first, const Duration(seconds: 5));
      expect(guestEngine.pauseCalls, 0);
    });
  });
}
