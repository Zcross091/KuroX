import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:isar_community/isar.dart';

import 'package:shonenx/shared/providers/database_provider.dart';
import 'package:shonenx/core/services/notification_service.dart';
import 'package:shonenx/core/utils/app_logger.dart';
import 'package:shonenx/features/discovery/domain/media_preference.dart';
import 'package:shonenx/features/notifications/domain/models/airing_schedule.dart';
import 'package:shonenx/features/notifications/domain/models/notification_subscription.dart';
import 'package:shonenx/features/notifications/providers/airing_data_repository_provider.dart';
import 'package:shonenx/features/tracking/domain/models/tracker_type.dart';
import 'package:shonenx/features/library/domain/models/library_entry.dart';
import 'package:shonenx/features/tracking/engine/remote_tracker.dart';
import 'package:shonenx/features/tracking/providers/tracker_registry.dart';
import 'package:shonenx/shared/models/unified_media.dart';
import 'package:shonenx/core/utils/swallowed_error.dart';

final notificationSubscriptionsProvider =
    NotifierProvider<
      NotificationSubscriptionsNotifier,
      Map<String, NotificationSubscription>
    >(NotificationSubscriptionsNotifier.new);

class NotificationSubscriptionsNotifier
    extends Notifier<Map<String, NotificationSubscription>> {
  late final Isar _isar;
  late final NotificationService _notificationService;
  final _log = AppLogger.scope('NotificationSubscriptionsNotifier');

  @override
  Map<String, NotificationSubscription> build() {
    _isar = ref.watch(databaseProvider);
    _notificationService = NotificationService.instance;
    _init();
    return {};
  }

  String _mapKey(SubscriptionType type, String referenceId) =>
      '${type.name}_$referenceId';

  String _payloadFor(NotificationSubscription sub) =>
      '${sub.type.name}:${sub.referenceId}';

  String _deepLinkFor(NotificationSubscription sub) {
    final type = sub.type == SubscriptionType.mangaChapter ? 'manga' : 'anime';
    return Uri(
      path: '/discover/results',
      queryParameters: {'query': sub.title, 'type': type},
    ).toString();
  }

  Future<void> _init() async {
    final subscriptions = await _isar.notificationSubscriptions
        .where()
        .findAll();
    final map = <String, NotificationSubscription>{};

    for (var sub in subscriptions) {
      map[_mapKey(sub.type, sub.referenceId)] = sub;

      // App Start Sync: refresh reminders that are missing, in the past, or
      // waiting for the next weekly episode.
      if (sub.isEnabled) {
        final upcoming = sub.upcomingTime;
        if (upcoming == null ||
            upcoming.isBefore(DateTime.now()) ||
            sub.upcomingIdentifier == null) {
          _syncSubscription(sub);
        }
      }
    }
    state = map;
  }

  /// Returns the airing repository actually able to serve [trackerType].
  ///
  /// Only AniList and MyAnimeList have airing-data repositories; Kitsu/Simkl
  /// IDs cannot be queried on AniList's API, so those fall back to the primary
  /// remote tracker when it is supported, otherwise AniList.
  TrackerType _repoTrackerFor(TrackerType trackerType) {
    if (trackerType == TrackerType.myanimelist) {
      return TrackerType.myanimelist;
    }
    if (trackerType == TrackerType.anilist) return TrackerType.anilist;
    final primary = ref.read(primaryTrackerProvider).type;
    if (primary == TrackerType.myanimelist ||
        primary == TrackerType.anilist) {
      return primary;
    }
    return TrackerType.anilist;
  }

  Future<MediaPreference?> _prefFor(NotificationSubscription sub) async {
    try {
      return await _isar.mediaPreferences.getByMediaTitle(sub.title);
    } catch (_) {
      return null;
    }
  }

  Future<List<AiringSchedule>> _upcomingFor(
    TrackerType repoTracker,
    String mediaId,
  ) async {
    final repo = ref.read(airingDataRepositoryProvider(repoTracker));
    final schedules = await repo.getAiringSchedule(mediaId);
    final now = DateTime.now();
    final upcoming = schedules.where((s) => s.airingAt.isAfter(now)).toList()
      ..sort((a, b) => a.airingAt.compareTo(b.airingAt));
    return upcoming;
  }

  Future<String?> _searchTitleId(
    TrackerType trackerType,
    NotificationSubscription sub,
  ) async {
    try {
      final service = trackerType.getTracker(ref);
      if (service is RemoteTracker) {
        final results = await service.searchMedia(
          sub.title,
          type: sub.type == SubscriptionType.mangaChapter
              ? MediaType.MANGA
              : MediaType.ANIME,
        );
        if (results.isNotEmpty) {
          return results.first.id;
        }
      }
    } catch (e, st) {
      logSwallowedError(e, st);
    }
    return null;
  }

  /// Resolves the actual upstream ID for a subscription and returns the
  /// upcoming schedule. It validates the stored ID against the repository
  /// first, then tries the user's saved tracker match, then title search.
  Future<({String mediaId, List<AiringSchedule> upcoming})?>
  _resolveSchedule(NotificationSubscription sub) async {
    final pref = await _prefFor(sub);
    final primary = ref.read(primaryTrackerProvider).type;
    final preferred =
        TrackerType.tryFromId(pref?.preferredTracker ?? '') ?? primary;
    final repoTracker = _repoTrackerFor(preferred);

    final candidates = <String>[];
    if (pref?.trackerMediaId != null &&
        pref!.trackerMediaId!.trim().isNotEmpty) {
      candidates.add(pref.trackerMediaId!.trim());
    }
    if (sub.referenceId.trim().isNotEmpty &&
        !candidates.contains(sub.referenceId.trim())) {
      candidates.add(sub.referenceId.trim());
    }

    for (final id in candidates) {
      try {
        final upcoming = await _upcomingFor(repoTracker, id);
        if (upcoming.isNotEmpty) {
          return (mediaId: id, upcoming: upcoming);
        }
      } catch (e, st) {
        logSwallowedError(e, st);
      }
    }

    // Stored IDs may belong to a namespace the repository cannot query (or
    // the tracker match changed). Search the repository's tracker by title.
    final searchId = await _searchTitleId(repoTracker, sub);
    if (searchId != null && !candidates.contains(searchId)) {
      try {
        final upcoming = await _upcomingFor(repoTracker, searchId);
        if (upcoming.isNotEmpty) {
          _log.i(
            'Auto-matched ID for ${sub.title}: ${sub.referenceId} -> '
            '$searchId on ${repoTracker.displayName}',
          );
          return (mediaId: searchId, upcoming: upcoming);
        }
      } catch (e, st) {
        logSwallowedError(e, st);
      }
    }

    return null;
  }

  Future<void> _scheduleNotification(
    NotificationSubscription sub,
    AiringSchedule schedule,
  ) async {
    final scheduledTime = schedule.airingAt.subtract(
      Duration(minutes: sub.offsetMinutes),
    );
    if (!scheduledTime.isAfter(DateTime.now())) return;

    final notifId = NotificationService.generateId(
      sub.type.name,
      sub.referenceId,
      'ep_${schedule.episode}',
    );

    await _notificationService.schedule(
      id: notifId,
      title: 'New Episode Alert: ${sub.title}',
      body: 'Episode ${schedule.episode} is arriving soon!',
      scheduleTime: scheduledTime,
      payload: _deepLinkFor(sub),
    );
  }

  Future<void> _syncSubscription(NotificationSubscription sub) async {
    if (!sub.isEnabled) return;
    try {
      await _notificationService.cancelForSubscription(
        sub.type.name,
        sub.referenceId,
      );

      // A specific target episode keeps its stored time/identifier.
      if (sub.mode == SubscriptionMode.targetEpisode &&
          sub.upcomingTime != null &&
          sub.upcomingTime!.isAfter(DateTime.now())) {
        final epLabel =
            sub.upcomingIdentifier?.replaceAll('ep_', '') ?? 'new';
        final notifId = NotificationService.generateId(
          sub.type.name,
          sub.referenceId,
          sub.upcomingIdentifier ?? 'unknown',
        );
        await _notificationService.schedule(
          id: notifId,
          title: 'New Episode Alert: ${sub.title}',
          body: 'Episode $epLabel is arriving soon!',
          scheduleTime: sub.upcomingTime!.subtract(
            Duration(minutes: sub.offsetMinutes),
          ),
          payload: _deepLinkFor(sub),
        );
        return;
      }

      final resolved = await _resolveSchedule(sub);
      if (resolved == null || resolved.upcoming.isEmpty) {
        _log.w(
          'Sync: Could not find next episode for ${sub.title}. Try opening the app later.',
        );
        return;
      }

      final upcoming = resolved.upcoming;
      final episodesToSchedule = sub.mode == SubscriptionMode.nextOnly
          ? [upcoming.first]
          : upcoming;

      for (final schedule in episodesToSchedule) {
        await _scheduleNotification(sub, schedule);
      }

      final nextTarget = upcoming.first;
      sub.upcomingTime = nextTarget.airingAt;
      sub.upcomingIdentifier = 'ep_${nextTarget.episode}';

      await _isar.writeTxn(() async {
        await _isar.notificationSubscriptions.put(sub);
      });

      state = {...state, _mapKey(sub.type, sub.referenceId): sub};
    } catch (e, st) {
      _log.e('Failed to sync schedule for ${sub.title}', e, st);
    }
  }

  NotificationSubscription? getSubscription(
    SubscriptionType type,
    String referenceId,
  ) {
    return state[_mapKey(type, referenceId)];
  }

  Future<void> toggleSubscription(UnifiedMedia media) async {
    final subType = media.type == MediaType.MANGA
        ? SubscriptionType.mangaChapter
        : SubscriptionType.animeAiring;

    final existing = getSubscription(subType, media.id);

    if (existing != null && existing.isEnabled) {
      // Fast disable
      await deleteSubscription(existing.id);
      return;
    }

    // Fast enable: default to nextOnly
    final nextEpisode = media.nextEpisode;
    final episodeNumber = nextEpisode is int ? nextEpisode : null;

    final sub = NotificationSubscription()
      ..type = subType
      ..referenceId = media.id
      ..title = media.title.availableTitle
      ..image = media.cover ?? media.banner ?? ''
      ..isEnabled = true
      ..mode = SubscriptionMode.nextOnly
      ..offsetMinutes = 0
      ..upcomingIdentifier = episodeNumber != null ? 'ep_$episodeNumber' : null
      ..upcomingTime = media.airingAt;

    if (existing != null) {
      sub.id = existing.id;
      sub.createdAt = existing.createdAt;
      sub.mode = existing.mode; // Preserve mode if re-enabling
      sub.offsetMinutes = existing.offsetMinutes;
    }

    await saveSubscription(sub);
  }

  Future<void> saveSubscription(NotificationSubscription subscription) async {
    await _notificationService.cancelForSubscription(
      subscription.type.name,
      subscription.referenceId,
    );

    if (!subscription.isEnabled) {
      await _persist(subscription);
      return;
    }

    if (subscription.mode == SubscriptionMode.entireSeason) {
      final resolved = await _resolveSchedule(subscription);
      final upcoming = resolved?.upcoming ?? const <AiringSchedule>[];

      for (final schedule in upcoming) {
        await _scheduleNotification(subscription, schedule);
      }

      if (upcoming.isNotEmpty) {
        final nextTarget = upcoming.first;
        subscription.upcomingTime = nextTarget.airingAt;
        subscription.upcomingIdentifier = 'ep_${nextTarget.episode}';
      } else {
        _log.w(
          'Failed to schedule notifications for ${subscription.title}: no '
          'upcoming episodes found.',
        );
      }
    } else if (subscription.mode == SubscriptionMode.nextOnly) {
      // Next Only mode: fetch the next episode when the caller did not have
      // airing data (e.g. enabling from a library card with no metadata).
      var upcomingTime = subscription.upcomingTime;
      var identifier = subscription.upcomingIdentifier;
      if (upcomingTime == null ||
          !upcomingTime.isAfter(DateTime.now()) ||
          identifier == null) {
        final resolved = await _resolveSchedule(subscription);
        if (resolved != null && resolved.upcoming.isNotEmpty) {
          final next = resolved.upcoming.first;
          upcomingTime = next.airingAt;
          identifier = 'ep_${next.episode}';
          subscription.upcomingTime = upcomingTime;
          subscription.upcomingIdentifier = identifier;
        }
      }

      if (upcomingTime != null && identifier != null) {
        final epLabel = identifier.replaceAll('ep_', '');
        final notifId = NotificationService.generateId(
          subscription.type.name,
          subscription.referenceId,
          identifier,
        );
        final scheduled = await _notificationService.schedule(
          id: notifId,
          title: 'New Episode Alert: ${subscription.title}',
          body: 'Episode $epLabel is arriving soon!',
          scheduleTime: upcomingTime.subtract(
            Duration(minutes: subscription.offsetMinutes),
          ),
          payload: _deepLinkFor(subscription),
        );
        if (!scheduled) {
          _log.w('Failed to schedule notification for ${subscription.title}');
        }
      }
    } else {
      // targetEpisode mode: schedule the stored target time.
      final scheduledTime = subscription.upcomingTime;
      if (scheduledTime != null) {
        final identifier = subscription.upcomingIdentifier ?? 'unknown';
        final epLabel = identifier.replaceAll('ep_', '');
        final notifId = NotificationService.generateId(
          subscription.type.name,
          subscription.referenceId,
          identifier,
        );
        await _notificationService.schedule(
          id: notifId,
          title: 'New Episode Alert: ${subscription.title}',
          body: 'Episode $epLabel is arriving soon!',
          scheduleTime: scheduledTime.subtract(
            Duration(minutes: subscription.offsetMinutes),
          ),
          payload: _deepLinkFor(subscription),
        );
      }
    }

    await _persist(subscription);
  }

  Future<void> _persist(NotificationSubscription subscription) async {
    await _isar.writeTxn(() async {
      await _isar.notificationSubscriptions.put(subscription);
    });
    await _init();
  }

  Future<void> deleteSubscription(Id id) async {
    final subscription = await _isar.notificationSubscriptions.get(id);
    if (subscription != null) {
      // Cancel every reminder for this subscription (next-only, target, or
      // all episodes of an entire-season subscription).
      await _notificationService.cancelForSubscription(
        subscription.type.name,
        subscription.referenceId,
      );

      await _isar.writeTxn(() async {
        await _isar.notificationSubscriptions.delete(id);
      });
      await _init();
    }
  }

  /// Automatically discovers active Watching/Planning anime in the user's library
  /// and subscribes to countdown notifications for upcoming episodes.
  Future<int> syncWatchingLibraryEntries() async {
    int syncedCount = 0;
    try {
      // LibraryEntry stores MediaType.id / TrackedStatus.id, which are
      // lowercase (`anime`, `watching`, `planning`). A case-sensitive Isar
      // query with uppercase constants matched nothing.
      final entries = await _isar.libraryEntrys
          .where()
          .filter()
          .typeEqualTo(MediaType.ANIME.id)
          .and()
          .group(
            (q) => q
                .statusEqualTo('watching')
                .or()
                .statusEqualTo('planning')
                .or()
                .statusEqualTo('CURRENT')
                .or()
                .statusEqualTo('WATCHING')
                .or()
                .statusEqualTo('PLANNING'),
          )
          .findAll();

      for (final entry in entries) {
        final subKey = _mapKey(SubscriptionType.animeAiring, entry.providerId);
        final existing = state[subKey];
        if (existing == null || !existing.isEnabled) {
          final media = entry.toUnifiedMedia();
          await toggleSubscription(media);
          syncedCount++;
        }
      }
      _log.i('Auto-synced $syncedCount watching library entries for airing alerts');
    } catch (e, st) {
      _log.e('Failed to auto-sync watching library entries', e, st);
    }
    return syncedCount;
  }
}
