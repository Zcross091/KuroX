import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shonenx/features/tracking/domain/models/tracker_type.dart';
import 'package:shonenx/features/tracking/providers/tracker_profile_provider.dart';
import 'package:shonenx/shared/widgets/app_bottom_sheet.dart';

/// Bottom sheet with actions for a connected tracker (unlink, refresh).
class ProfileActionDialog extends ConsumerWidget {
  final TrackerType trackerType;
  final VoidCallback? onUnlink;
  final VoidCallback? onRefresh;

  const ProfileActionDialog({
    super.key,
    required this.trackerType,
    this.onUnlink,
    this.onRefresh,
  });

  static Future<void> show(
    BuildContext context, {
    required TrackerType trackerType,
    VoidCallback? onUnlink,
    VoidCallback? onRefresh,
  }) {
    return AppBottomSheet.show(
      context: context,
      title: '${trackerType.displayName} Actions',
      useRootNavigator: true,
      child: ProfileActionDialog(
        trackerType: trackerType,
        onUnlink: onUnlink,
        onRefresh: onRefresh,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          leading: Icon(Icons.refresh_rounded, color: cs.primary),
          title: const Text('Refresh Profile'),
          subtitle: const Text('Re-fetch your profile data'),
          onTap: () {
            Navigator.of(context).pop();
            onRefresh?.call();
          },
        ),
        const Divider(height: 1),
        ListTile(
          leading: Icon(Icons.link_off_rounded, color: cs.error),
          title: const Text('Unlink Account'),
          subtitle: Text(
            'Disconnect ${trackerType.displayName} from KuroX',
          ),
          onTap: () {
            Navigator.of(context).pop();
            _confirmUnlink(context, ref);
          },
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  void _confirmUnlink(BuildContext context, WidgetRef ref) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Unlink ${trackerType.displayName}?'),
        content: Text(
          'Your local progress will be preserved but KuroX will stop syncing with ${trackerType.displayName}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              ref.read(trackerProfileProvider.notifier).removeProfile(trackerType);
              onUnlink?.call();
            },
            child: const Text('Unlink'),
          ),
        ],
      ),
    );
  }
}
