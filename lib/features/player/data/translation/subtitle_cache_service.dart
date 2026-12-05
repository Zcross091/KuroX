import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shonenx/core/utils/app_logger.dart';
import 'package:shonenx/features/player/utils/subtitle_parser.dart';

class SubtitleCacheService {
  static final _log = AppLogger.scope('SubtitleCacheService');
  static Directory? _cacheDir;

  /// Time-to-live for cached entries (30 days).
  static const Duration _cacheTtl = Duration(days: 30);

  /// Maximum cache directory size (50 MB).
  static const int _maxCacheSizeBytes = 50 * 1024 * 1024;

  static Future<Directory> _getCacheDirectory() async {
    if (_cacheDir != null) return _cacheDir!;
    final docDir = await getApplicationDocumentsDirectory();
    final dir = Directory('${docDir.path}/subtitle_translations');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    _cacheDir = dir;
    return dir;
  }

  static String generateKey({
    required String sourceUrl,
    required String targetLang,
    int? count,
  }) {
    final raw = '$sourceUrl|$targetLang|${count ?? 0}';
    return md5.convert(utf8.encode(raw)).toString();
  }

  static Future<List<SubtitleCue>?> getCachedCues(String cacheKey) async {
    try {
      final dir = await _getCacheDirectory();
      final file = File('${dir.path}/$cacheKey.json');
      if (!await file.exists()) return null;

      // Check TTL: if file is older than 30 days, delete it and return null
      final stat = await file.stat();
      final age = DateTime.now().difference(stat.modified);
      if (age > _cacheTtl) {
        _log.d('Cache entry $cacheKey expired (age: ${age.inDays} days), removing');
        await file.delete();
        return null;
      }

      final jsonStr = await file.readAsString();
      final dynamic list = jsonDecode(jsonStr);
      if (list is! List) return null;

      final cues = <SubtitleCue>[];
      for (final item in list) {
        if (item is Map) {
          cues.add(
            SubtitleCue(
              start: Duration(milliseconds: item['start'] ?? 0),
              end: Duration(milliseconds: item['end'] ?? 0),
              text: item['text'] ?? '',
              alignment: _parseAlignment(item['alignment']),
            ),
          );
        }
      }
      // Update access time for LRU
      await file.setLastAccessed(DateTime.now());
      _log.d('Loaded ${cues.length} cached translated cues for $cacheKey');
      return cues;
    } catch (e) {
      _log.w('Failed to read cached subtitle translation: $e');
      return null;
    }
  }

  static Future<void> saveCachedCues(
    String cacheKey,
    List<SubtitleCue> cues,
  ) async {
    try {
      final dir = await _getCacheDirectory();
      final file = File('${dir.path}/$cacheKey.json');

      final list = cues.map((cue) {
        return {
          'start': cue.start.inMilliseconds,
          'end': cue.end.inMilliseconds,
          'text': cue.text,
          'alignment': cue.alignment.toString(),
        };
      }).toList();

      await file.writeAsString(jsonEncode(list), flush: true);
      // Set access time for LRU tracking
      await file.setLastAccessed(DateTime.now());
      _log.d('Saved ${cues.length} translated cues to cache ($cacheKey)');

      // Prune if over size limit
      await _pruneIfNeeded(dir);
    } catch (e) {
      _log.w('Failed to save subtitle translation to cache: $e');
    }
  }

  static Future<void> clearAllCache() async {
    try {
      final dir = await _getCacheDirectory();
      if (await dir.exists()) {
        await dir.delete(recursive: true);
        _cacheDir = null;
      }
    } catch (e) {
      _log.e('Failed to clear subtitle cache: $e');
    }
  }

  static Future<int> getCacheSizeBytes() async {
    try {
      final dir = await _getCacheDirectory();
      if (!await dir.exists()) return 0;
      int size = 0;
      await for (final entity in dir.list(recursive: true, followLinks: false)) {
        if (entity is File) {
          size += await entity.length();
        }
      }
      return size;
    } catch (_) {
      return 0;
    }
  }

  /// Prunes the cache directory if it exceeds the maximum size limit (50 MB).
  /// Uses LRU eviction based on last access time.
  static Future<void> pruneCache() async {
    try {
      final dir = await _getCacheDirectory();
      await _pruneIfNeeded(dir, force: true);
    } catch (e) {
      _log.e('Failed to prune subtitle cache: $e');
    }
  }

  static Future<void> _pruneIfNeeded(Directory dir, {bool force = false}) async {
    final currentSize = await getCacheSizeBytes();
    if (!force && currentSize <= _maxCacheSizeBytes) return;

    _log.d('Cache size ($currentSize bytes) exceeds limit, pruning...');

    final files = <FileSystemEntity>[];
    await for (final entity in dir.list(recursive: true, followLinks: false)) {
      if (entity is File) {
        files.add(entity);
      }
    }

    if (files.isEmpty) return;

    // Sort by last access time (oldest first for LRU)
    final sortedFiles = files
        .map((f) => f as File)
        .where((f) => f.existsSync())
        .toList()
      ..sort((a, b) {
        final aStat = a.statSync();
        final bStat = b.statSync();
        // Use last access time if available, fallback to modified
        final aTime = aStat.accessed;
        final bTime = bStat.accessed;
        return aTime.compareTo(bTime);
      });

    int freed = 0;
    for (final file in sortedFiles) {
      if (currentSize - freed <= _maxCacheSizeBytes) break;
      final size = await file.length();
      try {
        await file.delete();
        freed += size;
        _log.d('Pruned cache file: ${file.path} ($size bytes)');
      } catch (_) {}
    }
    _log.d('Cache pruned, freed $freed bytes, new size: ${currentSize - freed} bytes');
  }

  static Alignment _parseAlignment(String? raw) {
    if (raw == null) return Alignment.bottomCenter;
    if (raw.contains('topCenter')) return Alignment.topCenter;
    if (raw.contains('topLeft')) return Alignment.topLeft;
    if (raw.contains('topRight')) return Alignment.topRight;
    if (raw.contains('center')) return Alignment.center;
    if (raw.contains('bottomLeft')) return Alignment.bottomLeft;
    if (raw.contains('bottomRight')) return Alignment.bottomRight;
    return Alignment.bottomCenter;
  }
}

