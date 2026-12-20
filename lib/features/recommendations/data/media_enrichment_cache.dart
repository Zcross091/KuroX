import 'package:shonenx/shared/models/unified_media.dart';

/// Loads full details for a media item. Injected so the cache can be tested
/// without a real tracker.
typedef MediaDetailsLoader =
    Future<UnifiedMedia> Function(String providerId, MediaType type);

/// Small in-memory cache for details lookups used by the recommendation
/// engine. Prevents repeated network calls when the profile and the feed both
/// enrich the same seed, and keeps failures cached so a dead provider cannot
/// stall every rebuild.
class MediaEnrichmentCache {
  MediaEnrichmentCache(this._loader, {this.maxEntries = 200});

  final MediaDetailsLoader _loader;
  final int maxEntries;

  final Map<String, UnifiedMedia?> _cache = {};
  final Map<String, Future<UnifiedMedia?>> _inFlight = {};

  String _key(UnifiedMedia media) {
    final id = (media.providerId?.trim().isNotEmpty ?? false)
        ? media.providerId!.trim()
        : media.id.trim();
    return '${media.type.name}:$id';
  }

  static bool _looksLikeTrackerId(String id) => int.tryParse(id) != null;

  Future<UnifiedMedia?> get(
    UnifiedMedia media, {
    Duration timeout = const Duration(seconds: 4),
  }) {
    final key = _key(media);
    if (_cache.containsKey(key)) {
      return Future.value(_cache[key]);
    }
    final existing = _inFlight[key];
    if (existing != null) return existing;

    final id = key.substring(key.indexOf(':') + 1);
    if (id.isEmpty || !_looksLikeTrackerId(id)) {
      _cache[key] = null;
      return Future.value(null);
    }

    final future = _load(id, media.type, timeout, key);
    _inFlight[key] = future;
    return future;
  }

  Future<UnifiedMedia?> _load(
    String id,
    MediaType type,
    Duration timeout,
    String key,
  ) async {
    UnifiedMedia? result;
    try {
      result = await _loader(id, type).timeout(timeout);
    } catch (_) {
      result = null;
    }
    _cache[key] = result;
    _inFlight.remove(key);
    _evictIfNeeded();
    return result;
  }

  void _evictIfNeeded() {
    if (_cache.length <= maxEntries) return;
    final overflow = _cache.length - maxEntries;
    final keys = _cache.keys.take(overflow).toList();
    for (final key in keys) {
      _cache.remove(key);
    }
  }

  void clear() {
    _cache.clear();
    _inFlight.clear();
  }
}
