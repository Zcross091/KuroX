import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shonenx/features/tracking/domain/models/tracker_profile.dart';
import 'package:shonenx/features/tracking/domain/models/tracker_type.dart';
import 'package:shonenx/features/tracking/providers/tracker_profile_provider.dart';
import 'package:shonenx/shared/widgets/app_scaffold.dart';
import 'package:shonenx/shared/widgets/frosted_card.dart';

/// Debug screen for viewing tracker profile bios and metadata.
///
/// Shows the stored profile (bio, stats, favorites, last synced) for each
/// connected tracker. Useful for debugging profile fetch and sync issues.
class TrackerBioDebugScreen extends ConsumerWidget {
  const TrackerBioDebugScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profiles = ref.watch(trackerProfileProvider);

    final connectedTypes = TrackerType.values.where(
      (t) => t == TrackerType.local || profiles.containsKey(t),
    ).toList();

    return AppScaffold(
      title: 'Tracker Bio Debug',
      body: ListView(
        padding: const EdgeInsets.only(bottom: 50),
        children: [
          if (connectedTypes.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'No trackers connected.\n'
                  'Go to Settings → Tracking to link an account.',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ...connectedTypes.map(
            (type) => _TrackerBioCard(type: type, profile: profiles[type]),
          ),
        ],
      ),
    );
  }
}

/// Card showing debug info for a single tracker profile.
class _TrackerBioCard extends ConsumerWidget {
  final TrackerType type;
  final TrackerProfile? profile;

  const _TrackerBioCard({required this.type, required this.profile});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    // Not connected — show placeholder
    if (profile == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: FrostedCard(
          radius: 12,
          blurSigma: 6,
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              type.getIconWidget(size: 32, color: cs.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      type.displayName,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Not connected',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: cs.onSurfaceVariant,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.link_off_rounded,
                color: cs.onSurfaceVariant,
              ),
            ],
          ),
        ),
      );
    }

    final p = profile!;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: FrostedCard(
        radius: 12,
        blurSigma: 6,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                type.getIconWidget(size: 32, color: cs.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        type.displayName,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        'User: ${p.username}',
                        style: theme.textTheme.bodyMedium,
                      ),
                      if (p.profileUrl != null)
                        Text(
                          'Profile: ${p.profileUrl}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: cs.primary,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Bio
            if (p.bio != null && p.bio!.isNotEmpty) ...[
              Text(
                'Bio',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: cs.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  p.bio!,
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Stats row
            Row(
              children: [
                _StatChip(
                  label: 'Anime',
                  value: p.animeCount?.toString() ?? '—',
                  cs: cs,
                ),
                _StatChip(
                  label: 'Episodes',
                  value: p.episodesWatched?.toString() ?? '—',
                  cs: cs,
                ),
                _StatChip(
                  label: 'Minutes',
                  value: p.minutesWatched?.toString() ?? '—',
                  cs: cs,
                ),
                _StatChip(
                  label: 'Mean Score',
                  value: p.meanScore != null
                      ? p.meanScore!.toStringAsFixed(1)
                      : '—',
                  cs: cs,
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Manga stats
            Row(
              children: [
                _StatChip(
                  label: 'Manga',
                  value: p.mangaCount?.toString() ?? '—',
                  cs: cs,
                ),
                _StatChip(
                  label: 'Chapters',
                  value: p.chaptersRead?.toString() ?? '—',
                  cs: cs,
                ),
                _StatChip(
                  label: 'Favorites',
                  value: p.favorites?.length.toString() ?? '—',
                  cs: cs,
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Status counts
            if (p.statusCounts != null && p.statusCounts!.isNotEmpty)
              ...[
                Text(
                  'Status Counts',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: cs.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: p.statusCounts!.entries.map(
                    (e) => Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: cs.primaryContainer.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${e.key}: ${e.value}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ).toList(),
                ),
                const SizedBox(height: 16),
              ],

            // Raw data
            _RawDataTile(title: 'Raw Profile Data', data: p.toMap()),
          ],
        ),
      ),
    );
  }
}

/// Small stat chip.
class _StatChip extends StatelessWidget {
  final String label;
  final String value;
  final ColorScheme cs;

  const _StatChip({
    required this.label,
    required this.value,
    required this.cs,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          color: cs.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                color: cs.onSurfaceVariant,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Raw key/value data tile.
class _RawDataTile extends StatelessWidget {
  final String title;
  final Map<String, dynamic> data;

  const _RawDataTile({required this.title, required this.data});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    final entries = data.entries.toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
            color: cs.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: cs.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: entries.map(
              (e) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 120,
                      child: Text(
                        e.key,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontFamily: 'monospace',
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        e.value.toString(),
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontFamily: 'monospace',
                          color: cs.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ).toList(),
          ),
        ),
      ],
    );
  }
}
