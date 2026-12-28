import 'package:shonenx/shared/models/unified_media.dart';

/// Cross-provider identity helpers.
///
/// AniList ids, MAL ids and provider/source ids are different namespaces. The
/// recommendation engine needs to compare the same title coming from different
/// providers (likes stored with an AniList id vs. a MAL candidate) without
/// discarding the old bare-id storage format.
class MediaIdentity {
  const MediaIdentity._();

  static const Map<String, String> _namespaceAliases = {
    'mal': 'mal',
    'myanimelist': 'mal',
    'anilist': 'anilist',
    'kitsu': 'kitsu',
    'simkl': 'simkl',
    'trakt': 'trakt',
    'tmdb': 'tmdb',
    'tvmaze': 'tvmaze',
  };

  static String? _namespaceFor(String? raw) {
    final value = raw?.trim().toLowerCase();
    if (value == null || value.isEmpty) return null;
    return _namespaceAliases[value] ?? 'source:$value';
  }

  static String normalizeTitle(String title) => title
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
      .trim();

  /// All identifiers that can refer to [media], namespaced by provider.
  ///
  /// Numeric ids from different providers (AniList, MAL, Kitsu, TMDB, ...) are
  /// not interchangeable, so they are never merged as bare strings. The same
  /// title discovered through two trackers still matches because both expose
  /// their shared external ids (for example `mal:<id>`).
  static Set<String> keys(UnifiedMedia media) {
    final keys = <String>{};
    void add(String ns, String? value) {
      final trimmed = value?.trim();
      if (trimmed == null || trimmed.isEmpty) return;
      keys.add('$ns:$trimmed');
    }

    add('anilist', media.externalIds.anilist);
    add('mal', media.externalIds.mal);
    add('mal', media.idMal);
    add('simkl', media.externalIds.simkl);
    add('tmdb', media.externalIds.tmdb);
    add('kitsu', media.externalIds.kitsu);
    for (final entry in media.externalIds.extra.entries) {
      add('extra:${entry.key.trim().toLowerCase()}', entry.value);
    }

    final id = media.id.trim();
    final providerId = media.providerId?.trim();
    final providerLower = providerId?.toLowerCase() ?? '';
    final sourceId = media.sourceId?.trim();

    final knownValues = <String>{
      if (media.externalIds.anilist != null) media.externalIds.anilist!.trim(),
      if (media.externalIds.mal != null) media.externalIds.mal!.trim(),
      if (media.idMal != null) media.idMal!.trim(),
      if (media.externalIds.simkl != null) media.externalIds.simkl!.trim(),
      if (media.externalIds.tmdb != null) media.externalIds.tmdb!.trim(),
      if (media.externalIds.kitsu != null) media.externalIds.kitsu!.trim(),
      for (final value in media.externalIds.extra.values) value.trim(),
    };

    String? inferredNamespace;
    if (sourceId != null && sourceId.isNotEmpty) {
      inferredNamespace = _namespaceFor(sourceId);
    } else if (providerLower.startsWith('tvm_') || id.startsWith('tvm_')) {
      inferredNamespace = 'tvmaze';
    } else if (_namespaceAliases.containsKey(providerLower)) {
      inferredNamespace = _namespaceAliases[providerLower];
    } else if (id.toLowerCase().startsWith('tvm_')) {
      inferredNamespace = 'tvmaze';
    }

    final providerIsLabel = providerLower.isNotEmpty &&
        (_namespaceAliases.containsKey(providerLower) ||
            (sourceId != null &&
                sourceId.isNotEmpty &&
                providerLower == sourceId.toLowerCase()));
    final idAlreadyNamespaced = knownValues.contains(id);
    final providerAlreadyNamespaced =
        providerId == null || knownValues.contains(providerId);

    if (inferredNamespace != null) {
      if (!idAlreadyNamespaced) add(inferredNamespace, id);
      if (!providerIsLabel && !providerAlreadyNamespaced) {
        add(inferredNamespace, providerId);
      }
    }
    if (id.isNotEmpty && !idAlreadyNamespaced && inferredNamespace == null) {
      add('unknown', id);
    }
    if (providerId != null &&
        providerId.isNotEmpty &&
        !providerAlreadyNamespaced &&
        inferredNamespace == null &&
        !providerIsLabel) {
      add('unknown', providerId);
    }

    return keys;
  }

  /// The most stable namespaced key to use for new storage.
  static String canonical(UnifiedMedia media) {
    final all = keys(media);
    if (all.isNotEmpty) return all.first;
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
