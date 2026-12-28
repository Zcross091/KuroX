import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shonenx/core/utils/app_logger.dart';
import 'package:shonenx/features/tracking/domain/models/tracked_status.dart';
import 'package:shonenx/features/tracking/domain/models/tracked_list_item.dart';
import 'package:shonenx/features/tracking/domain/models/tracker_type.dart';
import 'package:shonenx/features/tracking/providers/media_tracking_provider.dart';
import 'package:shonenx/features/tracking/providers/tracker_registry.dart';
import 'package:shonenx/features/tracking/providers/tracker_link_provider.dart';
import 'package:shonenx/features/tracking/providers/tracking_prefs_provider.dart';
import 'package:shonenx/shared/models/unified_media.dart';

final syncEngineProvider = Provider<SyncEngine>((ref) => SyncEngine(ref));

class SyncEngine {
  final Ref ref;

  /// Sessions whose progress has been synced (or was already ahead) so later
  /// progress ticks don't repeat requests.
  final Set<String> _sessionSyncedCache = {};

  /// Sessions with an in-flight sync, to dedupe concurrent ticks.
  final Set<String> _sessionInFlight = {};

  final _log = AppLogger.scope(SyncEngine);

  SyncEngine(this.ref);

  Future<void> processPlayback({
    required UnifiedMedia media,
    required double episodeNumber,
    required Duration position,
    required Duration duration,
  }) async {
    final log = _log.child('processPlayback');

    if (duration.inSeconds == 0) return;

    final progressPercent = position.inSeconds / duration.inSeconds;

    final threshold = ref.read(trackingPrefsProvider).syncThreshold;

    log.v('Progress ${(progressPercent * 100).toStringAsFixed(1)}%');

    await _maybeSync(
      media: media,
      episodeNumber: episodeNumber,
      progressPercent: progressPercent,
      threshold: threshold,
    );
  }

  Future<void> processReading({
    required UnifiedMedia media,
    required double chapterNumber,
    required int positionPage,
    required int totalPages,
  }) async {
    final log = _log.child('processReading');

    if (totalPages == 0) return;

    final progressPercent = positionPage / totalPages;
    final threshold = ref.read(trackingPrefsProvider).syncThreshold;

    log.v('Progress ${(progressPercent * 100).toStringAsFixed(1)}%');

    await _maybeSync(
      media: media,
      episodeNumber: chapterNumber,
      progressPercent: progressPercent,
      threshold: threshold,
    );
  }

  Future<void> _maybeSync({
    required UnifiedMedia media,
    required double episodeNumber,
    required double progressPercent,
    required double threshold,
  }) async {
    final log = _log.child('maybeSync');
    final sessionKey = '${media.id}_$episodeNumber';

    if (_sessionSyncedCache.contains(sessionKey) ||
        _sessionInFlight.contains(sessionKey)) {
      return;
    }

    if (progressPercent < threshold) return;

    // Only suppress future ticks when the sync actually had eligible work.
    // Incognito, unauthenticated or unlinked sessions must be retryable.
    _sessionInFlight.add(sessionKey);
    try {
      log.i('Threshold hit → syncing');
      final synced = await syncEpisodeProgress(
        media: media,
        episodeNumber: episodeNumber,
      );
      if (synced) {
        _sessionSyncedCache.add(sessionKey);
      }
    } finally {
      _sessionInFlight.remove(sessionKey);
    }
  }

  /// Syncs [episodeNumber] to every enabled, authenticated tracker that has a
  /// tracking ID for [media].
  ///
  /// Returns `true` when at least one tracker was updated or was already at or
  /// past [episodeNumber], and `false` when nothing was eligible or every
  /// update failed (so the caller can retry later).
  Future<bool> syncEpisodeProgress({
    required UnifiedMedia media,
    required double episodeNumber,
  }) async {
    final log = _log.child('syncEpisodeProgress');

    final prefs = ref.read(trackingPrefsProvider);

    if (prefs.isIncognito) {
      log.w('Incognito mode → sync skipped');
      return false;
    }

    final allTrackers = ref.read(availableTrackersProvider);
    final linkedIds = await ref.read(trackerLinkProvider(media.id).future);

    var handledAny = false;
    final List<Future<bool>> syncTasks = [];

    for (final tracker in allTrackers) {
      final isEnabled = prefs.isTrackerEnabled(tracker.type);
      if (!isEnabled) continue;

      try {
        if (!(await tracker.isAuthenticated)) {
          log.i('Skip ${tracker.type.displayName} → not authenticated/ready');
          continue;
        }
      } catch (e, st) {
        log.w('Skip ${tracker.type.displayName} → auth check failed', e, st);
        continue;
      }

      // Explicit links win; otherwise resolve from the media's external IDs
      // (MAL id, AniList/MAL/Simkl/Kitsu IDs, or tracker-origin metadata).
      final actualTrackingId = resolveTrackingIdFromMedia(
        trackerType: tracker.type,
        media: media,
        links: linkedIds,
      );

      if (actualTrackingId == null || actualTrackingId.isEmpty) {
        log.d('Skip ${tracker.type.displayName} → no tracking ID');
        continue;
      }

      final query = TrackingQuery(tracker.type, media);

      TrackedListItem? currentData;

      try {
        currentData = await ref.read(mediaTrackingProvider(query).future);
      } catch (e, st) {
        log.w(
          'Fetch current data failed (${tracker.type.displayName})',
          e,
          st,
        );
      }

      if (currentData != null && currentData.progress >= episodeNumber) {
        log.i(
          'Skip ${tracker.type.displayName} → ${tracker.type == TrackerType.local ? 'local' : 'cloud'} ahead (${currentData.progress})',
        );
        handledAny = true;
        continue;
      }

      TrackedStatus updateStatus = TrackedStatus.watching;

      if (currentData?.status == TrackedStatus.completed) {
        updateStatus = TrackedStatus.completed;
      }

      Future<bool> updateTracker() async {
        try {
          await tracker.updateListItem(
            media: media,
            trackingId: actualTrackingId,
            progress: episodeNumber,
            status: updateStatus,
          );
          ref.invalidate(mediaTrackingProvider(query));
          log.s('${tracker.type.displayName} → Ep $episodeNumber');
          return true;
        } catch (e, st) {
          log.e('Sync failed (${tracker.type.displayName})', e, st);
          return false;
        }
      }

      syncTasks.add(updateTracker());
    }

    if (syncTasks.isNotEmpty) {
      log.d('Waiting for ${syncTasks.length} trackers');
      final results = await Future.wait(syncTasks);
      if (results.any((ok) => ok)) handledAny = true;
      log.s('Sync batch complete');
    }

    return handledAny;
  }
}
