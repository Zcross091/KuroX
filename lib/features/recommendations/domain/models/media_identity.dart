import 'package:shonenx/shared/models/unified_media.dart';

/// Cross-provider identity helpers.
///
/// AniList ids, MAL ids and provider/source ids are different namespaces. The
/// recommendation engine needs to compare the same title coming from different
/// providers (likes stored with an AniList id vs. a MAL candidate) without
/// discarding the old bare-id storage format.
class MediaIdentity {
  const MediaIdentity._();

  /// All identifiers that can refer to [media]. Always includes the bare id and
  /// any provider/external ids that are present.
  static Set<String> keys(UnifiedMedia media) {
    final keys = <String>{};
    void add(String? value) {
      final trimmed = value?.trim();
      if (trimmed != null && trimmed.isNotEmpty) keys.add(trimmed);
    }

    add(media.id);
    add(media.providerId);
    add(media.sourceId);
    add(media.idMal);
    add(media.externalIds.anilist);
    add(media.externalIds.mal);
    add(media.externalIds.simkl);
    add(media.externalIds.tmdb);
    add(media.externalIds.kitsu);
    for (final entry in media.externalIds.extra.entries) {
      add(entry.value);
    }
    return keys;
  }

  /// The most stable key to use for new storage. Prefers the tracker/provider
  /// id, then the media id.
  static String canonical(UnifiedMedia media) {
    final providerId = media.providerId?.trim();
    if (providerId != null && providerId.isNotEmpty) return providerId;
    return media.id;
  }

  /// Returns true when any of [media]'s identifiers is contained in [keySet].
  static bool intersects(UnifiedMedia media, Set<String> keySet) {
    if (keySet.isEmpty) return false;
    for (final key in MediaIdentity.keys(media)) {
      if (keySet.contains(key)) return true;
    }
    return false;
  }
}

extension MediaIdentityX on UnifiedMedia {
  Set<String> get identityKeys => MediaIdentity.keys(this);
}
