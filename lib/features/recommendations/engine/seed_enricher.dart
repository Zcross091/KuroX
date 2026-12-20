import 'package:shonenx/features/recommendations/data/media_enrichment_cache.dart';
import 'package:shonenx/shared/models/unified_media.dart';

/// Adds recommendation edges (and any other missing metadata) to seed media
/// that were persisted without them, e.g. likes created from a card rather
/// than the details screen.
///
/// Bounded, sequential and fault tolerant: a failed lookup keeps the original
/// seed so the rest of the feed still works.
class SeedEnricher {
  const SeedEnricher(this._cache, {this.maxSeeds = 12});

  final MediaEnrichmentCache _cache;
  final int maxSeeds;

  Future<List<UnifiedMedia>> enrich(List<UnifiedMedia> seeds) async {
    final result = <UnifiedMedia>[];
    var attempts = 0;

    for (final seed in seeds) {
      final hasRecommendations =
          seed.recommendations != null && seed.recommendations!.isNotEmpty;
      if (hasRecommendations) {
        result.add(seed);
        continue;
      }

      if (attempts >= maxSeeds) {
        result.add(seed);
        continue;
      }

      attempts++;
      final details = await _cache.get(seed);
      result.add(details == null ? seed : seed.merge(details));
    }

    return result;
  }
}
