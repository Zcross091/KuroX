import 'dart:convert';
import 'package:shonenx/features/recommendations/domain/models/media_identity.dart';
import 'package:shonenx/shared/models/unified_media.dart';

/// A locally persisted "like" used as an explicit, high-confidence taste signal.
///
/// The model intentionally stores a small, JSON-friendly snapshot of the media
/// (including recommendation edges when they were available on the details
/// screen) so the recommendation feed can still build "Because you liked X"
/// rows offline.
class LikedAnime {
  final String id;
  final String title;
  final String? cover;
  final String? banner;
  final List<String> genres;
  final List<String> tags;
  final List<String> studios;
  final String? format;
  final double? score;
  final String? season;
  final int? year;
  final int? popularity;
  final MediaType type;
  final DateTime likedAt;
  final String? providerId;
  final String? sourceId;
  final MediaExternalIds externalIds;
  final List<String> directRecommendationIds;

  /// Full recommendation nodes captured when the user liked the media from a
  /// details screen. Empty when the like came from a surface without them.
  final List<UnifiedMedia> recommendations;

  const LikedAnime({
    required this.id,
    required this.title,
    this.cover,
    this.banner,
    this.genres = const [],
    this.tags = const [],
    this.studios = const [],
    this.format,
    this.score,
    this.season,
    this.year,
    this.popularity,
    this.type = MediaType.ANIME,
    required this.likedAt,
    this.providerId,
    this.sourceId,
    this.externalIds = const MediaExternalIds(),
    this.directRecommendationIds = const [],
    this.recommendations = const [],
  });

  factory LikedAnime.fromUnifiedMedia(UnifiedMedia media) {
    final recs = media.recommendations ?? const <UnifiedMedia>[];
    final directRecIds = <String>[];
    for (final rec in recs) {
      if (rec.id.isNotEmpty) {
        directRecIds.add(rec.id);
      }
    }

    return LikedAnime(
      id: media.id,
      title: media.title.availableTitle,
      cover: media.cover,
      banner: media.banner,
      genres: List<String>.from(media.genres ?? const []),
      // `UnifiedMedia.tags` is a List<MediaTag>; persist just the names so the
      // profile builder can key affinities by a stable string.
      tags:
          media.tags
              ?.map((t) => t.name)
              .where((name) => name.isNotEmpty)
              .toList() ??
          const [],
      studios: List<String>.from(media.studios ?? const []),
      format: media.format,
      score: media.score,
      season: media.season,
      year: media.year,
      popularity: media.popularity,
      type: media.type,
      likedAt: DateTime.now(),
      providerId: media.providerId,
      sourceId: media.sourceId,
      externalIds: media.externalIds,
      directRecommendationIds: directRecIds,
      recommendations: recs,
    );
  }

  /// All namespaced ids that can match this like across providers.
  Set<String> get identityKeys => MediaIdentity.keys(toUnifiedMedia());

  /// Older likes persisted before external ids were saved only have an
  /// unscoped numeric provider id. They are matched by id + title so they
  /// cannot collide with an unrelated title in another id namespace.
  bool get isLegacyUnscoped =>
      externalIds.isEmpty &&
      (sourceId == null || sourceId!.trim().isEmpty) &&
      !(providerId?.trim().toLowerCase().startsWith('tvm_') ?? false) &&
      !id.trim().toLowerCase().startsWith('tvm_');

  UnifiedMedia toUnifiedMedia() {
    return UnifiedMedia(
      id: id,
      type: type,
      title: MediaTitle(english: title, romaji: title),
      cover: cover,
      banner: banner,
      genres: genres,
      tags: tags
          .map((t) => MediaTag(id: t, name: t, category: 'General'))
          .toList(),
      studios: studios,
      format: format,
      score: score,
      season: season,
      year: year,
      popularity: popularity,
      providerId: providerId,
      sourceId: sourceId,
      externalIds: externalIds,
      recommendations: recommendations,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'cover': cover,
      'banner': banner,
      'genres': genres,
      'tags': tags,
      'studios': studios,
      'format': format,
      'score': score,
      'season': season,
      'year': year,
      'popularity': popularity,
      'type': type.name,
      'likedAt': likedAt.millisecondsSinceEpoch,
      'providerId': providerId,
      'sourceId': sourceId,
      'externalIds': externalIds.toMap(),
      'directRecommendationIds': directRecommendationIds,
      'recommendations': recommendations.map(_mediaToMap).toList(),
    };
  }

  factory LikedAnime.fromMap(Map<String, dynamic> map) {
    final recommendations =
        (map['recommendations'] as List?)
            ?.whereType<Map>()
            .map((m) => _mediaFromMap(Map<String, dynamic>.from(m)))
            .toList() ??
        const <UnifiedMedia>[];

    final rawDirectIds = List<String>.from(
      map['directRecommendationIds'] ?? const [],
    );
    final directIds = rawDirectIds.isNotEmpty
        ? rawDirectIds
        : recommendations.map((r) => r.id).where((id) => id.isNotEmpty).toList();

    return LikedAnime(
      id: map['id']?.toString() ?? '',
      title: map['title']?.toString() ?? '',
      cover: map['cover']?.toString(),
      banner: map['banner']?.toString(),
      genres: _stringList(map['genres']),
      tags: _stringList(map['tags']),
      studios: _stringList(map['studios']),
      format: map['format']?.toString(),
      score: (map['score'] as num?)?.toDouble(),
      season: map['season']?.toString(),
      year: (map['year'] as num?)?.toInt(),
      popularity: (map['popularity'] as num?)?.toInt(),
      type: MediaType.values.firstWhere(
        (t) => t.name == map['type'],
        orElse: () => MediaType.ANIME,
      ),
      likedAt: map['likedAt'] != null
          ? DateTime.fromMillisecondsSinceEpoch((map['likedAt'] as num).toInt())
          : DateTime.now(),
      providerId: map['providerId']?.toString(),
      sourceId: map['sourceId']?.toString(),
      externalIds: MediaExternalIds.fromMap(
        (map['externalIds'] as Map?)?.map(
          (key, value) => MapEntry(key.toString(), value),
        ),
      ),
      directRecommendationIds: directIds,
      recommendations: recommendations,
    );
  }

  String toJson() => jsonEncode(toMap());
  factory LikedAnime.fromJson(String source) =>
      LikedAnime.fromMap(jsonDecode(source) as Map<String, dynamic>);

  // ── JSON helpers ────────────────────────────────────────────────────────

  static List<String> _stringList(dynamic value) {
    if (value is! List) return const [];
    final result = <String>[];
    for (final item in value) {
      if (item is String) {
        if (item.isNotEmpty) result.add(item);
      } else if (item is Map) {
        final name = item['name']?.toString();
        if (name != null && name.isNotEmpty) result.add(name);
      }
    }
    return result;
  }

  static Map<String, dynamic> _mediaToMap(UnifiedMedia media) {
    return {
      'id': media.id,
      'type': media.type.name,
      'title': {
        'romaji': media.title.romaji,
        'english': media.title.english,
        'native': media.title.native,
      },
      'cover': media.cover,
      'banner': media.banner,
      'format': media.format,
      'score': media.score,
      'season': media.season,
      'year': media.year,
      'popularity': media.popularity,
      'providerId': media.providerId,
      'sourceId': media.sourceId,
      'externalIds': media.externalIds.toMap(),
      'genres': media.genres,
      'tags': media.tags?.map((t) => t.name).toList(),
      'studios': media.studios,
    };
  }

  static UnifiedMedia _mediaFromMap(Map<String, dynamic> map) {
    final titleMap = map['title'];
    MediaTitle title = const MediaTitle();
    if (titleMap is Map) {
      title = MediaTitle(
        romaji: titleMap['romaji']?.toString(),
        english: titleMap['english']?.toString(),
        native: titleMap['native']?.toString(),
      );
    } else if (titleMap != null) {
      title = MediaTitle(english: titleMap.toString(), romaji: titleMap.toString());
    }

    return UnifiedMedia(
      id: map['id']?.toString() ?? '',
      type: MediaType.values.firstWhere(
        (t) => t.name == map['type'],
        orElse: () => MediaType.ANIME,
      ),
      title: title,
      cover: map['cover']?.toString(),
      banner: map['banner']?.toString(),
      format: map['format']?.toString(),
      score: (map['score'] as num?)?.toDouble(),
      season: map['season']?.toString(),
      year: (map['year'] as num?)?.toInt(),
      popularity: (map['popularity'] as num?)?.toInt(),
      providerId: map['providerId']?.toString(),
      sourceId: map['sourceId']?.toString(),
      externalIds: MediaExternalIds.fromMap(
        (map['externalIds'] as Map?)?.map(
          (key, value) => MapEntry(key.toString(), value),
        ),
      ),
      genres: _stringList(map['genres']),
      tags: _stringList(
        map['tags'],
      ).map((t) => MediaTag(id: t, name: t, category: 'General')).toList(),
      studios: _stringList(map['studios']),
    );
  }
}

/// Returns true when [liked] refers to the same title as [media].
bool likedAnimeMatches(UnifiedMedia media, LikedAnime liked) {
  final keys = MediaIdentity.keys(media);
  if (liked.identityKeys.any(keys.contains)) return true;
  if (liked.isLegacyUnscoped && liked.id.trim() == media.id.trim()) {
    final a = MediaIdentity.normalizeTitle(liked.title);
    final b = MediaIdentity.normalizeTitle(media.title.availableTitle);
    return a.isNotEmpty && a == b;
  }
  return false;
}

/// Returns true when [media] is already in the liked [map], matching across
/// provider id namespaces as well as legacy unscoped likes.
bool isMediaLiked(Map<String, LikedAnime> map, UnifiedMedia media) {
  for (final liked in map.values) {
    if (likedAnimeMatches(media, liked)) return true;
  }
  return false;
}
