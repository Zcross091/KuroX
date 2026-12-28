import 'dart:math';

import 'package:shonenx/features/history/domain/models/watch_history_entry.dart';
import 'package:shonenx/features/library/domain/models/library_entry.dart';
import 'package:shonenx/features/recommendations/domain/models/liked_anime.dart';
import 'package:shonenx/features/recommendations/domain/models/media_identity.dart';
import 'package:shonenx/features/recommendations/domain/models/user_taste_profile.dart';
import 'package:shonenx/shared/models/unified_media.dart';

/// Loads full metadata for a library/history/seed item that is missing the
/// fields the engine scores (genres, tags, studios, recommendations).
typedef MediaDetailsEnricher = Future<UnifiedMedia?> Function(
  UnifiedMedia media,
);

class _PendingSignal {
  final UnifiedMedia media;
  final double weight;
  final bool isSeed;
  final bool exclude;

  const _PendingSignal({
    required this.media,
    required this.weight,
    this.isSeed = false,
    this.exclude = false,
  });
}

/// Pure, testable taste-profile builder.
///
/// Signals:
///   1. Explicit likes          → +4.0 / genre, +2.0 / tag, +3.0 / studio
///   2. Local library statuses  → completed +3.5, watching +2.5, planning +2.0, dropped −4.0
///   3. Cloud tracker library   → same weights (AniList/MAL/Kitsu primary users)
///   4. Watch history           → binge +2.5, high engagement +3.0, quick drop −3.0
///
/// Entries that do not carry genres/studios (legacy local rows, playback rows)
/// are enriched through [enrich] on a bounded budget. Enrichment is optional and
/// fault tolerant: a failure simply leaves the original signal in place.
class TasteProfileBuilder {
  const TasteProfileBuilder();

  static const double likedGenreWeight = 4.0;
  static const double completedGenreWeight = 3.5;
  static const double watchingGenreWeight = 2.5;
  static const double planningGenreWeight = 2.0;
  static const double droppedGenreWeight = -4.0;
  static const double bingeGenreWeight = 2.5;
  static const double highEngagementGenreWeight = 3.0;
  static const double quickDropGenreWeight = -3.0;

  Future<UserTasteProfile> build({
    Iterable<LikedAnime> liked = const [],
    List<LibraryEntry> library = const [],
    List<LibraryEntry> cloudLibrary = const [],
    List<WatchHistoryEntry> watchHistory = const [],
    MediaDetailsEnricher? enrich,
    int maxEnrichments = 12,
  }) async {
    final genreAffinities = <String, double>{};
    final tagAffinities = <String, double>{};
    final studioAffinities = <String, double>{};
    final seedAnime = <UnifiedMedia>[];
    final seedKeys = <String>{};
    final excludedIds = <String>{};
    final excludedTitles = <String>{};

    int likedCount = 0;
    int completedCount = 0;
    int watchingCount = 0;
    int planningCount = 0;
    int droppedCount = 0;
    int bingeWatchedCount = 0;
    int quickDroppedCount = 0;
    double totalWatchedMinutes = 0.0;

    void addSeed(UnifiedMedia media) {
      if (media.id.isEmpty) return;
      final keys = MediaIdentity.keys(media);
      if (keys.any(seedKeys.contains)) return;
      seedKeys.addAll(keys);
      seedAnime.add(media);
    }

    void exclude(UnifiedMedia media) {
      excludedIds.addAll(MediaIdentity.keys(media));
    }

    void excludeLiked(LikedAnime liked, UnifiedMedia media) {
      exclude(media);
      if (liked.isLegacyUnscoped) {
        final title = MediaIdentity.normalizeTitle(liked.title);
        if (title.isNotEmpty) excludedTitles.add(title);
      }
    }

    void apply(UnifiedMedia media, double weight, {bool isSeed = false}) {
      for (final genre in media.genres ?? const <String>[]) {
        final name = genre.trim();
        if (name.isEmpty) continue;
        genreAffinities[name] = (genreAffinities[name] ?? 0.0) + weight;
      }
      for (final tag in media.tags ?? const <MediaTag>[]) {
        final name = tag.name.trim();
        if (name.isEmpty) continue;
        // Tags are half as strong as genres.
        tagAffinities[name] = (tagAffinities[name] ?? 0.0) + (weight * 0.5);
      }
      if (weight > 0) {
        for (final studio in media.studios ?? const <String>[]) {
          final name = studio.trim();
          if (name.isEmpty) continue;
          studioAffinities[name] =
              (studioAffinities[name] ?? 0.0) + min(weight, 3.0);
        }
      }
      if (isSeed) addSeed(media);
    }

    // ── Signal 1: explicit likes ────────────────────────────────────────
    for (final item in liked) {
      likedCount++;
      final media = item.toUnifiedMedia();
      excludeLiked(item, media);
      apply(media, likedGenreWeight, isSeed: true);
    }

    final pending = <_PendingSignal>[];
    final seenLibrary = <String>{};

    void addLibrarySignals(List<LibraryEntry> entries) {
      for (final entry in entries) {
        if (entry.providerId.isEmpty) continue;
        final key = '${entry.type ?? ''}:${entry.providerId}';
        if (!seenLibrary.add(key)) continue;

        final status = entry.status?.toLowerCase() ?? '';
        double weight;
        bool isSeed = false;
        bool isExcluded = false;
        switch (status) {
          case 'completed':
            completedCount++;
            weight = completedGenreWeight;
            isSeed = true;
            isExcluded = true;
            break;
          case 'watching':
            watchingCount++;
            weight = watchingGenreWeight;
            break;
          case 'planning':
            planningCount++;
            weight = planningGenreWeight;
            break;
          case 'dropped':
            droppedCount++;
            weight = droppedGenreWeight;
            isExcluded = true;
            break;
          default:
            continue;
        }

        final media = entry.toUnifiedMedia();
        if (isExcluded) exclude(media);
        pending.add(
          _PendingSignal(
            media: media,
            weight: weight,
            isSeed: isSeed,
            exclude: isExcluded,
          ),
        );
      }
    }

    addLibrarySignals(library);
    addLibrarySignals(cloudLibrary);

    // ── Signal 3: implicit watch history ────────────────────────────────
    final watchByAnime = <String, List<WatchHistoryEntry>>{};
    for (final entry in watchHistory) {
      if (entry.animeId.isEmpty) continue;
      watchByAnime.putIfAbsent(entry.animeId, () => []).add(entry);
    }

    for (final group in watchByAnime.entries) {
      final episodes = List<WatchHistoryEntry>.from(group.value)
        ..sort((a, b) => a.lastUpdated.compareTo(b.lastUpdated));
      if (episodes.isEmpty) continue;

      // The oldest entry may not have totalEpisodes; use the first non-null
      // value across the whole group instead of only the oldest row.
      int totalEpisodes = 0;
      for (final episode in episodes) {
        final total = episode.totalEpisodes;
        if (total != null && total > 0) {
          totalEpisodes = total;
          break;
        }
      }

      double animeMinutes = 0.0;
      int fullyWatchedEpisodes = 0;
      for (final episode in episodes) {
        final minutes = episode.positionInMilliseconds / 60000.0;
        animeMinutes += minutes;
        totalWatchedMinutes += minutes;
        if (episode.durationInMilliseconds > 0 &&
            episode.positionInMilliseconds / episode.durationInMilliseconds >=
                0.80) {
          fullyWatchedEpisodes++;
        }
      }

      // Binge: 5+ episodes inside any 48-hour window.
      bool isBinge = false;
      if (episodes.length >= 5) {
        for (int i = 0; i <= episodes.length - 5; i++) {
          final span = episodes[i + 4].lastUpdated.difference(
            episodes[i].lastUpdated,
          );
          if (span.inHours <= 48) {
            isBinge = true;
            break;
          }
        }
      }

      final isHighEngagement =
          totalEpisodes > 0 &&
          fullyWatchedEpisodes / totalEpisodes >= 0.6;

      // Quick drop: a single barely-started episode on a multi-episode show.
      final isQuickDrop =
          episodes.length <= 1 &&
          animeMinutes < 5.0 &&
          totalEpisodes > 1 &&
          fullyWatchedEpisodes == 0;

      if (!isBinge && !isHighEngagement && !isQuickDrop) continue;

      final meta = episodes.last; // most recent row has the freshest artwork
      final media = UnifiedMedia(
        id: group.key,
        type: MediaType.ANIME,
        providerId: meta.providerId ?? group.key,
        externalIds: meta.externalIds,
        title: MediaTitle(
          english: meta.animeTitle,
          romaji: meta.animeTitle,
        ),
        cover: meta.cover,
        banner: meta.banner,
        episodes: totalEpisodes > 0 ? totalEpisodes : meta.totalEpisodes,
      );

      double weight;
      bool isSeed = false;
      bool isExcluded = false;
      if (isHighEngagement) {
        weight = highEngagementGenreWeight;
        isSeed = true;
        isExcluded = true;
      } else if (isBinge) {
        bingeWatchedCount++;
        weight = bingeGenreWeight;
        isSeed = true;
      } else {
        quickDroppedCount++;
        weight = quickDropGenreWeight;
        isExcluded = true;
      }

      if (isExcluded) exclude(media);
      pending.add(
        _PendingSignal(
          media: media,
          weight: weight,
          isSeed: isSeed,
          exclude: isExcluded,
        ),
      );
    }

    // ── Bounded enrichment for signals without genres/studios ──────────
    var budget = max(0, maxEnrichments);
    for (final signal in pending) {
      UnifiedMedia media = signal.media;
      final needsEnrichment =
          (media.genres?.isEmpty ?? true) || (media.studios?.isEmpty ?? true);
      if (enrich != null && needsEnrichment && budget > 0) {
        budget--;
        try {
          final details = await enrich(media);
          if (details != null) {
            media = media.merge(details);
            if (signal.exclude) exclude(media);
          }
        } catch (_) {
          // Fault tolerant: keep the original signal.
        }
      }
      apply(media, signal.weight, isSeed: signal.isSeed);
    }

    return UserTasteProfile(
      genreAffinities: genreAffinities,
      tagAffinities: tagAffinities,
      studioAffinities: studioAffinities,
      seedAnime: seedAnime,
      excludedIds: excludedIds,
      excludedTitles: excludedTitles,
      likedCount: likedCount,
      completedCount: completedCount,
      watchingCount: watchingCount,
      planningCount: planningCount,
      droppedCount: droppedCount,
      bingeWatchedCount: bingeWatchedCount,
      quickDroppedCount: quickDroppedCount,
      totalWatchedMinutes: totalWatchedMinutes,
    );
  }
}
