import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:isar_community/isar.dart';
import 'package:shonenx/features/library/domain/models/library_entry.dart';
import 'package:shonenx/features/recommendations/providers/recommendation_revision_provider.dart';
import 'package:shonenx/features/tracking/domain/models/tracked_list_item.dart';
import 'package:shonenx/features/tracking/domain/models/tracked_status.dart';
import 'package:shonenx/features/tracking/domain/models/tracker_type.dart';
import 'package:shonenx/features/tracking/engine/tracking_service.dart';
import 'package:shonenx/shared/models/unified_media.dart';

class LocalTracker implements TrackingService {
  final Isar _isar;
  final Ref? _ref;

  LocalTracker(this._isar, [this._ref]);

  @override
  TrackerType get type => TrackerType.local;

  @override
  Future<bool> get isAuthenticated async => true; // Local tracker is always ready

  @override
  List<MediaType> get supportedMediaTypes => MediaType.values;

  @override
  bool supportsMediaType(MediaType mediaType) => true;

  @override
  Future<void> updateListItem({
    required UnifiedMedia media,
    required String trackingId,
    TrackedStatus? status,
    double? progress,
    double? score,
  }) async {
    await _isar.writeTxn(() async {
      LibraryEntry? entry = await _isar.libraryEntrys.getByProviderIdType(
        trackingId,
        media.type.id,
      );

      entry ??= LibraryEntry()
        ..providerId = trackingId
        ..format = media.format
        ..title = media.title.availableTitle
        ..cover = media.cover ?? ''
        ..type = media.type.id
        ..episodes = media.episodes
        ..score = media.score
        ..sourceType = 'tracker'
        ..sourceId = 'local'
        ..updatedAt = DateTime.now();

      if (progress != null) {
        entry.episodesWatched = progress.toInt();
      }

      if (status != null) {
        entry.status = status.id;
      }

      if (score != null) {
        entry.score = score;
      } else if (entry.score == null && media.score != null) {
        entry.score = media.score;
      }

      // Persist the metadata the recommendation engine scores. `genres` and
      // `studios` are stored inside the existing externalIdsJson blob so no
      // Isar schema migration is required.
      final mediaGenres = media.genres;
      if (mediaGenres != null && mediaGenres.isNotEmpty) {
        entry.genres = List<String>.from(mediaGenres);
      }
      final mediaStudios = media.studios;
      if (mediaStudios != null && mediaStudios.isNotEmpty) {
        entry.studios = List<String>.from(mediaStudios);
      }
      entry.year ??= media.year;
      if (media.banner != null && media.banner!.isNotEmpty) {
        entry.banner = media.banner;
      }
      if (media.description != null && media.description!.isNotEmpty) {
        entry.description = media.description;
      }

      await _isar.libraryEntrys.putByProviderIdType(entry);
    });
    _ref?.read(recommendationRevisionProvider.notifier).bump();
  }

  @override
  Future<List<LibraryEntry>> fetchUserLibrary({
    TrackedStatus status = TrackedStatus.watching,
    MediaType mediaType = MediaType.ANIME,
    int page = 1,
  }) async {
    return _isar.libraryEntrys
        .where()
        .filter()
        .statusEqualTo(status.id)
        .typeEqualTo(mediaType.id)
        .sortByUpdatedAtDesc()
        .offset((page - 1) * 50)
        .limit(50)
        .findAll();
  }

  @override
  Future<TrackedListItem?> fetchUserListItem({
    required String mediaId,
    required MediaType mediaType,
  }) async {
    final entry = await _isar.libraryEntrys.getByProviderIdType(
      mediaId,
      mediaType.id,
    );
    if (entry == null) return null;

    return TrackedListItem(
      id: entry.providerId,
      status: TrackedStatus.values.firstWhere(
        (e) => e.id == entry.status,
        orElse: () => TrackedStatus.unknown,
      ),
      progress: entry.episodesWatched.toDouble(),
      score: null,
    );
  }

  @override
  Future<void> removeEntry({
    required String trackingId,
    required MediaType mediaType,
  }) async {
    await _isar.writeTxn(() async {
      await _isar.libraryEntrys.deleteByProviderIdType(
        trackingId,
        mediaType.id,
      );
    });
    _ref?.read(recommendationRevisionProvider.notifier).bump();
  }
}
