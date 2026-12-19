import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shonenx/features/tracking/domain/models/tracker_type.dart';
import 'package:shonenx/features/tracking/presentation/profile/local_profile_editor.dart';
import 'package:shonenx/features/tracking/presentation/profile/profile_panel.dart';
import 'package:shonenx/features/tracking/providers/tracker_profile_provider.dart';
import 'package:shonenx/features/tracking/providers/tracker_registry.dart';
import 'package:shonenx/shared/widgets/app_scaffold.dart';

/// Full-page screen showing all connected tracker profiles in one place.
/// Reachable from Settings > Tracking > "View Profiles".
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profiles = ref.watch(trackerProfileProvider);

    // Show all tracker types that have a profile, plus local always.
    final trackers = TrackerType.values.where((t) {
      if (t == TrackerType.local) return true;
      return profiles.containsKey(t);
    }).toList();

    return AppScaffold(
      title: 'Tracker Profiles',
      body: trackers.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'No trackers linked yet.\nGo to Settings → Tracking to connect an account.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.symmetric(vertical: 12),
              children: trackers.map((type) {
                final profile = profiles[type];

                if (type == TrackerType.local && profile == null) {
                  // Show a card to set up the local profile
                  return Card(
                    margin: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: ListTile(
                      leading: type.getIconWidget(size: 28),
                      title: const Text('Local Profile'),
                      subtitle: const Text('Tap to set up a local display name'),
                      trailing: const Icon(Icons.edit_rounded),
                      onTap: () => LocalProfileEditor.show(context),
                    ),
                  );
                }

                if (profile == null) return const SizedBox.shrink();

                return ProfilePanel(
                  trackerType: type,
                  profile: profile,
                  onUnlink: () {
                    ref
                        .read(trackerProfileProvider.notifier)
                        .removeProfile(type);
                  },
                  onRefresh: () => _refreshProfile(context, ref, type),
                );
              }).toList(),
            ),
    );
  }

  Future<void> _refreshProfile(
    BuildContext context,
    WidgetRef ref,
    TrackerType type,
  ) async {
    try {
      final tracker = TrackerRegistry.createTracker(type, ref);
      if (!await tracker.isAuthenticated) return;
      // Attempt to fetch the profile via the remote tracker contract
      // ignore: avoid_dynamic_calls
      final dynamic remoteTracker = tracker;
      final newProfile = await remoteTracker.fetchProfile();
      ref.read(trackerProfileProvider.notifier).saveProfile(type, newProfile);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${type.displayName} profile refreshed')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to refresh: $e')),
        );
      }
    }
  }
}
