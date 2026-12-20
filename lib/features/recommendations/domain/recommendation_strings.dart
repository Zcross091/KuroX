/// User-facing recommendation copy collected in one place so it can be wired
/// to the app's localization layer without hunting through the engine.
///
/// These are plain constants (not ARB entries) to keep this change
/// localization-neutral while still giving the UI a single source of truth.
class RecommendationStrings {
  const RecommendationStrings._();

  static const String seedPrefix = 'Because you liked ';
  static const String topPickPrefix = 'Top pick for your taste in ';
  static const String matchesInterestPrefix = 'Matches your interest in ';
  static const String studioPrefix = 'From a studio you enjoy: ';
  static const String libraryFallback =
      'Recommended based on your library activity';
  static const String coldStartReason =
      'Trending recommendation to get you started';
  static const String emptyFeedTitle = 'Personalize Your Recommendations';
  static const String emptyFeedBody =
      'Tap the heart or set a status on any title to train your recommendations.';
  static const String feedTitle = 'Recommended For You';
  static const String likesUpdated = 'Recommendations updated';
  static const String removedFromLikes = 'Removed from Likes';
  static const String addedToLikes = 'Added to Likes';
}
