import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:isar_community/isar.dart';
import 'package:shonenx/core/utils/swallowed_error.dart';
import 'package:shonenx/features/discovery/providers/discovery_feed_provider.dart';
import 'package:shonenx/features/history/domain/models/watch_history_entry.dart';
import 'package:shonenx/features/library/domain/models/library_entry.dart';
import 'package:shonenx/features/recommendations/data/liked_anime_repository.dart';
import 'package:shonenx/features/recommendations/data/media_enrichment_cache.dart';
import 'package:shonenx/features/recommendations/domain/models/liked_anime.dart';
import 'package:shonenx/features/recommendations/domain/models/media_identity.dart';
import 'package:shonenx/features/recommendations/domain/models/recommendation_strings.dart';
import 'package:shonenx/features/recommendations/domain/models/recommended_anime.dart';
import 'package:shonenx/features/recommendations/domain/models/user_taste_profile.dart';
import 'package:shonenx/features/recommendations/engine/recommendation_engine.dart';
import 'package:shonenx/features/recommendations/engine/seed_enricher.dart';
import 'package:shonenx/features/recommendations/engine/taste_profile_builder.dart';
import 'package:shonenx/features/recommendations/providers/recommendation_revision_provider.dart';
import 'package:shonenx/features/tracking/domain/models/tracked_status.dart';
import 'package:shonenx/features/tracking/domain/models/tracker_category.dart';
import 'package:shonenx/features/tracking/domain/models/tracker_type.dart';
import 'package:shonenx/features/tracking/providers/tracker_registry.dart';
import 'package:shonenx/features/tracking/providers/tracking_prefs_provider.dart';
import 'package:shonenx/shared/models/unified_media.dart';
import 'package:shonenx/shared/providers/content_prefs_provider.dart';
import 'package:shonenx/shared/providers/database_provider.dart';
import 'package:shonenx/shared/providers/storage_provider.dart';
import 'package:shonenx/source_engine/source_engine_provider.dart';

// ─────────────────────────────────────────────────────────────────────────────
//  Liked Anime Repository & Notifier (Explicit User Likes)
// ─────────────────────────────────────────────────────────────────────────────

final likedAnimeRepositoryProvider = Provider<LikedAnimeRepository>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return LikedAnimeRepository(prefs);
});

class LikedAnimeNotifier extends Notifier<Map<String, LikedAnime>> {
  late LikedAnimeRepository _repo;
  Future<void> _writeQueue = Future.value();

  @override
  Map<String, LikedAnime> build() {
    _repo = ref.watch(likedAnimeRepositoryProvider);
    // Reload after backup restore or any other external revision bump.
    ref.watch(recommendationRevisionProvider);
    return _repo.loadAll();
  }

  bool isLiked(String id) => state.containsKey(id);

  /// Matches likes across provider id namespaces (legacy bare ids included).
  bool isMediaLikedNow(UnifiedMedia media) => isMediaLiked(state, media);

  /// Serializes toggles so rapid taps cannot interleave read/modify/write.
  Future<T> _serialized<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _writeQueue = _writeQueue.then((_) async {
      try {
        completer.complete(await action());
      } catch (error, stackTrace) {
        completer.completeError(error, stackTrace);
      }
    });
    return completer.future;
  }

  void _notifyChanged() {
    ref.invalidate(userTasteProfileProvider);
    ref.invalidate(recommendedAnimeFeedProvider);
    ref.read(recommendationRevisionProvider.notifier).bump();
  }

  Future<bool> toggleLike(UnifiedMedia media) {
    return _serialized(() async {
      final nowLiked = await _repo.toggle(media);
      state = _repo.loadAll();
      _notifyChanged();
      return nowLiked;
    });
  }

  Future<void> addLike(UnifiedMedia media) {
    return _serialized(() async {
      final item = LikedAnime.fromUnifiedMedia(media);
      await _repo.add(item);
      state = _repo.loadAll();
      _notifyChanged();
    });
  }

  Future<void> removeLike(String id) {
    return _serialized(() async {
      await _repo.remove(id);
      state = _repo.loadAll();
      _notifyChanged();
    });
  }
}

final likedAnimeProvider =
    NotifierProvider<LikedAnimeNotifier, Map<String, LikedAnime>>(
      LikedAnimeNotifier.new,
    );

// ─────────────────────────────────────────────────────────────────────────────
//  Metadata enrichment cache
// ─────────────────────────────────────────────────────────────────────────────

/// Shared cache for details lookups used by the taste profile and seed
/// expansion. Failed lookups are cached too, so a dead provider cannot stall
/// every rebuild.
final mediaEnrichmentCacheProvider = Provider<MediaEnrichmentCache>((ref) {
  final tracker = ref.watch(metadataSourceProvider);
  return MediaEnrichmentCache((id, type) => tracker.getDetails(id, type));
});

// ─────────────────────────────────────────────────────────────────────────────
//  Cloud Tracker Library Snapshot
//
//  AniList/MAL/Kitsu-primary users keep their library in the cloud. The local
//  Isar library is not updated for them, so the profile would otherwise have
//  no library signal. This provider reads one bounded page per status and is
//  invalidated by the recommendation revision counter.
// ─────────────────────────────────────────────────────────────────────────────

final trackerLibraryEntriesProvider =
    FutureProvider.family<List<LibraryEntry>, MediaType>((ref, mediaType) async {
      ref.watch(recommendationRevisionProvider);
      final prefs = ref.watch(trackingPrefsProvider);
      if (prefs.isIncognito) return const [];

      final tracker = ref.watch(primaryTrackerProvider);
      if (tracker.type == TrackerType.local) return const [];

      try {
        if (!await tracker.isAuthenticated) return const [];
      } catch (e, st) {
        logSwallowedError(e, st);
        return const [];
      }

      final entries = <LibraryEntry>[];
      const statuses = [
        TrackedStatus.completed,
        TrackedStatus.watching,
        TrackedStatus.planning,
        TrackedStatus.dropped,
      ];

      for (final status in statuses) {
        try {
          final page = await tracker.fetchUserLibrary(
            status: status,
            mediaType: mediaType,
            page: 1,
          );
          entries.addAll(page);
        } catch (e, st) {
          logSwallowedError(e, st);
        }
      }
      return entries;
    });

// ─────────────────────────────────────────────────────────────────────────────
//  User Taste Profile Builder (Multi-Signal)
//
//  Signal Sources:
//    1. Liked Anime         (explicit, +4.0 per genre, +2.0 per tag)
//    2. Local Library        (completed +3.5, watching +2.5, planning +2.0, dropped -4.0)
//    3. Cloud Library        (same weights, for AniList/MAL/Kitsu-primary users)
//    4. Watch History        (binge +2.5, high engagement +3.0, quick drop -3.0)
//
//  Missing genres/studios are enriched through the bounded metadata cache so
//  legacy library rows and playback rows still contribute.
// ─────────────────────────────────────────────────────────────────────────────

final userTasteProfileProvider = FutureProvider<UserTasteProfile>(
  retry: (retryCount, error) =>
      retryCount < 1 ? const Duration(seconds: 1) : null,
  (ref) async {
    ref.watch(recommendationRevisionProvider);
    final likedMap = ref.watch(likedAnimeProvider);
    final isar = ref.watch(databaseProvider);
    final prefs = ref.watch(trackingPrefsProvider);
    final cache = ref.watch(mediaEnrichmentCacheProvider);

    List<LibraryEntry> localLibrary = const [];
    List<WatchHistoryEntry> watchHistory = const [];

    // L1: bounded scans instead of loading an unbounded history table.
    try {
      localLibrary = await isar.libraryEntrys
          .where()
          .sortByUpdatedAtDesc()
          .limit(500)
          .findAll();
    } catch (e, st) {
      logSwallowedError(e, st);
    }

    try {
      watchHistory = await isar.watchHistoryEntrys
          .where()
          .sortByLastUpdatedDesc()
          .limit(2000)
          .findAll();
    } catch (e, st) {
      logSwallowedError(e, st);
    }

    List<LibraryEntry> cloudLibrary = const [];
    if (!prefs.isIncognito) {
      try {
        cloudLibrary = await ref.watch(
          trackerLibraryEntriesProvider(MediaType.ANIME).future,
        );
      } catch (e, st) {
        logSwallowedError(e, st);
      }
    }

    return const TasteProfileBuilder().build(
      liked: likedMap.values,
      library: localLibrary,
      cloudLibrary: cloudLibrary,
      watchHistory: watchHistory,
      enrich: (media) => cache.get(media),
      maxEnrichments: 12,
    );
  },
);

// ─────────────────────────────────────────────────────────────────────────────
//  Recommendation Engine Provider
// ─────────────────────────────────────────────────────────────────────────────

final recommendationEngineProvider = Provider<RecommendationEngine>((ref) {
  return const RecommendationEngine();
});

// ─────────────────────────────────────────────────────────────────────────────
//  Recommended Anime Feed Provider
//
//  Candidate sources:
//    1. Direct recommendations from (enriched) seed anime
//    2. Genre-based discovery from the user's top positive genres
//    3. Top-rated fallback for quality padding
//    4. Trending items for diversity / cold start
// ─────────────────────────────────────────────────────────────────────────────

final recommendedAnimeFeedProvider =
    FutureProvider.family<List<RecommendedAnime>, MediaType>(
      retry: (retryCount, error) =>
          retryCount < 2 ? const Duration(seconds: 2) : null,
      (ref, mediaType) async {
        ref.watch(recommendationRevisionProvider);
        final profile = await ref.watch(userTasteProfileProvider.future);
        final tracker = ref.watch(metadataSourceProvider);
        final adultMode = ref.watch(contentPrefsProvider).adultContentMode;
        final engine = ref.watch(recommendationEngineProvider);
        final cache = ref.watch(mediaEnrichmentCacheProvider);

        // ── Cold Start: No signals → return trending items ──────────────
        if (!profile.hasAnySignals) {
          try {
            final trending = await tracker.getCategoryItems(
              TrackerCategory.trending,
              type: mediaType,
              adultMode: adultMode,
              cacheDuration: const Duration(hours: 6),
            );
            return trending.items
                .where((m) => m.id.isNotEmpty)
                .take(RecommendationEngine.defaultLimit)
                .map(
                  (m) => RecommendedAnime(
                    media: m,
                    matchScore: RecommendationEngine.coldStartScore(m.score),
                    reason: RecommendationStrings.coldStartReason,
                    scoreBreakdown: {
                      'Quality': RecommendationEngine.coldStartScore(m.score),
                    },
                  ),
                )
                .toList();
          } catch (e, st) {
            logSwallowedError(e, st);
            return const [];
          }
        }

        final candidates = <UnifiedMedia>[];
        final seedReasons = <String, String>{};

        // ── 1. Expand Direct Seed Recommendations ──────────────────────
        // Seeds persisted from cards do not carry recommendation edges; enrich
        // the top seeds through the bounded metadata cache.
        final enricher = SeedEnricher(cache, maxSeeds: 12);
        final seeds = await enricher.enrich(
          profile.seedAnime.take(15).toList(),
        );
        for (final seed in seeds) {
          final recs = seed.recommendations;
          if (recs == null || recs.isEmpty) continue;
          for (final rec in recs) {
            if (rec.id.isEmpty) continue;
            if (rec.type != mediaType) continue;
            if (profile.isExcluded(rec)) continue;
            candidates.add(rec);
            final reason =
                '${RecommendationStrings.seedPrefix}'
                '${seed.title.availableTitle}';
            seedReasons[rec.id] = reason;
            for (final key in MediaIdentity.keys(rec)) {
              seedReasons[key] = reason;
            }
          }
        }

        // ── 2. Genre-Based Discovery ───────────────────────────────────
        final topGenres = profile.topPositiveGenres.take(4).toList();
        for (final genre in topGenres) {
          try {
            final genreItems = await ref.watch(
              genreFeedProvider((type: mediaType, genre: genre)).future,
            );
            for (final item in genreItems) {
              if (!profile.isExcluded(item)) {
                candidates.add(item);
              }
            }
          } catch (e, st) {
            logSwallowedError(e, st);
          }
        }

        // ── 3. Top Rated Quality Padding ───────────────────────────────
        try {
          final topRated = await tracker.getCategoryItems(
            TrackerCategory.topRated,
            type: mediaType,
            adultMode: adultMode,
            cacheDuration: const Duration(hours: 12),
          );
          for (final item in topRated.items) {
            if (!profile.isExcluded(item)) {
              candidates.add(item);
            }
          }
        } catch (e, st) {
          logSwallowedError(e, st);
        }

        // ── 4. Trending Items for Diversity ────────────────────────────
        try {
          final trending = await tracker.getCategoryItems(
            TrackerCategory.trending,
            type: mediaType,
            adultMode: adultMode,
            cacheDuration: const Duration(hours: 6),
          );
          for (final item in trending.items) {
            if (!profile.isExcluded(item)) {
              candidates.add(item);
            }
          }
        } catch (e, st) {
          logSwallowedError(e, st);
        }

        // ── 5. Score, deduplicate (highest score wins), and cap ────────
        return engine.rankCandidates(
          profile: profile,
          candidates: candidates,
          seedReasons: seedReasons,
        );
      },
    );

/// Convenience provider that unwraps [RecommendedAnime] to [UnifiedMedia].
final recommendedMediaFeedProvider =
    FutureProvider.family<List<UnifiedMedia>, MediaType>((
      ref,
      mediaType,
    ) async {
      final recommended = await ref.watch(
        recommendedAnimeFeedProvider(mediaType).future,
      );
      return recommended.map((r) => r.media).toList();
    });
