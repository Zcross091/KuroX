import 'package:flutter_test/flutter_test.dart';
import 'package:shonenx/features/player/syncplay/domain/models/syncplay_message.dart';
import 'package:shonenx/features/player/syncplay/services/syncplay_service.dart';

/// Waits until [predicate] is true or throws on timeout.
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
  group('SyncPlayMessage serialization', () {
    test('round-trips through JSON', () {
      const msg = SyncPlayMessage(
        type: SyncPlayMessageType.seek,
        senderId: 'peer_1',
        senderName: 'Host',
        timestamp: 1234567890,
        payload: {'positionMs': 42000},
      );

      final decoded = SyncPlayMessage.fromJson(msg.toJson());

      expect(decoded.type, SyncPlayMessageType.seek);
      expect(decoded.senderId, 'peer_1');
      expect(decoded.senderName, 'Host');
      expect(decoded.timestamp, 1234567890);
      expect(decoded.payload['positionMs'], 42000);
    });

    test('falls back to ping for unknown message types', () {
      final msg = SyncPlayMessage.fromMap({
        'type': 'someFutureMessageType',
        'senderId': 'peer_2',
      });

      expect(msg.type, SyncPlayMessageType.ping);
      expect(msg.senderName, 'Anonymous');
      expect(msg.timestamp, 0);
    });

    test('all enum values survive a round-trip', () {
      for (final type in SyncPlayMessageType.values) {
        final msg = SyncPlayMessage(
          type: type,
          senderId: 'p',
          senderName: 'n',
          timestamp: 1,
        );
        expect(
          SyncPlayMessage.fromJson(msg.toJson()).type,
          type,
          reason: 'type $type should round-trip',
        );
      }
    });
  });

  group('SyncPlay host/client protocol (live TCP)', () {
    late SyncPlayService host;
    late SyncPlayService guest;
    final hostMessages = <SyncPlayMessage>[];
    final guestMessages = <SyncPlayMessage>[];
    final guestReactions = <SyncReaction>[];

    setUp(() {
      host = SyncPlayService();
      guest = SyncPlayService();
      host.onMessage.listen(hostMessages.add);
      guest.onMessage.listen(guestMessages.add);
      guest.onReaction.listen(guestReactions.add);
    });

    tearDown(() {
      host.dispose();
      guest.dispose();
    });

    test('host binds a room and guest completes the join handshake',
        () async {
      final port = await host.hostRoom(username: 'Host');
      expect(host.isHosting, isTrue);
      expect(host.isConnected, isTrue);

      final joined = await guest.joinRoom(
        host: '127.0.0.1',
        port: port,
        username: 'Guest',
      );
      expect(joined, isTrue);
      expect(guest.isConnected, isTrue);

      // Service-layer contract: the host's onMessage stream surfaces the
      // guest's HELLO handshake. The joinAccept reply is produced by the
      // provider layer (SyncPlayNotifier) — covered in
      // syncplay_provider_test.dart.
      await waitFor(
        () => hostMessages.any((m) => m.type == SyncPlayMessageType.hello),
        message: 'host should see guest hello',
      );
      final hello = hostMessages
          .firstWhere((m) => m.type == SyncPlayMessageType.hello);
      expect(hello.senderName, 'Guest');
      expect(hello.senderId, guest.localPeerId);
      expect(guest.isConnected, isTrue);
    });

    test('host play/pause/seek commands reach the guest', () async {
      final port = await host.hostRoom(username: 'Host');
      await guest.joinRoom(host: '127.0.0.1', port: port, username: 'Guest');

      host.sendMessage(
        SyncPlayMessage(
          type: SyncPlayMessageType.play,
          senderId: host.localPeerId,
          senderName: host.localUsername,
          timestamp: DateTime.now().millisecondsSinceEpoch,
          payload: {'positionMs': 15000},
        ),
      );
      await waitFor(
        () => guestMessages.any((m) => m.type == SyncPlayMessageType.play),
        message: 'guest should receive play',
      );

      host.sendMessage(
        SyncPlayMessage(
          type: SyncPlayMessageType.pause,
          senderId: host.localPeerId,
          senderName: host.localUsername,
          timestamp: DateTime.now().millisecondsSinceEpoch,
          payload: {'positionMs': 15000},
        ),
      );
      await waitFor(
        () => guestMessages.any((m) => m.type == SyncPlayMessageType.pause),
        message: 'guest should receive pause',
      );

      host.sendMessage(
        SyncPlayMessage(
          type: SyncPlayMessageType.seek,
          senderId: host.localPeerId,
          senderName: host.localUsername,
          timestamp: DateTime.now().millisecondsSinceEpoch,
          payload: {'positionMs': 90000},
        ),
      );
      await waitFor(
        () => guestMessages.any((m) => m.type == SyncPlayMessageType.seek),
        message: 'guest should receive seek',
      );
      expect(
        guestMessages
            .firstWhere((m) => m.type == SyncPlayMessageType.seek)
            .payload['positionMs'],
        90000,
      );

      await guest.leaveRoom();
      await host.leaveRoom();
    });

    test('guest reactions stream to the host', () async {
      final port = await host.hostRoom(username: 'Host');
      await guest.joinRoom(host: '127.0.0.1', port: port, username: 'Guest');

      guest.sendReaction('🔥');
      final r =
          await host.onReaction.first.timeout(const Duration(seconds: 5));
      expect(r.emoji, '🔥');
      expect(r.senderName, 'Guest');
      // The sender also sees its own reaction locally.
      expect(
        guestReactions.any((r) => r.emoji == '🔥' && r.senderName == 'Guest'),
        isTrue,
      );

      await guest.leaveRoom();
      await host.leaveRoom();
    });

    test('guest command messages are forwarded to the host', () async {
      final port = await host.hostRoom(username: 'Host');
      await guest.joinRoom(host: '127.0.0.1', port: port, username: 'Guest');

      guest.sendMessage(
        SyncPlayMessage(
          type: SyncPlayMessageType.seek,
          senderId: guest.localPeerId,
          senderName: guest.localUsername,
          timestamp: DateTime.now().millisecondsSinceEpoch,
          payload: {'positionMs': 30000},
        ),
      );
      await waitFor(
        () => hostMessages.any((m) =>
            m.type == SyncPlayMessageType.seek &&
            m.senderId == guest.localPeerId),
        message: 'host should see forwarded guest seek',
      );

      await guest.leaveRoom();
      await host.leaveRoom();
    });

    test('leaveRoom tears down the connection', () async {
      final port = await host.hostRoom(username: 'Host');
      await guest.joinRoom(host: '127.0.0.1', port: port, username: 'Guest');

      await guest.leaveRoom();
      expect(guest.isConnected, isFalse);
      await host.leaveRoom();
      expect(host.isHosting, isFalse);
      expect(host.isConnected, isFalse);
    });

    test('joining a dead host fails gracefully', () async {
      // Port 1 is reserved and closed on virtually every OS; the socket
      // connect must time out and the service must report false instead of
      // throwing.
      final failed = await guest
          .joinRoom(host: '127.0.0.1', port: 1, username: 'X')
          .timeout(const Duration(seconds: 10));
      expect(failed, isFalse);
      expect(guest.isConnected, isFalse);
    });
  });

  group('SyncPlayService multi-guest relay', () {
    test('host commands reach every guest and host sees every hello',
        () async {
      final host = SyncPlayService();
      final port = await host.hostRoom(username: 'Host');

      final g1 = SyncPlayService();
      final g2 = SyncPlayService();
      final g1Messages = <SyncPlayMessage>[];
      final g2Messages = <SyncPlayMessage>[];
      final hostHellos = <String>{};
      g1.onMessage.listen(g1Messages.add);
      g2.onMessage.listen(g2Messages.add);
      host.onMessage.listen((m) {
        if (m.type == SyncPlayMessageType.hello) hostHellos.add(m.senderId);
      });

      expect(await g1.joinRoom(host: '127.0.0.1', port: port), isTrue);
      expect(await g2.joinRoom(host: '127.0.0.1', port: port), isTrue);
      await waitFor(
        () => hostHellos.length >= 2,
        message: 'host should see both guest hellos',
      );

      host.sendMessage(
        SyncPlayMessage(
          type: SyncPlayMessageType.play,
          senderId: host.localPeerId,
          senderName: host.localUsername,
          timestamp: DateTime.now().millisecondsSinceEpoch,
          payload: {'positionMs': 1000},
        ),
      );
      await waitFor(
        () =>
            g1Messages.any((m) => m.type == SyncPlayMessageType.play) &&
            g2Messages.any((m) => m.type == SyncPlayMessageType.play),
        message: 'both guests should receive host play command',
      );

      await g1.leaveRoom();
      await g2.leaveRoom();
      await host.leaveRoom();
      g1.dispose();
      g2.dispose();
      host.dispose();
    });
  });
}
