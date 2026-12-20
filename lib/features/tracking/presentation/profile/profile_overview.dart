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

    final rows = <Widget>[];
    for (var i = 0; i < stats.length; i += 2) {
      if (rows.isNotEmpty) rows.add(const SizedBox(height: 8));
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: stats[i]),
              const SizedBox(width: 8),
              Expanded(
                child: i + 1 < stats.length
                    ? stats[i + 1]
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      );
    }

    return Column(mainAxisSize: MainAxisSize.min, children: rows);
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
      final days = (profile.minutesWatched! / 60 / 24).toStringAsFixed(1);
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
