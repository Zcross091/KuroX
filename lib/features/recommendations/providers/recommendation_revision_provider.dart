import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Lightweight revision counter used to invalidate recommendation state from
/// write paths that are not Riverpod-aware (library repository, local tracker,
/// playback progress, backup restore).
///
/// The taste profile and the cloud-library snapshot watch this provider, so a
/// single bump is enough to recompute the feed.
class RecommendationRevisionNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void bump() {
    state = state + 1;
  }
}

final recommendationRevisionProvider =
    NotifierProvider<RecommendationRevisionNotifier, int>(
      RecommendationRevisionNotifier.new,
    );

extension RecommendationRevisionRef on Ref {
  void bumpRecommendationRevision() {
    read(recommendationRevisionProvider.notifier).bump();
  }
}
