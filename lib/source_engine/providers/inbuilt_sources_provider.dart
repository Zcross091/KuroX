import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:shonenx/source_engine/inbuilt_sources/hstream_source.dart';
import 'package:shonenx/source_engine/models/source_setting.dart';
import 'package:shonenx/shared/providers/storage_provider.dart';
import 'package:shonenx/source_engine/inbuilt_sources/mangadex_source.dart';
import 'package:shonenx/source_engine/inbuilt_sources/public_api_source.dart';
import 'package:shonenx/source_engine/providers/anime_source.dart';
import 'package:shonenx/source_engine/providers/manga_source.dart';

final inbuiltAnimeSourcesProvider = Provider<List<AnimeSource>>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  final sources = <AnimeSource>[PublicApiSource(), HstreamSource()];
  for (final source in sources) {
    if (source is! SourceConfigurable) continue;
    final configurable = source as SourceConfigurable;
    final prefix = 'source_setting_${source.sourceInfo.id}_';
    final settings = <String, dynamic>{};
    for (final key in prefs.getKeys()) {
      if (key.startsWith(prefix)) {
        settings[key.substring(prefix.length)] = prefs.get(key);
      }
    }
    if (settings.isNotEmpty) {
      configurable.applySettings(settings);
    }
  }
  return sources;
}, name: 'inbuiltAnimeSourcesProvider');

final inbuiltMangaSourcesProvider = Provider<List<MangaSource>>((ref) {
  return [
    MangaDexSource(),
  ];
}, name: 'inbuiltMangaSourcesProvider');

