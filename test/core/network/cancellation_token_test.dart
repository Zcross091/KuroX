import 'package:flutter_test/flutter_test.dart';
import 'package:shonenx/core/network/cancellation_token.dart';

void main() {
  group('CancellationToken', () {
    test('is initially not cancelled', () {
      final token = CancellationToken();
      expect(token.isCancelled, isFalse);
      expect(token.reason, isNull);
    });

    test('cancel() marks as cancelled with reason', () {
      final token = CancellationToken();
      token.cancel('User requested cancellation');
      expect(token.isCancelled, isTrue);
      expect(token.reason, equals('User requested cancellation'));
    });

    test('cancel() without reason marks as cancelled with null reason', () {
      final token = CancellationToken();
      token.cancel();
      expect(token.isCancelled, isTrue);
      expect(token.reason, isNull);
    });

    test('throwIfCancelled() throws CancelledException when cancelled', () {
      final token = CancellationToken();
      token.cancel('Test reason');
      expect(() => token.throwIfCancelled(), throwsA(isA<CancelledException>()));
    });

    test('throwIfCancelled() does not throw when not cancelled', () {
      final token = CancellationToken();
      expect(() => token.throwIfCancelled(), returnsNormally);
    });

    test('onCancel() invokes callback immediately if already cancelled', () {
      final token = CancellationToken();
      token.cancel('Already cancelled');
      var invoked = false;
      String? capturedReason;
      token.onCancel(() {
        invoked = true;
        capturedReason = token.reason;
      });
      expect(invoked, isTrue);
      expect(capturedReason, equals('Already cancelled'));
    });

    test('onCancel() registers callback for future cancellation', () {
      final token = CancellationToken();
      var invoked = false;
      String? capturedReason;
      token.onCancel(() {
        invoked = true;
        capturedReason = token.reason;
      });
      expect(invoked, isFalse);

      token.cancel('Future cancellation');
      expect(invoked, isTrue);
      expect(capturedReason, equals('Future cancellation'));
    });

    test('multiple onCancel() callbacks all invoked', () {
      final token = CancellationToken();
      var count = 0;
      token.onCancel(() => count++);
      token.onCancel(() => count++);
      token.onCancel(() => count++);

      token.cancel('Multi');
      expect(count, equals(3));
    });

    test('CancelledException contains reason', () {
      final token = CancellationToken();
      token.cancel('Specific reason');
      try {
        token.throwIfCancelled();
        fail('Expected CancelledException');
      } on CancelledException catch (e) {
        expect(e.message, equals('Specific reason'));
        expect(e.toString(), contains('Specific reason'));
      }
    });

    test('cancel() is idempotent - second call does not change reason', () {
      final token = CancellationToken();
      token.cancel('First reason');
      token.cancel('Second reason');
      expect(token.reason, equals('First reason'));
    });

    test('onCancel() after second cancel() still gets first reason', () {
      final token = CancellationToken();
      token.cancel('First reason');
      String? capturedReason;
      token.onCancel(() => capturedReason = token.reason);
      expect(capturedReason, equals('First reason'));
    });
  });
}