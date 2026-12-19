import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shonenx/features/player/domain/gesture_prefs.dart';
import 'package:shonenx/features/player/providers/player_prefs_provider.dart';
import 'package:shonenx/features/settings/presentation/widgets/settings_ui_components.dart';
import 'package:shonenx/shared/widgets/app_scaffold.dart';

/// Full-screen gesture customization for the video player.
///
/// Lets users adjust the active zones for volume (left) and brightness (right)
/// swipe gestures, plus the top/bottom/left/right dead margins that keep the
/// gesture areas away from UI overlays.
class GestureCustomizationScreen extends ConsumerWidget {
  const GestureCustomizationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(playerPrefsProvider.select((p) => p.gesturePrefs));
    final notifier = ref.read(playerPrefsProvider.notifier);

    return AppScaffold(
      title: 'Gesture Customization',
      body: ListView(
        padding: const EdgeInsets.only(bottom: 50),
        children: [
          const SizedBox(height: 8),

          // ── Live preview ──
          Center(
            child: _GestureLivePreview(prefs: prefs),
          ),

          const SizedBox(height: 24),

          // ── Margins ──
          _MarginSlider(
            title: 'Top Margin',
            subtitle: 'Distance from the top edge',
            value: prefs.topMargin,
            onChanged: (v) => notifier.updateGesturePrefs(
              prefs.copyWith(topMargin: v),
            ),
          ),
          _MarginSlider(
            title: 'Bottom Margin',
            subtitle: 'Distance from the bottom edge',
            value: prefs.bottomMargin,
            onChanged: (v) => notifier.updateGesturePrefs(
              prefs.copyWith(bottomMargin: v),
            ),
          ),
          _MarginSlider(
            title: 'Left Margin',
            subtitle: 'Distance from the left edge',
            value: prefs.leftMargin,
            onChanged: (v) => notifier.updateGesturePrefs(
              prefs.copyWith(leftMargin: v),
            ),
          ),
          _MarginSlider(
            title: 'Right Margin',
            subtitle: 'Distance from the right edge',
            value: prefs.rightMargin,
            onChanged: (v) => notifier.updateGesturePrefs(
              prefs.copyWith(rightMargin: v),
            ),
          ),

          const SizedBox(height: 24),

          // ── Gesture widths ──
          _MarginSlider(
            title: 'Left Zone Width',
            subtitle: 'Width of the left gesture area',
            value: prefs.leftWidth,
            onChanged: (v) => notifier.updateGesturePrefs(
              prefs.copyWith(leftWidth: v),
            ),
          ),
          _MarginSlider(
            title: 'Right Zone Width',
            subtitle: 'Width of the right gesture area',
            value: prefs.rightWidth,
            onChanged: (v) => notifier.updateGesturePrefs(
              prefs.copyWith(rightWidth: v),
            ),
          ),

          const SizedBox(height: 24),

          // ── Options ──
          SettingsSwitchTile(
            icon: Icons.touch_app_rounded,
            title: 'Enable Gestures',
            subtitle:
                'Allow swiping to seek, change volume, and brightness',
            value: prefs.enableGestures,
            onChanged: (val) => notifier.updateGesturePrefs(
              prefs.copyWith(enableGestures: val),
            ),
          ),
          SettingsSwitchTile(
            icon: Icons.swap_horiz_rounded,
            title: 'Swap Volume & Brightness',
            subtitle:
                'Place Volume on the left and Brightness on the right',
            value: prefs.swapVolumeAndBrightness,
            onChanged: (val) => notifier.updateGesturePrefs(
              prefs.copyWith(swapVolumeAndBrightness: val),
            ),
          ),
        ],
      ),
    );
  }
}

/// Live preview of the current gesture layout.
class _GestureLivePreview extends StatelessWidget {
  final GesturePrefs prefs;

  const _GestureLivePreview({required this.prefs});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return SizedBox(
      width: 320,
      height: 180,
      child: Container(
        decoration: BoxDecoration(
          color: cs.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(16),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Left gesture zone
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              width: 60,
              child: _ZoneLabel(
                cs: cs,
                icon: prefs.swapVolumeAndBrightness
                    ? Icons.volume_up_rounded
                    : Icons.light_mode_rounded,
                label: 'Left',
              ),
            ),
            // Right gesture zone
            Positioned(
              right: 0,
              top: 0,
              bottom: 0,
              width: 60,
              child: _ZoneLabel(
                cs: cs,
                icon: prefs.swapVolumeAndBrightness
                    ? Icons.light_mode_rounded
                    : Icons.volume_up_rounded,
                label: 'Right',
              ),
            ),
            // Center hint
            const Center(
              child: Text(
                'Swipe up/down on sides to adjust',
                style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ZoneLabel extends StatelessWidget {
  final ColorScheme cs;
  final IconData icon;
  final String label;

  const _ZoneLabel({
    required this.cs,
    required this.icon,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: cs.primary.withValues(alpha: 0.15),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20, color: cs.primary),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                color: cs.primary,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MarginSlider extends ConsumerWidget {
  final String title;
  final String subtitle;
  final double value;
  final ValueChanged<double> onChanged;

  const _MarginSlider({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  String _pct(double v) => '${(v * 100).round()}%';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            subtitle,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Slider(
            value: value.clamp(0.0, 0.35),
            min: 0.0,
            max: 0.35,
            divisions: 35,
            label: _pct(value),
            onChanged: onChanged,
          ),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              _pct(value),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
