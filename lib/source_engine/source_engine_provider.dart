import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shonenx/features/tracking/domain/models/tracker_type.dart';
import 'package:shonenx/source_engine/adapters/anime_source_adapter.dart';
import 'package:shonenx/source_engine/adapters/manga_source_adapter.dart';
import 'package:shonenx/source_engine/models/source_info.dart';
import 'package:shonenx/source_engine/providers/anime_source.dart';
import 'package:shonenx/source_engine/providers/manga_source.dart';
import 'package:shonenx/source_engine/providers/inbuilt_sources_provider.dart';
import 'package:shonenx/shared/models/unified_media.dart';
import 'package:anymex_extension_runtime_bridge/anymex_extension_runtime_bridge.dart'
    as bridge;
import 'package:get/get.dart';
import 'package:shonenx/features/tracking/engine/remote_tracker.dart';
import 'package:shonenx/features/tracking/providers/tracker_registry.dart';

import 'package:shonenx/features/discovery/providers/discovery_prefs_provider.dart';

import 'package:shonenx/features/tracking/engine/resilient_remote_tracker.dart';
import 'package:shonenx/core/utils/swallowed_error.dart';

final metadataSourceProvider = Provider<RemoteTracker>((ref) {
  final prefs = ref.watch(discoveryPrefsProvider);
  final targetTrackerId = prefs.metadataTrackerId;
  final trackers = ref.watch(availableTrackersProvider);

  RemoteTracker resolveTargetTracker() {
    if (targetTrackerId != null) {
      final targetType = TrackerType.tryFromId(targetTrackerId);
      if (targetType != null) {
        try {
          final target = trackers.firstWhere((t) => t.type == targetType);
          if (target is RemoteTracker) {
            return target;
          }
        } catch (e, st) {
          logSwallowedError(e, st);
        }
      }
    }

    // Fallback to primary
    final primary = ref.watch(primaryTrackerProvider);
    if (primary is RemoteTracker) {
      return primary;
    }

    return trackers.firstWhere((t) => t is RemoteTracker) as RemoteTracker;
  }

  final selectedTracker = resolveTargetTracker();

  // Find Kitsu as the resilient community fallback tracker
  RemoteTracker? fallbackTracker;
  try {
    fallbackTracker = trackers.firstWhere(
      (t) => t.type == TrackerType.kitsu && t is RemoteTracker,
    ) as RemoteTracker?;
  } catch (e, st) {
    logSwallowedError(e, st);
  }

  final fallback = (fallbackTracker != null && fallbackTracker != selectedTracker)
      ? fallbackTracker
      : selectedTracker;

  return ResilientRemoteTracker(
    primary: selectedTracker,
    fallback: fallback,
  );
}, name: 'metadataSourceProvider');

final animeSourceProvider = Provider.family<AnimeSource, SourceInfo>((
  ref,
  info,
) {
  if (info.type == SourceType.inbuilt) {
    final sources = ref.read(inbuiltAnimeSourcesProvider);
    return sources.firstWhere(
      (s) => s.sourceInfo.id == info.id,
      orElse: () => sources.first,
    );
  }

  final bridgeManager = Get.find<bridge.ExtensionManager>();
  final ext = bridgeManager.installedAnimeExtensions.firstWhere(
    (e) => (e.name ?? "Unknown") == info.name || (e.id ?? "") == info.id,
    orElse: () => throw StateError('Extension "${info.name}" not found'),
  );

  return AnimeSourceAdapter(
    sourceInfo: SourceInfo(
      id: ext.id!,
      name: ext.name!,
      type: SourceType.extension,
      mediaType: MediaType.ANIME,
      iconUrl: ext.iconUrl,
    ),
    source: ext,
  );
}, name: 'animeSourceProvider');

final mangaSourceProvider = Provider.family<MangaSource, SourceInfo>((
  ref,
  info,
) {
  if (info.type == SourceType.inbuilt) {
    return ref
        .read(inbuiltMangaSourcesProvider)
        .firstWhere((s) => s.sourceInfo.id == info.id);
  }

  final bridgeManager = Get.find<bridge.ExtensionManager>();
  final ext = bridgeManager.installedMangaExtensions.firstWhere(
    (e) => (e.name ?? "Unknown") == info.name || (e.id ?? "") == info.id,
    orElse: () => bridgeManager.installedNovelExtensions.firstWhere(
      (e) => (e.name ?? "Unknown") == info.name || (e.id ?? "") == info.id,
      orElse: () => throw StateError('Extension "${info.name}" not found'),
    ),
  );

  return MangaSourceAdapter(
    sourceInfo: SourceInfo(
      id: ext.id!,
      name: ext.name!,
      type: SourceType.extension,
      mediaType: MediaType.MANGA,
      iconUrl: ext.iconUrl,
      baseUrl: ext.baseUrl,
    ),
    source: ext,
  );
}, name: 'mangaSourceProvider');
