import 'dart:convert';
import 'package:isar_community/isar.dart';
import 'package:shonenx/shared/models/unified_media.dart';
import 'package:shonenx/core/utils/swallowed_error.dart';

part 'library_entry.g.dart';

@collection
class LibraryEntry {
  Id id = Isar.autoIncrement;

  @Index(unique: true, replace: true, composite: [CompositeIndex('type')])
  late String providerId;

  @Index()
  late String title;
  late String cover;
  String? type;
  String? format;
  double? score;
  String? status;
  int? episodes;

  int episodesWatched = 0;
  DateTime addedAt = DateTime.now();
  DateTime updatedAt = DateTime.now();

  String? sourceType;
  String? sourceId;

  String? externalIdsJson;

  @ignore
  String? banner;

  @ignore
  String? description;

  @ignore
  int? year;

  // Metadata that the recommendation engine needs but that is not part of the
  // Isar schema. Persisting it in the existing `externalIdsJson` blob keeps
  // this codegen-free (the generated schema does not change) while still
  // surviving app restarts and backups.
  static const String _metaGenresKey = '__genres';
  static const String _metaStudiosKey = '__studios';

  Map<String, dynamic> _readMeta() {
    if (externalIdsJson == null || externalIdsJson!.isEmpty) {
      return <String, dynamic>{};
    }
    try {
      final decoded = jsonDecode(externalIdsJson!);
      if (decoded is Map) {
        return decoded.map(
          (key, value) => MapEntry(key.toString(), value),
        );
      }
    } catch (e, st) {
      logSwallowedError(e, st);
    }
    return <String, dynamic>{};
  }

  void _writeMeta(Map<String, dynamic> meta) {
    final filtered = Map<String, dynamic>.from(meta)
      ..removeWhere((_, value) => value == null);
    externalIdsJson = filtered.isEmpty ? null : jsonEncode(filtered);
  }

  List<String>? get genres {
    final raw = _readMeta()[_metaGenresKey];
    if (raw is List) {
      final values = raw
          .map((e) => e.toString())
          .where((e) => e.isNotEmpty)
          .toList();
      return values.isEmpty ? null : values;
    }
    if (raw is String && raw.isNotEmpty) {
      return raw.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    }
    return null;
  }

  set genres(List<String>? value) {
    final meta = _readMeta();
    final cleaned = value
        ?.map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (cleaned == null || cleaned.isEmpty) {
      meta.remove(_metaGenresKey);
    } else {
      meta[_metaGenresKey] = cleaned;
    }
    _writeMeta(meta);
  }

  List<String>? get studios {
    final raw = _readMeta()[_metaStudiosKey];
    if (raw is List) {
      final values = raw
          .map((e) => e.toString())
          .where((e) => e.isNotEmpty)
          .toList();
      return values.isEmpty ? null : values;
    }
    return null;
  }

  set studios(List<String>? value) {
    final meta = _readMeta();
    final cleaned = value
        ?.map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (cleaned == null || cleaned.isEmpty) {
      meta.remove(_metaStudiosKey);
    } else {
      meta[_metaStudiosKey] = cleaned;
    }
    _writeMeta(meta);
  }

  @ignore
  MediaExternalIds get externalIds {
    final meta = _readMeta();
    // Reserved recommendation metadata must never leak into external ids.
    meta.remove(_metaGenresKey);
    meta.remove(_metaStudiosKey);
    if (meta.isNotEmpty) {
      return MediaExternalIds.fromMap(meta);
    }
    return const MediaExternalIds();
  }

  set externalIds(MediaExternalIds ids) {
    final meta = _readMeta();
    meta.remove(_metaGenresKey);
    meta.remove(_metaStudiosKey);
    meta.addAll(ids.toMap());
    _writeMeta(meta);
  }

  UnifiedMedia toUnifiedMedia() {
    return UnifiedMedia(
      id: providerId,
      type: MediaType.values.firstWhere(
        (e) => e.id == type,
        orElse: () => MediaType.ANIME,
      ),
      providerId: providerId,
      externalIds: externalIds,
      cover: cover,
      banner: banner,
      description: description,
      genres: genres,
      studios: studios,
      year: year,
      score: score,
      title: MediaTitle(english: title),
      format: format,
      status: status,
      episodes: episodes,
    );
  }

  Map<String, dynamic> toBackupMap() => {
    'providerId': providerId,
    'title': title,
    'cover': cover,
    'type': type,
    'format': format,
    'score': score,
    'status': status,
    'episodes': episodes,
    'episodesWatched': episodesWatched,
    'addedAt': addedAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'sourceType': sourceType,
    'sourceId': sourceId,
    'externalIdsJson': externalIdsJson,
  };

  static LibraryEntry fromBackupMap(Map<String, dynamic> m) => LibraryEntry()
    ..providerId =
        (m['providerId'] ?? m['id'] ?? m['animeId'] ?? '').toString()
    ..title = (m['title'] ?? m['name'] ?? 'Unknown').toString()
    ..cover =
        (m['cover'] ?? m['coverImage'] ?? m['imageUrl'] ?? '').toString()
    ..type = m['type']?.toString()
    ..format = m['format']?.toString()
    ..score = (m['score'] is num)
        ? (m['score'] as num).toDouble()
        : double.tryParse(m['score']?.toString() ?? '')
    ..status = m['status']?.toString()
    ..episodes = (m['episodes'] is num)
        ? (m['episodes'] as num).toInt()
        : int.tryParse(m['episodes']?.toString() ?? '')
    ..episodesWatched = (m['episodesWatched'] is num)
        ? (m['episodesWatched'] as num).toInt()
        : (int.tryParse(m['episodesWatched']?.toString() ?? '') ?? 0)
    ..addedAt =
        DateTime.tryParse(m['addedAt'] as String? ?? '') ?? DateTime.now()
    ..updatedAt =
        DateTime.tryParse(m['updatedAt'] as String? ?? '') ?? DateTime.now()
    ..sourceType = m['sourceType']?.toString()
    ..sourceId = m['sourceId']?.toString()
    ..externalIdsJson = m['externalIdsJson']?.toString();
}
