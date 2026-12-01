import 'package:flutter_test/flutter_test.dart';
import 'package:shonenx/shared/models/unified_episode.dart';
import 'package:shonenx/shared/utils/season_resolver.dart';

void main() {
  group('inferSeasonFromTitles', () {
    test('reads "Season N" and short "SN" forms', () {
      expect(inferSeasonFromTitles(['Show Season 2']), 2);
      expect(inferSeasonFromTitles(['Show S3']), 3);
    });

    test('reads ordinal season forms', () {
      expect(inferSeasonFromTitles(['Show 4th Season']), 4);
    });

    test('reads a trailing number as a last resort', () {
      expect(inferSeasonFromTitles(['Some Show 5']), 5);
    });

    test('falls through to later titles', () {
      expect(
        inferSeasonFromTitles(['Untitled', null, 'Other Show S2']),
        2,
      );
    });

    test('ignores large numbers and titles without a season', () {
      expect(inferSeasonFromTitles(['Mob Psycho 100']), isNull);
      expect(inferSeasonFromTitles(['Show 86']), isNull);
      expect(inferSeasonFromTitles(['Frieren']), isNull);
      expect(inferSeasonFromTitles(const []), isNull);
    });
  });

  group('filterEpisodesBySeason', () {
    UnifiedEpisode episode(String id, double number, int? season) {
      return UnifiedEpisode(id: id, number: number, season: season);
    }

    test('keeps and sorts only the active season', () {
      final episodes = [
        episode('s2-2', 2, 2),
        episode('s1-3', 3, 1),
        episode('s2-1', 1, 2),
      ];

      final result = filterEpisodesBySeason(episodes, 2);
      expect(result.map((e) => e.id), ['s2-1', 's2-2']);
    });

    test('returns the original list when the season is unknown or empty', () {
      final episodes = [
        episode('s1-1', 1, 1),
        episode('movie', 1, null),
      ];

      expect(filterEpisodesBySeason(episodes, null), same(episodes));
      expect(filterEpisodesBySeason(episodes, 9), same(episodes));
    });
  });
}
