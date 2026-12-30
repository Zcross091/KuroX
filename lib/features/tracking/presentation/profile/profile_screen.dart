import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shonenx/features/auth/providers/auth_provider.dart';
import 'package:shonenx/features/tracking/domain/models/tracker_type.dart';
import 'package:shonenx/features/tracking/engine/remote_tracker.dart';
import 'package:shonenx/features/tracking/presentation/profile/local_profile_editor.dart';
import 'package:shonenx/features/tracking/presentation/profile/profile_panel.dart';
import 'package:shonenx/features/tracking/providers/tracker_profile_provider.dart';
import 'package:shonenx/features/tracking/providers/tracker_registry.dart';
import 'package:shonenx/shared/widgets/app_scaffold.dart';

/// Full-page screen showing all connected tracker profiles in one place.
/// Reachable from Settings > Tracking > "View Tracker Profiles".
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  static Future<void> open(
    BuildContext context, {
    TrackerType? trackerType,
  }) {
    return Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (_) => const ProfileScreen(),
      ),
    );
  }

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
                  onUnlink: () => _unlinkProfile(context, ref, type),
                  onRefresh: type == TrackerType.local
                      ? null
                      : () => _refreshProfile(context, ref, type),
                );
              }).toList(),
            ),
    );
  }

  RemoteTracker? _findRemoteTracker(WidgetRef ref, TrackerType type) {
    if (type == TrackerType.local) return null;
    final trackers = ref.read(availableTrackersProvider);
    for (final tracker in trackers) {
      if (tracker.type == type && tracker is RemoteTracker) {
        return tracker;
      }
    }
    return null;
  }

  Future<void> _unlinkProfile(
    BuildContext context,
    WidgetRef ref,
    TrackerType type,
  ) async {
    try {
      if (type == TrackerType.local) {
        ref.read(trackerProfileProvider.notifier).removeProfile(type);
        return;
      }
      final remoteTracker = _findRemoteTracker(ref, type);
      if (remoteTracker != null) {
        await ref.read(authTokensProvider.notifier).logout(remoteTracker);
      } else {
        ref.read(trackerProfileProvider.notifier).removeProfile(type);
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to unlink ${type.displayName}: $e')),
        );
      }
    }
  }

  Future<void> _refreshProfile(
    BuildContext context,
    WidgetRef ref,
    TrackerType type,
  ) async {
    try {
      final remoteTracker = _findRemoteTracker(ref, type);
      if (remoteTracker == null || !await remoteTracker.isAuthenticated) return;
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
