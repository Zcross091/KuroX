import 'package:flutter/material.dart';
import 'package:shonenx/features/tracking/domain/models/tracker_profile.dart';
import 'package:shonenx/features/tracking/presentation/profile/profile_item_tile.dart';

/// Stats grid displayed inside the profile panel.
class ProfileOverview extends StatelessWidget {
  final TrackerProfile profile;

  const ProfileOverview({super.key, required this.profile});

  @override
  Widget build(BuildContext context) {
    final stats = _buildStats();
    if (stats.isEmpty) return const SizedBox.shrink();

    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 2.6,
      children: stats,
    );
  }

  List<Widget> _buildStats() {
    final items = <Widget>[];

    if (profile.animeCount != null) {
      items.add(ProfileItemTile(
        label: 'Anime',
        value: '${profile.animeCount}',
        icon: Icons.movie_filter_outlined,
      ));
    }
    if (profile.episodesWatched != null) {
      items.add(ProfileItemTile(
        label: 'Episodes',
        value: '${profile.episodesWatched}',
        icon: Icons.play_circle_outline_rounded,
      ));
    }
    if (profile.minutesWatched != null) {
      final hours = (profile.minutesWatched! / 60).round();
      final days = (hours / 24).toStringAsFixed(1);
      items.add(ProfileItemTile(
        label: 'Days Watched',
        value: days,
        icon: Icons.access_time_rounded,
      ));
    }
    if (profile.meanScore != null) {
      items.add(ProfileItemTile(
        label: 'Mean Score',
        value: profile.meanScore!.toStringAsFixed(1),
        icon: Icons.star_rounded,
      ));
    }
    if (profile.mangaCount != null) {
      items.add(ProfileItemTile(
        label: 'Manga',
        value: '${profile.mangaCount}',
        icon: Icons.menu_book_outlined,
      ));
    }
    if (profile.chaptersRead != null) {
      items.add(ProfileItemTile(
        label: 'Chapters Read',
        value: '${profile.chaptersRead}',
        icon: Icons.bookmark_outline_rounded,
      ));
    }

    return items;
  }
}
