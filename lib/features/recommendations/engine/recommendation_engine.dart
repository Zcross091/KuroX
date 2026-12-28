import 'package:shonenx/features/recommendations/domain/models/media_identity.dart';
import 'package:shonenx/features/recommendations/domain/models/recommendation_strings.dart';
import 'package:shonenx/features/recommendations/domain/models/recommended_anime.dart';
import 'package:shonenx/features/recommendations/domain/models/user_taste_profile.dart';
import 'package:shonenx/shared/models/unified_media.dart';

/// Multi-signal recommendation engine that ranks candidate anime/manga based
/// on the user's local taste profile (likes, library, watch history).
///
/// Scoring pipeline:
///   1. Direct seed bonus ("Because you liked X")
///   2. Genre affinity matching (positive + negative penalties, count-aware)
///   3. Tag affinity matching (themes, demographics)
///   4. Studio affinity bonus
///   5. Community quality multiplier (public rating)
///   6. Popularity signal
///   7. Recency bonus
///
/// The total is clamped to [RecommendedAnime.maxPossibleScore] so
/// `matchPercentage` and tiers stay meaningful no matter how many likes the
/// user has. Candidates are scored first, then deduplicated by identity and
/// normalized franchise title, preferring the highest score.
class RecommendationEngine {
  const RecommendationEngine();

  /// Direct "because you liked X" bonus.
  static const double seedBonus = 25.0;

  /// Minimum score for a non-seed recommendation. Keeps low-signal noise out
  /// of the feed while still allowing quality/popularity-only items through.
  static const double defaultMinScore = 5.0;

  /// Feed size cap. Enough for several rows without unbounded lists.
  static const int defaultLimit = 30;

  // Per-signal caps (count-aware).
  static const double _maxGenrePositive = 24.0;
  static const double _maxGenreNegative = -20.0;
  static const double _maxTagPositive = 12.0;
  static const double _maxTagNegative = -8.0;
  static const double _maxStudio = 8.0;

  /// Converts a 0–10 community score into the engine's 0–60 point scale.
  ///
  /// Used for cold-start feeds so a raw 8.4 averageScore is not treated as
  /// 8.4/60 (14%) on the recommendation card.
  static double coldStartScore(double? score) {
    final value = (score ?? 7.0).clamp(0.0, 10.0);
    return (value / 10.0 * RecommendedAnime.maxPossibleScore).clamp(
      0.0,
      RecommendedAnime.maxPossibleScore,
    );
  }

  /// Scores, deduplicates, and ranks candidate anime based on the user's
  /// taste profile. Returns a sorted list of [RecommendedAnime] with
  /// human-readable reasons.
  List<RecommendedAnime> rankCandidates({
    required UserTasteProfile profile,
    required List<UnifiedMedia> candidates,
    Map<String, String>? seedReasons,
    double minScore = defaultMinScore,
    int limit = defaultLimit,
  }) {
    if (candidates.isEmpty) return const [];

    final scoredList = <RecommendedAnime>[];

    for (final candidate in candidates) {
      if (candidate.id.isEmpty) continue;
      if (!_hasTitle(candidate)) continue;
      if (profile.isExcluded(candidate)) continue;

      final breakdown = <String, double>{};
      double score = 0.0;
      final matchingPositiveGenres = <String>[];
      final candidateGenres = candidate.genres ?? const <String>[];
      final candidateTags = candidate.tags ?? const <MediaTag>[];
      final candidateStudios = candidate.studios ?? const <String>[];

      // ─── 1. Direct Seed Recommendation Link ─────────────────────────
      String? seedReason;
      if (seedReasons != null) {
        seedReason = seedReasons[candidate.id];
        if (seedReason == null) {
          for (final key in MediaIdentity.keys(candidate)) {
            seedReason = seedReasons[key];
            if (seedReason != null) break;
          }
        }
      }
      final isDirectSeed = seedReason != null;
      if (isDirectSeed) {
        score += seedBonus;
        breakdown['Seed Match'] = seedBonus;
      }

      // ─── 2. Genre Affinity Scoring ──────────────────────────────────
      double positiveGenreScore = 0.0;
      double negativeGenreScore = 0.0;
      for (final genre in candidateGenres) {
        final affinity = profile.genreAffinities[genre] ?? 0.0;
        if (affinity > 0) {
          positiveGenreScore += affinity.clamp(0.0, 8.0);
          matchingPositiveGenres.add(genre);
        } else if (affinity < 0) {
          negativeGenreScore += affinity.clamp(-10.0, 0.0);
        }
      }
      final genreScore = (positiveGenreScore + negativeGenreScore).clamp(
        _maxGenreNegative,
        _maxGenrePositive,
      );
      if (genreScore != 0) {
        score += genreScore;
        breakdown['Genre Affinity'] = genreScore;
      }

      // ─── 3. Tag / Theme Affinity Scoring ────────────────────────────
      double tagScore = 0.0;
      for (final tag in candidateTags) {
        final tagName = tag.name;
        final affinity = profile.tagAffinities[tagName] ?? 0.0;
        tagScore += affinity.clamp(-2.0, 4.0);
      }
      tagScore = tagScore.clamp(_maxTagNegative, _maxTagPositive);
      if (tagScore != 0) {
        score += tagScore;
        breakdown['Theme Affinity'] = tagScore;
      }

      // ─── 4. Studio Affinity Bonus ───────────────────────────────────
      double studioScore = 0.0;
      for (final studio in candidateStudios) {
        final affinity = profile.studioAffinities[studio] ?? 0.0;
        studioScore += affinity.clamp(0.0, 4.0);
      }
      studioScore = studioScore.clamp(0.0, _maxStudio);
      if (studioScore > 0) {
        score += studioScore;
        breakdown['Studio Bonus'] = studioScore;
      }

      // ─── 5. Community Quality Multiplier ────────────────────────────
      final rawScore = (candidate.score ?? 7.0).clamp(0.0, 10.0);
      final qualityBonus = rawScore * 0.6; // 0–6 points
      score += qualityBonus;
      breakdown['Quality'] = qualityBonus;

      // ─── 6. Popularity Signal ───────────────────────────────────────
      final popularity = candidate.popularity ?? 0;
      if (popularity > 50000) {
        const popBonus = 2.0;
        score += popBonus;
        breakdown['Popularity'] = popBonus;
      } else if (popularity > 10000) {
        const popBonus = 1.0;
        score += popBonus;
        breakdown['Popularity'] = popBonus;
      }

      // ─── 7. Recency Bonus ──────────────────────────────────────────
      final year = candidate.year;
      if (year != null && year >= DateTime.now().year - 2) {
        const recencyBonus = 1.0;
        score += recencyBonus;
        breakdown['Recent Release'] = recencyBonus;
      }

      // Clamp the total to the shared ceiling.
      score = score.clamp(0.0, RecommendedAnime.maxPossibleScore);

      // Keep direct seeds even when their other signals are weak; otherwise
      // enforce the relevance threshold.
      if (!isDirectSeed && score < minScore) continue;

      // ─── Build Recommendation Reason ───────────────────────────────
      String reason;
      String? seedTitle;
      if (seedReason != null) {
        reason = seedReason;
        if (seedReason.startsWith(RecommendationStrings.seedPrefix)) {
          seedTitle = seedReason.substring(
            RecommendationStrings.seedPrefix.length,
          );
        }
      } else if (matchingPositiveGenres.isNotEmpty) {
        final topGenres = matchingPositiveGenres.take(2).join(' & ');
        reason = profile.signalStrength >= 0.5
            ? '${RecommendationStrings.topPickPrefix}$topGenres'
            : '${RecommendationStrings.matchesInterestPrefix}$topGenres';
      } else if (studioScore > 0 && candidateStudios.isNotEmpty) {
        reason = '${RecommendationStrings.studioPrefix}${candidateStudios.first}';
      } else {
        reason = RecommendationStrings.libraryFallback;
      }

      scoredList.add(
        RecommendedAnime(
          media: candidate,
          matchScore: score,
          reason: reason,
          matchingGenres: matchingPositiveGenres,
          isDirectSeed: isDirectSeed,
          seedTitle: seedTitle,
          scoreBreakdown: breakdown,
        ),
      );
    }

    // Sort descending by score. Ties are broken by id so the ordering is
    // deterministic across rebuilds (no random shuffle).
    scoredList.sort((a, b) {
      final byScore = b.matchScore.compareTo(a.matchScore);
      if (byScore != 0) return byScore;
      return a.media.id.compareTo(b.media.id);
    });

    // Deduplicate after scoring so the highest-scoring copy of a title wins.
    final result = <RecommendedAnime>[];
    final seenIdentityKeys = <String>{};
    final seenTitles = <String>{};

    for (final recommendation in scoredList) {
      final keys = MediaIdentity.keys(recommendation.media);
      if (keys.any(seenIdentityKeys.contains)) continue;

      final normalizedTitle = _normalizeTitle(
        recommendation.media.title.availableTitle,
      );
      if (normalizedTitle.isNotEmpty && seenTitles.contains(normalizedTitle)) {
        continue;
      }

      seenIdentityKeys.addAll(keys);
      if (normalizedTitle.isNotEmpty) seenTitles.add(normalizedTitle);
      result.add(recommendation);
      if (result.length >= limit) break;
    }

    // Never return an empty feed solely because every candidate fell under the
    // threshold; fall back to the best-scored items.
    if (result.isEmpty && scoredList.isNotEmpty) {
      return scoredList.take(limit).toList();
    }
    return result;
  }

  static bool _hasTitle(UnifiedMedia media) {
    bool valid(String? value) => value != null && value.trim().isNotEmpty;
    return valid(media.title.english) ||
        valid(media.title.romaji) ||
        valid(media.title.native);
  }

  /// Normalizes a title for franchise deduplication.
  /// Strips season numbers, "Part 2", "2nd Season", roman numerals and
  /// punctuation. Example: "Attack on Titan Season 2" → "attack on titan".
  String _normalizeTitle(String title) {
    var normalized = title.toLowerCase().trim();
    if (normalized.isEmpty || normalized == 'unknown') return '';

    normalized = normalized.replaceAll(RegExp(r'\(.*?\)'), ' ');
    normalized = normalized.replaceAll(
      RegExp(r'\b(season|part|cour)\s*\d+\b', caseSensitive: false),
      ' ',
    );
    normalized = normalized.replaceAll(
      RegExp(r'\b\d+(st|nd|rd|th)\s+season\b', caseSensitive: false),
      ' ',
    );
    normalized = normalized.replaceAll(
      RegExp(r'\b(the\s+)?final\s+season\b', caseSensitive: false),
      ' ',
    );
    normalized = normalized.replaceAll(
      RegExp(r'\b(ii|iii|iv|vi|vii|viii|ix|x)\b', caseSensitive: false),
      ' ',
    );
    normalized = normalized.replaceAll(RegExp(r'[^a-z0-9]+'), ' ');
    normalized = normalized.replaceAll(RegExp(r'\s+'), ' ').trim();
    return normalized;
  }
}
