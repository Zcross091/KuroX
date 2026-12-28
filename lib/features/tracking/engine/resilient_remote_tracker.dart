import 'dart:developer';

import 'package:shonenx/core/network/auth/authenticator.dart';
import 'package:shonenx/features/discovery/domain/models/search_filter_options.dart';
import 'package:shonenx/features/library/domain/models/library_entry.dart';
import 'package:shonenx/features/tracking/domain/models/tracked_list_item.dart';
import 'package:shonenx/features/tracking/domain/models/tracked_status.dart';
import 'package:shonenx/features/tracking/domain/models/tracker_category.dart';
import 'package:shonenx/features/tracking/domain/models/tracker_filter_options.dart';
import 'package:shonenx/features/tracking/domain/models/tracker_profile.dart';
import 'package:shonenx/features/tracking/domain/models/tracker_type.dart';
import 'package:shonenx/features/tracking/engine/remote_tracker.dart';
import 'package:shonenx/features/tracking/engine/trackers/tvmaze/tvmaze_service.dart';
import 'package:shonenx/shared/models/unified_media.dart';
import 'package:shonenx/shared/providers/content_prefs_provider.dart';
import 'package:shonenx/source_engine/models/paginated_result.dart';
import 'package:shonenx/source_engine/models/tracker_search_result.dart';
import 'package:shonenx/core/utils/swallowed_error.dart';

/// A resilient wrapper around [RemoteTracker] that provides automatic,
/// seamless failover to a community fallback tracker (e.g., Kitsu)
/// whenever the primary tracker encounters an outage, HTTP 403/500,
/// rate limit, or network failure.
class ResilientRemoteTracker implements RemoteTracker {
  final RemoteTracker primary;
  final RemoteTracker fallback;

  const ResilientRemoteTracker({
    required this.primary,
    required this.fallback,
  });

  @override
  TrackerType get type => primary.type;

  @override
  Authenticator get authenticator => primary.authenticator;

  @override
  Future<bool> get isAuthenticated => primary.isAuthenticated;

  @override
  List<MediaType> get supportedMediaTypes => primary.supportedMediaTypes;

  @override
  bool supportsMediaType(MediaType mediaType) =>
      primary.supportsMediaType(mediaType);

  @override
  List<TrackerCategory> get supportedCategories => primary.supportedCategories;

  @override
  Future<TrackerProfile> fetchProfile() => primary.fetchProfile();

  @override
  Future<TrackerFilterOptions> fetchFilterOptions([MediaType? type]) async {
    try {
      final opts = await primary.fetchFilterOptions(type);
      if (opts.genres.isNotEmpty || opts.tags.isNotEmpty) return opts;
      return await fallback.fetchFilterOptions(type);
    } catch (e) {
      log(
        'fetchFilterOptions failed on ${primary.type.displayName}, using fallback: $e',
        name: 'ResilientRemoteTracker',
      );
      return await fallback.fetchFilterOptions(type);
    }
  }

  @override
  Future<List<String>> fetchGenres() async {
    try {
      final genres = await primary.fetchGenres();
      if (genres.isNotEmpty) return genres;
      return await fallback.fetchGenres();
    } catch (e) {
      log(
        'fetchGenres failed on ${primary.type.displayName}, using fallback: $e',
        name: 'ResilientRemoteTracker',
      );
      return await fallback.fetchGenres();
    }
  }

  @override
  Future<List<String>> fetchTags() async {
    try {
      final tags = await primary.fetchTags();
      if (tags.isNotEmpty) return tags;
      return await fallback.fetchTags();
    } catch (e) {
      log(
        'fetchTags failed on ${primary.type.displayName}, using fallback: $e',
        name: 'ResilientRemoteTracker',
      );
      return await fallback.fetchTags();
    }
  }

  @override
  Future<PaginatedResult<UnifiedMedia>> getCategoryItems(
    TrackerCategory category, {
    int page = 1,
    MediaType type = MediaType.ANIME,
    Duration? cacheDuration,
    AdultContentMode adultMode = AdultContentMode.safe,
  }) async {
    try {
      final result = await primary.getCategoryItems(
        category,
        page: page,
        type: type,
        cacheDuration: cacheDuration,
        adultMode: adultMode,
      );

      // If primary returned items, return them
      if (result.items.isNotEmpty) return result;

      // If page 1 had 0 items for trending/popular, try fallback
      if (page == 1 &&
          (category == TrackerCategory.trending ||
              category == TrackerCategory.popular)) {
        log(
          'Primary ${primary.type.displayName} returned 0 items for $category, querying fallback ${fallback.type.displayName}',
          name: 'ResilientRemoteTracker',
        );
        return await fallback.getCategoryItems(
          category,
          page: page,
          type: type,
          cacheDuration: cacheDuration,
          adultMode: adultMode,
        );
      }

      return result;
    } catch (e, st) {
      log(
        'Outage/Failure on ${primary.type.displayName} getCategoryItems($category), falling back to ${fallback.type.displayName}: $e',
        name: 'ResilientRemoteTracker',
        error: e,
        stackTrace: st,
      );
      return await fallback.getCategoryItems(
        category,
        page: page,
        type: type,
        cacheDuration: cacheDuration,
        adultMode: adultMode,
      );
    }
  }

  @override
  Future<PaginatedResult<UnifiedMedia>> getTrending({
    int page = 1,
    MediaType type = MediaType.ANIME,
    Duration? cacheDuration,
    AdultContentMode adultMode = AdultContentMode.safe,
  }) => getCategoryItems(
    TrackerCategory.trending,
    page: page,
    type: type,
    cacheDuration: cacheDuration,
    adultMode: adultMode,
  );

  @override
  Future<List<TrackerSearchResult>> searchMedia(
    String query, {
    required MediaType type,
  }) async {
    try {
      final results = await primary.searchMedia(query, type: type);
      if (results.isNotEmpty) return results;
      final fallbackResults = await fallback.searchMedia(query, type: type);
      if (fallbackResults.isNotEmpty) return fallbackResults;
    } catch (e) {
      log(
        'searchMedia failed on ${primary.type.displayName}, using fallback: $e',
        name: 'ResilientRemoteTracker',
      );
    }

    // Universal Auto: Query TVMaze for western cartoons & animated shows
    try {
      final tvmResults = await TvMazeService.searchShows(query, mediaType: type);
      if (tvmResults.isNotEmpty) {
        return tvmResults
            .map<TrackerSearchResult>(
              (m) => TrackerSearchResult(
                id: m.id,
                title: m.title,
                cover: m.cover,
              ),
            )
            .toList();
      }
    } catch (e, st) {
      logSwallowedError(e, st);
    }
    return [];
  }

  @override
  Future<PaginatedResult<UnifiedMedia>> search(
    String query, {
    int page = 1,
    required MediaType type,
    List<String>? genres,
    List<String>? tags,
    SearchSort sort = SearchSort.popularity,
    SearchStatusFilter status = SearchStatusFilter.all,
    SearchFormatFilter format = SearchFormatFilter.all,
    Duration? cacheDuration,
    AdultContentMode adultMode = AdultContentMode.safe,
  }) async {
    PaginatedResult<UnifiedMedia>? primaryResult;
    try {
      primaryResult = await primary.search(
        query,
        page: page,
        type: type,
        genres: genres,
        tags: tags,
        sort: sort,
        status: status,
        format: format,
        cacheDuration: cacheDuration,
        adultMode: adultMode,
      );
      if (primaryResult.items.isNotEmpty) return primaryResult;
    } catch (e, st) {
      log(
        'search failed on ${primary.type.displayName}, falling back to ${fallback.type.displayName}: $e',
        name: 'ResilientRemoteTracker',
        error: e,
        stackTrace: st,
      );
    }

    try {
      final fallbackResult = await fallback.search(
        query,
        page: page,
        type: type,
        genres: genres,
        tags: tags,
        sort: sort,
        status: status,
        format: format,
        cacheDuration: cacheDuration,
        adultMode: adultMode,
      );
      if (fallbackResult.items.isNotEmpty) return fallbackResult;
    } catch (e, st) {
      logSwallowedError(e, st);
    }

    // Universal Auto: Query TVMaze for western cartoons & Gen Z classics
    if (query.trim().isNotEmpty && page == 1) {
      try {
        final tvmShows = await TvMazeService.searchShows(query, mediaType: type);
        if (tvmShows.isNotEmpty) {
          log(
            'Found ${tvmShows.length} cartoon shows on TVMaze for "$query"',
            name: 'ResilientRemoteTracker',
          );
          return PaginatedResult<UnifiedMedia>(
            items: tvmShows,
            hasNextPage: false,
          );
        }
      } catch (e) {
        log('TVMaze search fallback error: $e', name: 'ResilientRemoteTracker');
      }
    }

    return primaryResult ??
        const PaginatedResult(items: [], hasNextPage: false);
  }

  /// Providers use incompatible id namespaces (AniList/MAL/Kitsu/TMDB numeric
  /// ids, TVMaze `tvm_` ids, source slugs). Only forward an id to the fallback
  /// when the fallback is the same tracker or the id explicitly belongs to the
  /// fallback's namespace; otherwise the fallback would load an unrelated title
  /// or poison tracking ids.
  bool _canUseFallbackForId(String id) {
    if (identical(primary, fallback) || primary.type == fallback.type) {
      return false;
    }
    final lower = id.trim().toLowerCase();
    final fallbackId = fallback.type.id.toLowerCase();
    return lower.startsWith('${fallbackId}_') ||
        lower.startsWith('$fallbackId:');
  }

  String _stripFallbackPrefix(String id) {
    final fallbackId = fallback.type.id;
    final lower = id.toLowerCase();
    for (final sep in const ['_', ':']) {
      final prefix = '${fallbackId.toLowerCase()}$sep';
      if (lower.startsWith(prefix)) {
        return id.substring(prefix.length);
      }
    }
    return id;
  }

  @override
  Future<UnifiedMedia> getDetails(String providerId, MediaType type) async {
    if (providerId.startsWith('tvm_')) {
      final tvmMedia = await TvMazeService.getShowDetails(providerId);
      if (tvmMedia != null) return tvmMedia;
      throw StateError('TVMaze show not found: $providerId');
    }
    try {
      return await primary.getDetails(providerId, type);
    } catch (e) {
      if (!_canUseFallbackForId(providerId)) rethrow;
      log(
        'getDetails failed on ${primary.type.displayName}, trying fallback: $e',
        name: 'ResilientRemoteTracker',
      );
      return await fallback.getDetails(_stripFallbackPrefix(providerId), type);
    }
  }

  @override
  Future<PaginatedResult<MediaCharacter>> getCharacters(
    String providerId, {
    int page = 1,
    int perPage = 25,
    MediaType type = MediaType.ANIME,
  }) async {
    if (providerId.startsWith('tvm_')) {
      final details = await TvMazeService.getShowDetails(providerId);
      final chars = details?.characters ?? [];
      return PaginatedResult<MediaCharacter>(
        items: chars,
        hasNextPage: false,
      );
    }
    final fallbackAllowed = _canUseFallbackForId(providerId);
    try {
      final result = await primary.getCharacters(
        providerId,
        page: page,
        perPage: perPage,
        type: type,
      );
      if (result.items.isNotEmpty || !fallbackAllowed) return result;
      return await fallback.getCharacters(
        _stripFallbackPrefix(providerId),
        page: page,
        perPage: perPage,
        type: type,
      );
    } catch (_) {
      if (!fallbackAllowed) {
        return PaginatedResult<MediaCharacter>(
          items: const [],
          hasNextPage: false,
        );
      }
      return await fallback.getCharacters(
        _stripFallbackPrefix(providerId),
        page: page,
        perPage: perPage,
        type: type,
      );
    }
  }

  @override
  Future<MediaCharacter?> getCharacterDetails(String characterId) async {
    final fallbackAllowed = _canUseFallbackForId(characterId);
    try {
      final char = await primary.getCharacterDetails(characterId);
      if (char != null || !fallbackAllowed) return char;
      return await fallback.getCharacterDetails(
        _stripFallbackPrefix(characterId),
      );
    } catch (_) {
      if (!fallbackAllowed) return null;
      return await fallback.getCharacterDetails(
        _stripFallbackPrefix(characterId),
      );
    }
  }

  @override
  Future<void> updateListItem({
    required String trackingId,
    required UnifiedMedia media,
    TrackedStatus? status,
    double? progress,
    double? score,
  }) => primary.updateListItem(
    trackingId: trackingId,
    media: media,
    status: status,
    progress: progress,
    score: score,
  );

  @override
  Future<List<LibraryEntry>> fetchUserLibrary({
    TrackedStatus status = TrackedStatus.watching,
    MediaType mediaType = MediaType.ANIME,
    int page = 1,
  }) => primary.fetchUserLibrary(
    status: status,
    mediaType: mediaType,
    page: page,
  );

  @override
  Future<TrackedListItem?> fetchUserListItem({
    required String mediaId,
    required MediaType mediaType,
  }) => primary.fetchUserListItem(
    mediaId: mediaId,
    mediaType: mediaType,
  );

  @override
  Future<void> removeEntry({
    required String trackingId,
    required MediaType mediaType,
  }) => primary.removeEntry(
    trackingId: trackingId,
    mediaType: mediaType,
  );
}
