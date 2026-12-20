import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shonenx/features/tracking/domain/models/tracker_profile.dart';
import 'package:shonenx/features/tracking/domain/models/tracker_type.dart';
import 'package:shonenx/features/tracking/providers/tracker_profile_provider.dart';
import 'package:shonenx/shared/widgets/app_bottom_sheet.dart';

/// Editor for the local (offline) tracker profile.
/// Lets the user set a display name and optionally an avatar URL.
class LocalProfileEditor extends ConsumerStatefulWidget {
  const LocalProfileEditor({super.key});

  static Future<void> show(BuildContext context) {
    return AppBottomSheet.show(
      context: context,
      title: 'Edit Local Profile',
      useRootNavigator: true,
      child: const LocalProfileEditor(),
    );
  }

  @override
  ConsumerState<LocalProfileEditor> createState() => _LocalProfileEditorState();
}

class _LocalProfileEditorState extends ConsumerState<LocalProfileEditor> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _avatarCtrl;
  late final TextEditingController _bioCtrl;

  @override
  void initState() {
    super.initState();
    final profiles = ref.read(trackerProfileProvider);
    final existing = profiles[TrackerType.local];
    _nameCtrl = TextEditingController(text: existing?.username ?? '');
    _avatarCtrl = TextEditingController(text: existing?.avatarUrl ?? '');
    _bioCtrl = TextEditingController(text: existing?.bio ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _avatarCtrl.dispose();
    _bioCtrl.dispose();
    super.dispose();
  }

  void _save() {
    if (_nameCtrl.text.trim().isEmpty) return;
    final profile = TrackerProfile(
      id: 'local',
      username: _nameCtrl.text.trim(),
      avatarUrl: _avatarCtrl.text.trim().isEmpty
          ? null
          : _avatarCtrl.text.trim(),
      bio: _bioCtrl.text.trim().isEmpty ? null : _bioCtrl.text.trim(),
    );
    ref.read(trackerProfileProvider.notifier).saveProfile(
      TrackerType.local,
      profile,
    );
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Local profile saved')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.75,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Display Name *',
                hintText: 'Your username',
                filled: true,
              ),
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _avatarCtrl,
              decoration: const InputDecoration(
                labelText: 'Avatar URL (optional)',
                hintText: 'https://...',
                filled: true,
              ),
              keyboardType: TextInputType.url,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _bioCtrl,
              decoration: const InputDecoration(
                labelText: 'Bio (optional)',
                hintText: 'A short description',
                filled: true,
              ),
              maxLines: 3,
              textInputAction: TextInputAction.done,
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _save,
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
