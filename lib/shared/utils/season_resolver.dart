import 'package:shonenx/shared/models/unified_episode.dart';

/// Best-effort inference of a season number from the titles of a media item.
///
/// Only small, explicit season numbers are accepted: a title ending in a large
/// number (for example "Mob Psycho 100") is almost never a season indicator.
/// Callers should additionally check that the inferred season exists in the
/// episode list before using it.
int? inferSeasonFromTitles(Iterable<String?> titles) {
  final patterns = [
    RegExp(r'\b(?:season|s)\s*0*(\d+)\b', caseSensitive: false),
    RegExp(r'\b(\d+)(?:st|nd|rd|th)\s+season\b', caseSensitive: false),
    RegExp(r'\s0*(\d+)\s*$'),
  ];

  for (final raw in titles) {
    final title = raw?.trim();
    if (title == null || title.isEmpty) continue;

    for (final pattern in patterns) {
      final match = pattern.firstMatch(title);
      if (match == null) continue;
      final season = int.tryParse(match.group(1) ?? '');
      if (season != null && season > 0 && season <= 50) return season;
    }
  }
  return null;
}

/// Keeps only episodes from [activeSeason], sorted by episode number.
///
/// Returns [episodes] unchanged when the season has no episodes (or is
/// unknown), so a malformed episode list never empties the player queue.
List<UnifiedEpisode> filterEpisodesBySeason(
  List<UnifiedEpisode> episodes,
  int? activeSeason,
) {
  if (activeSeason == null) return episodes;

  final filtered = episodes.where((e) => e.season == activeSeason).toList();
  if (filtered.isEmpty) return episodes;

  filtered.sort((a, b) => a.number.compareTo(b.number));
  return filtered;
}
