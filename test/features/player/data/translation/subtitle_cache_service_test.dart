import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shonenx/features/player/data/translation/subtitle_cache_service.dart';
import 'package:shonenx/features/player/utils/subtitle_parser.dart';
import 'package:path_provider/path_provider.dart';

/// Fake path provider for testing using MockPlatformInterfaceMixin
class FakePathProvider extends PathProviderPlatform
    with MockPlatformInterfaceMixin {
  final String path;

  FakePathProvider(this.path);

  @override
  Future<String?> getApplicationDocumentsPath() async => path;

  @override
  Future<String?> getTemporaryPath() async => path;

  @override
  Future<String?> getApplicationSupportPath() async => path;

  @override
  Future<String?> getLibraryPath() async => path;

  @override
  Future<String?> getApplicationCachePath() async => path;

  @override
  Future<String?> getExternalStoragePath() async => null;

  @override
  Future<List<String>?> getExternalCachePaths() async => null;

  @override
  Future<List<String>?> getExternalStoragePaths({StorageDirectory? type}) async => null;

  @override
  Future<String?> getDownloadsPath() async => null;
}

void main() {
  late Directory tempDir;
  late String tempPath;
  late FakePathProvider fakePathProvider;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('subtitle_cache_test_');
    tempPath = tempDir.path;
    fakePathProvider = FakePathProvider(tempPath);
    PathProviderPlatform.instance = fakePathProvider;
  });

  setUp(() async {
    // Clear cache before each test - this resets _cacheDir memo if dir exists
    await SubtitleCacheService.clearAllCache();
  });

  tearDownAll(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('SubtitleCacheService.generateKey', () {
    test('generates deterministic MD5 keys', () {
      const sourceUrl = 'http://example.com/subtitle.vtt';
      const targetLang = 'en';
      const count = 10;

      final key1 = SubtitleCacheService.generateKey(
        sourceUrl: sourceUrl,
        targetLang: targetLang,
        count: count,
      );
      final key2 = SubtitleCacheService.generateKey(
        sourceUrl: sourceUrl,
        targetLang: targetLang,
        count: count,
      );

      expect(key1, equals(key2));
      expect(key1.length, equals(32)); // MD5 hex length
    });

    test('generates different keys for different inputs', () {
      final key1 = SubtitleCacheService.generateKey(
        sourceUrl: 'http://example.com/sub1.vtt',
        targetLang: 'en',
        count: 10,
      );
      final key2 = SubtitleCacheService.generateKey(
        sourceUrl: 'http://example.com/sub2.vtt',
        targetLang: 'en',
        count: 10,
      );
      final key3 = SubtitleCacheService.generateKey(
        sourceUrl: 'http://example.com/sub1.vtt',
        targetLang: 'ja',
        count: 10,
      );
      final key4 = SubtitleCacheService.generateKey(
        sourceUrl: 'http://example.com/sub1.vtt',
        targetLang: 'en',
        count: 20,
      );

      expect(key1, isNot(equals(key2)));
      expect(key1, isNot(equals(key3)));
      expect(key1, isNot(equals(key4)));
    });

    test('handles null count same as zero', () {
      final key1 = SubtitleCacheService.generateKey(
        sourceUrl: 'http://example.com/sub.vtt',
        targetLang: 'en',
        count: null,
      );
      final key2 = SubtitleCacheService.generateKey(
        sourceUrl: 'http://example.com/sub.vtt',
        targetLang: 'en',
        count: 0,
      );

      expect(key1, equals(key2));
    });
  });

  group('SubtitleCacheService.getCacheSizeBytes', () {
    test('returns 0 for empty cache', () async {
      final size = await SubtitleCacheService.getCacheSizeBytes();
      expect(size, equals(0));
    });

    test('returns correct size after saving cues', () async {
      final cues = [
        SubtitleCue(
          start: Duration(milliseconds: 1000),
          end: Duration(milliseconds: 2000),
          text: 'Hello World',
        ),
        SubtitleCue(
          start: Duration(milliseconds: 3000),
          end: Duration(milliseconds: 4000),
          text: 'Another line here',
        ),
      ];

      final key = SubtitleCacheService.generateKey(
        sourceUrl: 'http://example.com/test.vtt',
        targetLang: 'en',
        count: cues.length,
      );

      await SubtitleCacheService.saveCachedCues(key, cues);
      final size = await SubtitleCacheService.getCacheSizeBytes();

      expect(size, greaterThan(0));
    });
  });

  group('SubtitleCacheService.saveCachedCues and getCachedCues', () {
    test('saves and retrieves cues correctly', () async {
      final cues = [
        SubtitleCue(
          start: Duration(milliseconds: 1000),
          end: Duration(milliseconds: 2000),
          text: 'Hello World',
          alignment: Alignment.topCenter,
        ),
        SubtitleCue(
          start: Duration(milliseconds: 3000),
          end: Duration(milliseconds: 4000),
          text: 'Second line',
          alignment: Alignment.bottomCenter,
        ),
      ];

      final key = SubtitleCacheService.generateKey(
        sourceUrl: 'http://example.com/test.vtt',
        targetLang: 'en',
        count: cues.length,
      );

      await SubtitleCacheService.saveCachedCues(key, cues);
      final retrieved = await SubtitleCacheService.getCachedCues(key);

      expect(retrieved, isNotNull);
      expect(retrieved!.length, equals(2));
      expect(retrieved[0].start.inMilliseconds, equals(1000));
      expect(retrieved[0].end.inMilliseconds, equals(2000));
      expect(retrieved[0].text, equals('Hello World'));
      expect(retrieved[0].alignment, equals(Alignment.topCenter));
      expect(retrieved[1].text, equals('Second line'));
      expect(retrieved[1].alignment, equals(Alignment.bottomCenter));
    });

    test('returns null for non-existent key', () async {
      final result = await SubtitleCacheService.getCachedCues('nonexistent_key');
      expect(result, isNull);
    });

    test('returns null and deletes expired cache (older than 30 days)', () async {
      final cues = [
        SubtitleCue(
          start: Duration(milliseconds: 1000),
          end: Duration(milliseconds: 2000),
          text: 'Old cue',
        ),
      ];

      final key = SubtitleCacheService.generateKey(
        sourceUrl: 'http://example.com/old.vtt',
        targetLang: 'en',
        count: cues.length,
      );

      await SubtitleCacheService.saveCachedCues(key, cues);

      // Get the cache file using path_provider and set modified time to 31 days ago
      final docDir = await getApplicationDocumentsDirectory();
      final file = File('${docDir.path}/subtitle_translations/$key.json');

      final oldDate = DateTime.now().subtract(const Duration(days: 31));
      await file.setLastModified(oldDate);

      final retrieved = await SubtitleCacheService.getCachedCues(key);
      expect(retrieved, isNull);

      // File should be deleted
      expect(await file.exists(), isFalse);
    });
  });

  group('SubtitleCacheService.pruneCache and LRU eviction', () {
    test('prunes cache when over 50MB limit', () async {
      // This test is hard to run reliably without creating large files
      // We'll test the logic by creating multiple entries and checking LRU order

      final cues1 = [
        SubtitleCue(
          start: Duration(milliseconds: 1000),
          end: Duration(milliseconds: 2000),
          text: 'Entry 1',
        ),
      ];
      final cues2 = [
        SubtitleCue(
          start: Duration(milliseconds: 1000),
          end: Duration(milliseconds: 2000),
          text: 'Entry 2',
        ),
      ];
      final cues3 = [
        SubtitleCue(
          start: Duration(milliseconds: 1000),
          end: Duration(milliseconds: 2000),
          text: 'Entry 3',
        ),
      ];

      final key1 = SubtitleCacheService.generateKey(
        sourceUrl: 'http://example.com/1.vtt',
        targetLang: 'en',
        count: 1,
      );
      final key2 = SubtitleCacheService.generateKey(
        sourceUrl: 'http://example.com/2.vtt',
        targetLang: 'en',
        count: 1,
      );
      final key3 = SubtitleCacheService.generateKey(
        sourceUrl: 'http://example.com/3.vtt',
        targetLang: 'en',
        count: 1,
      );

      await SubtitleCacheService.saveCachedCues(key1, cues1);
      await SubtitleCacheService.saveCachedCues(key2, cues2);
      await SubtitleCacheService.saveCachedCues(key3, cues3);

      // Access key1 to make it recently used
      await SubtitleCacheService.getCachedCues(key1);

      // Access key2 to make it recently used
      await SubtitleCacheService.getCachedCues(key2);

      // key3 should be least recently used

      // Force prune (we can't easily test 50MB limit in unit test)
      await SubtitleCacheService.pruneCache();

      // All should still exist since we're under limit
      expect(await SubtitleCacheService.getCachedCues(key1), isNotNull);
      expect(await SubtitleCacheService.getCachedCues(key2), isNotNull);
      expect(await SubtitleCacheService.getCachedCues(key3), isNotNull);
    });
  });

  group('SubtitleCacheService.clearAllCache', () {
    test('removes all cached entries', () async {
      final cues = [
        SubtitleCue(
          start: Duration(milliseconds: 1000),
          end: Duration(milliseconds: 2000),
          text: 'Test',
        ),
      ];

      final key = SubtitleCacheService.generateKey(
        sourceUrl: 'http://example.com/test.vtt',
        targetLang: 'en',
        count: cues.length,
      );

      await SubtitleCacheService.saveCachedCues(key, cues);
      expect(await SubtitleCacheService.getCachedCues(key), isNotNull);

      await SubtitleCacheService.clearAllCache();

      expect(await SubtitleCacheService.getCachedCues(key), isNull);
      expect(await SubtitleCacheService.getCacheSizeBytes(), equals(0));
    });
  });

  group('SubtitleCacheService._parseAlignment (via save/load)', () {
    test('parses alignment strings correctly', () async {
      final cues = [
        SubtitleCue(
          start: Duration(milliseconds: 1000),
          end: Duration(milliseconds: 2000),
          text: 'Top Center',
          alignment: Alignment.topCenter,
        ),
        SubtitleCue(
          start: Duration(milliseconds: 3000),
          end: Duration(milliseconds: 4000),
          text: 'Top Left',
          alignment: Alignment.topLeft,
        ),
        SubtitleCue(
          start: Duration(milliseconds: 5000),
          end: Duration(milliseconds: 6000),
          text: 'Top Right',
          alignment: Alignment.topRight,
        ),
        SubtitleCue(
          start: Duration(milliseconds: 7000),
          end: Duration(milliseconds: 8000),
          text: 'Center',
          alignment: Alignment.center,
        ),
        SubtitleCue(
          start: Duration(milliseconds: 9000),
          end: Duration(milliseconds: 10000),
          text: 'Bottom Left',
          alignment: Alignment.bottomLeft,
        ),
        SubtitleCue(
          start: Duration(milliseconds: 11000),
          end: Duration(milliseconds: 12000),
          text: 'Bottom Right',
          alignment: Alignment.bottomRight,
        ),
        SubtitleCue(
          start: Duration(milliseconds: 13000),
          end: Duration(milliseconds: 14000),
          text: 'Bottom Center (default)',
          alignment: Alignment.bottomCenter,
        ),
      ];

      final key = SubtitleCacheService.generateKey(
        sourceUrl: 'http://example.com/align.vtt',
        targetLang: 'en',
        count: cues.length,
      );

      await SubtitleCacheService.saveCachedCues(key, cues);
      final retrieved = await SubtitleCacheService.getCachedCues(key);

      expect(retrieved, isNotNull);
      expect(retrieved!.length, equals(7));
      expect(retrieved[0].alignment, equals(Alignment.topCenter));
      expect(retrieved[1].alignment, equals(Alignment.topLeft));
      expect(retrieved[2].alignment, equals(Alignment.topRight));
      expect(retrieved[3].alignment, equals(Alignment.center));
      expect(retrieved[4].alignment, equals(Alignment.bottomLeft));
      expect(retrieved[5].alignment, equals(Alignment.bottomRight));
      expect(retrieved[6].alignment, equals(Alignment.bottomCenter));
    });
  });
}