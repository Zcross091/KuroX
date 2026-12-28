import 'package:isar_community/isar.dart';
import 'package:shonenx/features/history/domain/models/watch_history_entry.dart';

class WatchHistoryRepository {
  final Isar _isar;

  WatchHistoryRepository(this._isar);

  Future<void> saveProgress(WatchHistoryEntry entry) async {
    if (entry.positionInMilliseconds < 5000) return;

    await _isar.writeTxn(() async {
      final existing = await _isar.watchHistoryEntrys
          .filter()
          .animeIdEqualTo(entry.animeId)
          .and()
          .episodeNumberEqualTo(entry.episodeNumber)
          .findFirst();

      // Guard: If an existing entry has substantial progress (> 60s)
      // and the incoming update is < 15s, prevent overwriting mature progress with startup noise.
      if (existing != null &&
          existing.positionInMilliseconds > 60000 &&
          entry.positionInMilliseconds < 15000) {
        return;
      }

      if (existing != null) {
        entry.id = existing.id;
      }

      await _isar.watchHistoryEntrys.put(entry);
    });
  }

  Future<WatchHistoryEntry?> getEntry(
    String animeId,
    double episodeNumber, {
    String? providerId,
    String? animeIdMal,
    bool isDub = false,
  }) async {
    final keys = _candidateKeys(animeId, providerId, animeIdMal, isDub);
    if (keys.isEmpty) return null;
    return _isar.watchHistoryEntrys
        .filter()
        .group((q) {
          var inner = q.animeIdEqualTo(keys.first);
          for (final key in keys.skip(1)) {
            inner = inner.or().animeIdEqualTo(key);
          }
          return inner;
        })
        .and()
        .episodeNumberEqualTo(episodeNumber)
        .findFirst();
  }

  static Set<String> _candidateKeys(
    String animeId,
    String? providerId,
    String? animeIdMal,
    bool isDub,
  ) {
    final ids = <String>{animeId};
    if (providerId != null && providerId.isNotEmpty) ids.add(providerId);
    if (animeIdMal != null && animeIdMal.isNotEmpty) ids.add(animeIdMal);
    return ids
        .map((id) => WatchHistoryEntry.animeIdForAudio(id, isDub: isDub))
        .toSet();
  }

  Future<void> deleteEntry(int id) async {
    await _isar.writeTxn(() async {
      await _isar.watchHistoryEntrys.delete(id);
    });
  }

  Future<void> deleteByAnimeId(String animeId) async {
    final base = WatchHistoryEntry.baseAnimeId(animeId);
    await _isar.writeTxn(() async {
      await _isar.watchHistoryEntrys
          .filter()
          .group(
            (q) => q
                .animeIdEqualTo(base)
                .or()
                .animeIdEqualTo(base + WatchHistoryEntry.dubSuffix),
          )
          .deleteAll();
    });
  }

  Future<void> deleteByAnimeIds(List<String> animeIds) async {
    if (animeIds.isEmpty) return;
    await _isar.writeTxn(() async {
      for (final animeId in animeIds) {
        await _isar.watchHistoryEntrys
            .filter()
            .animeIdEqualTo(animeId)
            .deleteAll();
      }
    });
  }

  Stream<List<WatchHistoryEntry>> watchHistory({int limit = 10}) {
    return _isar.watchHistoryEntrys
        .where()
        .sortByLastUpdatedDesc()
        .limit(limit)
        .watch(fireImmediately: true);
  }

  Stream<List<WatchHistoryEntry>> watchHistoryPerAnime({int limit = 10}) {
    return _isar.watchHistoryEntrys
        .where()
        .sortByLastUpdatedDesc()
        .distinctByAnimeId()
        .limit(limit)
        .watch(fireImmediately: true);
  }

  Stream<List<WatchHistoryEntry>> watchHistoryForAnime(
    String animeId, {
    String? providerId,
    String? animeIdMal,
    int? limit,
  }) {
    final base = WatchHistoryEntry.baseAnimeId(animeId);
    final ids = <String>{
      base,
      base + WatchHistoryEntry.dubSuffix,
      if (providerId != null && providerId.isNotEmpty)
        WatchHistoryEntry.baseAnimeId(providerId),
      if (providerId != null && providerId.isNotEmpty)
        WatchHistoryEntry.baseAnimeId(providerId) + WatchHistoryEntry.dubSuffix,
    }.toList();

    var query = _isar.watchHistoryEntrys.filter().group((q) {
      var inner = q.animeIdEqualTo(ids.first);
      for (final id in ids.skip(1)) {
        inner = inner.or().animeIdEqualTo(id);
      }
      if (providerId != null && providerId.isNotEmpty) {
        inner = inner.or().providerIdEqualTo(providerId);
      }
      if (animeIdMal != null && animeIdMal.isNotEmpty) {
        inner = inner.or().animeIdMalEqualTo(animeIdMal);
      }
      return inner;
    }).sortByLastUpdatedDesc();

    if (limit != null && limit > 0) {
      return query.limit(limit).watch(fireImmediately: true);
    }
    return query.watch(fireImmediately: true);
  }
}
