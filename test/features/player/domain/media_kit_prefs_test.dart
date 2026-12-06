import 'package:flutter_test/flutter_test.dart';
import 'package:shonenx/features/player/domain/media_kit_prefs.dart';

void main() {
  group('MediaKitPrefs', () {
    test('default maxBuffer is 60s and preciseSeek is false', () {
      const prefs = MediaKitPrefs();
      expect(prefs.maxBuffer, equals(const Duration(seconds: 60)));
      expect(prefs.preciseSeek, isFalse);
    });

    test('copyWith updates preciseSeek and preserves other fields', () {
      const prefs = MediaKitPrefs();
      final updated = prefs.copyWith(preciseSeek: true);

      expect(updated.preciseSeek, isTrue);
      expect(updated.maxBuffer, equals(prefs.maxBuffer));
      expect(updated.hwdec, equals(prefs.hwdec));
    });

    test('== includes preciseSeek', () {
      const prefs = MediaKitPrefs();
      expect(prefs, equals(prefs.copyWith()));
      expect(prefs.copyWith(preciseSeek: true), isNot(equals(prefs)));
    });

    test('hashCode differs when preciseSeek differs', () {
      const prefs = MediaKitPrefs();
      expect(prefs.hashCode, isNot(equals(prefs.copyWith(preciseSeek: true).hashCode)));
    });

    test('fromMap/toMap round-trips preciseSeek', () {
      const prefs = MediaKitPrefs();
      final restored = MediaKitPrefs.fromMap(prefs.toMap());
      expect(restored, equals(prefs));
    });

    test('fromMap defaults preciseSeek to false for legacy saved data', () {
      final legacy = MediaKitPrefs.fromMap({});
      expect(legacy.preciseSeek, isFalse);
      expect(legacy.maxBuffer, equals(const Duration(seconds: 60)));

      final explicit = MediaKitPrefs.fromMap(const {
        'preciseSeek': true,
        'maxBufferMs': 180000,
      });
      expect(explicit.preciseSeek, isTrue);
      expect(explicit.maxBuffer, equals(const Duration(seconds: 180)));
    });

    test('toJson/fromJson round-trip preserves fields', () {
      const prefs = MediaKitPrefs(preciseSeek: true);
      final restored = MediaKitPrefs.fromJson(prefs.toJson());
      expect(restored, equals(prefs));
      expect(restored.preciseSeek, isTrue);
    });
  });
}
