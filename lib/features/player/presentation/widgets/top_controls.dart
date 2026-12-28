import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shonenx/core/utils/formatting.dart';
import 'package:shonenx/features/player/engine/video_engine.dart';
import 'package:shonenx/features/player/presentation/widgets/keyboard_shortcuts_sheet.dart';
import 'package:shonenx/features/player/providers/player_controller.dart';
import 'package:shonenx/features/player/providers/video_engine_provider.dart';
import 'package:shonenx/features/player/domain/player_mode.dart';
import 'package:shonenx/features/settings/presentation/widgets/subtitle_settings_sheet.dart';
import 'package:shonenx/features/settings/presentation/widgets/subtitle_translation_settings_sheet.dart';
import 'package:shonenx/shared/widgets/app_bottom_sheet.dart';
import 'package:shonenx/shared/widgets/app_dialog.dart';
import 'package:shonenx/shared/models/video_stream.dart';
import 'package:shonenx/features/player/syncplay/presentation/syncplay_sheet.dart';
import 'package:shonenx/core/utils/motion.dart';

class TopControls extends ConsumerWidget {
  final bool showControls;
  final PlayerMode mode;
  final VideoEngine engine;
  final PlayerState playerState;
  final PlayerController controller;
  final VoidCallback onBack;
  final VoidCallback? onComments;

  const TopControls({
    super.key,
    required this.showControls,
    required this.mode,
    required this.engine,
    required this.playerState,
    required this.controller,
    required this.onBack,
    this.onComments,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mediaQuery = MediaQuery.of(context);
    final isCompact = mediaQuery.size.width < 500;

    final actionButtons = [
      if (mode is PlayerModeOnline && playerState.qualities.length > 1) ...[
        _buildQualityButton(
          qualityText: playerState.activeQuality?.resolution ?? 'Auto',
          onTap: () {
            AppBottomSheet.showSelector<VideoStream>(
              context: context,
              title: 'Select Quality',
              items: playerState.qualities,
              selectedValue: playerState.activeQuality,
              itemLabel: (s) => s.displayQuality,
              onChanged: (v) {
                controller.changeQuality(v);
              },
            );
          },
        ),
        const SizedBox(width: 6),
      ],
      if (mode is PlayerModeOnline && onComments != null) ...[
        _buildActionIcon(icon: Icons.comment_outlined, onTap: onComments!),
        const SizedBox(width: 6),
      ],
      if (mode is PlayerModeOnline) ...[
        _buildActionIcon(
          icon: Icons.group_rounded,
          onTap: () {
            showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (context) => const SyncPlaySheet(),
            );
          },
        ),
        const SizedBox(width: 6),
      ],
      _buildActionIcon(
        icon: switch (ref.watch(
          videoEngineStateProvider.select((s) => s.fit),
        )) {
          BoxFit.contain => Icons.fit_screen_rounded,
          BoxFit.cover => Icons.aspect_ratio_rounded,
          _ => Icons.fullscreen_exit_rounded,
        },
        onTap: () {
          ref.read(videoEngineStateProvider.notifier).cycleFit();
          final newFit = ref.read(videoEngineStateProvider).fit;
          final label = switch (newFit) {
            BoxFit.contain => 'Fit Screen (Contain)',
            BoxFit.cover => 'Fill Screen (Cover)',
            _ => 'Stretch (Fill)',
          };
          ScaffoldMessenger.of(context).clearSnackBars();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Video Fit: $label'),
              duration: const Duration(milliseconds: 1200),
              behavior: SnackBarBehavior.floating,
            ),
          );
        },
      ),
      const SizedBox(width: 6),
      _buildActionIcon(
        icon: Icons.keyboard_alt_outlined,
        onTap: () => KeyboardShortcutsSheet.show(context),
      ),
      const SizedBox(width: 6),
      _buildActionIcon(
        icon: Icons.camera_alt_outlined,
        onTap: () async {
          final result = await ref
              .read(playerControllerProvider.notifier)
              .takeAndShareScreenshot();
          if (context.mounted && result.message != 'Save cancelled') {
            ScaffoldMessenger.of(context).clearSnackBars();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(result.message),
                behavior: SnackBarBehavior.floating,
                duration: const Duration(seconds: 3),
              ),
            );
          }
        },
      ),
      const SizedBox(width: 6),
      _buildActionIcon(
        icon: Icons.tune_rounded,
        onTap: () => _showPlayerOptionsMenu(context),
      ),
      const SizedBox(width: 6),
      if (engine.buildSettingsView(context) != null)
        _buildActionIcon(
          icon: Icons.video_settings_outlined,
          onTap: () {
            showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              useSafeArea: true,
              builder: (context) => engine.buildSettingsView(context)!,
            );
          },
        ),
    ];

    final titleColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          mode is PlayerModeOnline
              ? (mode as PlayerModeOnline).media.title.availableTitle
              : (mode as PlayerModeOffline).title ?? 'Local Media',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w700,
            letterSpacing: 1,
            shadows: [
              Shadow(
                offset: Offset(0, 1),
                blurRadius: 4.0,
                color: Colors.black54,
              ),
            ],
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 2),
        Text(
          playerState.activeEpisode?.title ??
              'Episode ${formatEpisodeNumber(playerState.activeEpisode?.number) ?? (mode is PlayerModeOffline ? 'Offline File' : 'N/A')}',
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 13,
            fontWeight: FontWeight.w500,
            shadows: [
              Shadow(
                offset: Offset(0, 1),
                blurRadius: 4.0,
                color: Colors.black54,
              ),
            ],
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );

    return AnimatedPositioned(
      duration: Motion.duration(context, Durations.medium2),
      curve: Curves.fastEaseInToSlowEaseOut,
      top: showControls ? 0 : -100,
      left: 0,
      right: 0,
      child: AnimatedOpacity(
        duration: Motion.duration(context, Durations.short4),
        opacity: showControls ? 1 : 0,
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.3),
                        Colors.black,
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(
                bottom: 40,
                top: 20,
                left: 10,
                right: 10,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      _buildActionIcon(
                        icon: Icons.arrow_back_ios_new_rounded,
                        onTap: onBack,
                      ),
                      const SizedBox(width: 6),
                      Expanded(child: titleColumn),
                      if (!isCompact) ...[
                        const SizedBox(width: 6),
                        ...actionButtons,
                      ],
                    ],
                  ),
                  if (isCompact) ...[
                    const SizedBox(height: 12),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: actionButtons,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showPlayerOptionsMenu(BuildContext context) {
    AppBottomSheet.show(
      context: context,
      title: 'Player Options',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: Icon(
              Icons.subtitles_outlined,
              color: Theme.of(context).colorScheme.primary,
            ),
            title: const Text(
              'Subtitle Customization',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              'Adjust font, colors, size, and background',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 12,
              ),
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            onTap: () {
              Navigator.of(context).pop();
              showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                constraints: const BoxConstraints(maxWidth: double.infinity),
                builder: (context) => const SubtitleSettingsSheet(),
              );
            },
          ),
          const SizedBox(height: 4),
          ListTile(
            leading: Icon(
              Icons.translate_rounded,
              color: Theme.of(context).colorScheme.primary,
            ),
            title: const Text(
              'Subtitle Translation',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              'AI & Cloud engines, multi-provider fallback & offline caching',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 12,
              ),
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            onTap: () {
              Navigator.of(context).pop();
              SubtitleTranslationSettingsSheet.show(context);
            },
          ),
          const SizedBox(height: 4),
          ListTile(
            leading: Icon(
              Icons.speed_rounded,
              color: Theme.of(context).colorScheme.primary,
            ),
            title: const Text(
              'Playback Speed',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              playerState.playbackSpeed == 1.0
                  ? 'Normal (1.0x)'
                  : '${playerState.playbackSpeed}x',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 12,
              ),
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            onTap: () {
              Navigator.of(context).pop();
              AppBottomSheet.showSelector<double>(
                context: context,
                title: 'Playback Speed',
                items: const [0.25, 0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0],
                selectedValue: playerState.playbackSpeed,
                itemLabel: (speed) =>
                    speed == 1.0 ? 'Normal (1.0x)' : '${speed}x',
                onChanged: (speed) {
                  controller.changeSpeed(speed);
                },
              );
            },
          ),
          ListTile(
            leading: Icon(
              Icons.tune_rounded,
              color: Theme.of(context).colorScheme.primary,
            ),
            title: const Text(
              'Custom Speed',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              'Fine-tune between 0.25x and 3.0x',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 12,
              ),
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            onTap: () async {
              Navigator.of(context).pop();
              final speed = await AppDialog.show<double>(
                context: context,
                title: 'Custom Playback Speed',
                child: _CustomSpeedDialog(
                  initialSpeed: playerState.playbackSpeed,
                ),
              );
              if (speed != null) controller.changeSpeed(speed);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildActionIcon({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(8.0),
        child: Icon(icon, color: Colors.white, size: 24),
      ),
    );
  }

  Widget _buildQualityButton({
    required String qualityText,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              qualityText.toUpperCase(),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(
              Icons.keyboard_arrow_down_rounded,
              color: Colors.white70,
              size: 6,
            ),
          ],
        ),
      ),
    );
  }
}

/// Dialog used by the "Custom Speed" menu entry.
///
/// Closes with the selected speed, or `null` when cancelled.
class _CustomSpeedDialog extends StatefulWidget {
  final double initialSpeed;

  const _CustomSpeedDialog({required this.initialSpeed});

  @override
  State<_CustomSpeedDialog> createState() => _CustomSpeedDialogState();
}

class _CustomSpeedDialogState extends State<_CustomSpeedDialog> {
  static const double _minSpeed = 0.25;
  static const double _maxSpeed = 3.0;

  late final TextEditingController _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: _formatSpeed(widget.initialSpeed),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _formatSpeed(double speed) {
    var text = speed.toStringAsFixed(2);
    text = text.replaceFirst(RegExp(r'0+$'), '');
    text = text.replaceFirst(RegExp(r'\.$'), '');
    return text;
  }

  void _submit() {
    final parsed = double.tryParse(_controller.text.trim().replaceAll(',', '.'));
    if (parsed == null) {
      setState(() => _error = 'Enter a number, for example 1.25');
      return;
    }
    // Round to the nearest 0.05 so the value stays readable.
    final rounded = (parsed * 20).round() / 20.0;
    if (rounded < _minSpeed || rounded > _maxSpeed) {
      setState(() => _error = 'Speed must be between 0.25x and 3.0x');
      return;
    }
    Navigator.of(context).pop(rounded);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
          decoration: InputDecoration(
            labelText: 'Playback speed',
            hintText: '1.25',
            suffixText: 'x',
            errorText: _error,
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: _submit,
              child: Text(
                'Apply',
                style: TextStyle(color: theme.colorScheme.onPrimary),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
