import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shonenx/features/tracking/domain/models/tracker_profile.dart';
import 'package:shonenx/features/tracking/domain/models/tracker_type.dart';
import 'package:shonenx/features/tracking/presentation/profile/profile_action_dialog.dart';
import 'package:shonenx/features/tracking/presentation/profile/profile_overview.dart';
import 'package:url_launcher/url_launcher.dart';

/// A self-contained panel showing a tracker's connected profile.
/// Used both inside [ProfileScreen] and inline in the tracking settings.
class ProfilePanel extends ConsumerWidget {
  final TrackerType trackerType;
  final TrackerProfile profile;
  final VoidCallback? onUnlink;
  final VoidCallback? onRefresh;

  const ProfilePanel({
    super.key,
    required this.trackerType,
    required this.profile,
    this.onUnlink,
    this.onRefresh,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Banner ────────────────────────────────────────────────────────
          if (profile.bannerUrl != null)
            ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
              child: CachedNetworkImage(
                imageUrl: profile.bannerUrl!,
                height: 100,
                fit: BoxFit.cover,
                errorWidget: (_, __, ___) =>
                    Container(height: 100, color: cs.primaryContainer),
              ),
            ),

          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Avatar + Name ───────────────────────────────────────────
                Row(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: cs.primaryContainer,
                      backgroundImage: profile.avatarUrl != null
                          ? CachedNetworkImageProvider(profile.avatarUrl!)
                          : null,
                      child: profile.avatarUrl == null
                          ? Text(
                              profile.username.isNotEmpty
                                  ? profile.username[0].toUpperCase()
                                  : '?',
                              style: tt.titleLarge,
                            )
                          : null,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            profile.username,
                            style: tt.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Row(
                            children: [
                              trackerType.getIconWidget(
                                size: 14,
                                color: cs.primary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                trackerType.displayName,
                                style: tt.labelSmall?.copyWith(
                                  color: cs.primary,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => ProfileActionDialog.show(
                        context,
                        trackerType: trackerType,
                        onUnlink: onUnlink,
                        onRefresh: onRefresh,
                      ),
                      icon: const Icon(Icons.more_vert_rounded),
                      tooltip: 'Actions',
                    ),
                  ],
                ),

                // ── Bio ─────────────────────────────────────────────────────
                if (profile.bio != null && profile.bio!.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    profile.bio!,
                    style: tt.bodySmall?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],

                const SizedBox(height: 14),

                // ── Stats ───────────────────────────────────────────────────
                ProfileOverview(profile: profile),

                // ── Open Profile ────────────────────────────────────────────
                if (profile.profileUrl != null) ...[
                  const SizedBox(height: 10),
                  TextButton.icon(
                    onPressed: () => launchUrl(
                      Uri.parse(profile.profileUrl!),
                      mode: LaunchMode.externalApplication,
                    ),
                    icon: const Icon(Icons.open_in_new_rounded, size: 16),
                    label: Text('Open on ${trackerType.displayName}'),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
