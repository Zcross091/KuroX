import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shonenx/core/shell/shell_models.dart';
import 'package:shonenx/core/shell/shell_modules_editor.dart';
import 'package:shonenx/core/shell/shell_prefs_provider.dart';
import 'package:shonenx/core/shell/shell_theme.dart';
import 'package:shonenx/shared/models/ui_style_enums.dart';
import 'package:shonenx/shared/widgets/app_scaffold.dart';

class ShellCustomizerScreen extends ConsumerWidget {
  const ShellCustomizerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(shellPrefsProvider);
    final notifier = ref.read(shellPrefsProvider.notifier);
    final cs = Theme.of(context).colorScheme;

    return AppScaffold(
      title: 'Shell Customizer',
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 12),
        children: [
          // ── Style Picker ─────────────────────────────────────────────────
          _SectionHeader('Navigation Style'),
          SizedBox(
            height: 110,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: ShellStyle.values.map((style) {
                final active = prefs.style == style;
                return Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: GestureDetector(
                    onTap: () => notifier.setStyle(style),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeOutCubic,
                      width: 110,
                      decoration: BoxDecoration(
                        color: active
                            ? cs.primaryContainer
                            : cs.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: active
                              ? cs.primary
                              : cs.outlineVariant.withValues(alpha: 0.4),
                          width: active ? 2 : 1,
                        ),
                      ),
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            _styleIcon(style),
                            size: 22,
                            color: active ? cs.primary : cs.onSurfaceVariant,
                          ),
                          const Spacer(),
                          Text(
                            style.displayName,
                            style: Theme.of(context)
                                .textTheme
                                .labelMedium
                                ?.copyWith(
                                  fontWeight: active
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: active
                                      ? cs.onPrimaryContainer
                                      : cs.onSurfaceVariant,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),

          const SizedBox(height: 8),

          // ── Preset Gallery ───────────────────────────────────────────────
          _SectionHeader('Quick Presets'),
          SizedBox(
            height: 72,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: kBuiltinShellPresets.map((preset) {
                return Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: ActionChip(
                    label: Text(preset.name),
                    tooltip: preset.description,
                    onPressed: () => notifier.applyPreset(preset),
                  ),
                );
              }).toList(),
            ),
          ),

          const SizedBox(height: 8),

          // ── Options ──────────────────────────────────────────────────────
          _SectionHeader('Options'),
          SwitchListTile(
            title: const Text('Show Labels'),
            subtitle: const Text('Display text labels next to icons'),
            value: prefs.showLabels,
            onChanged: notifier.setShowLabels,
          ),
          SwitchListTile(
            title: const Text('Show Download Button'),
            subtitle: const Text('Quick access to active downloads'),
            value: prefs.showDownloadButton,
            onChanged: notifier.setShowDownloadButton,
          ),
          SwitchListTile(
            title: const Text('Blur Background'),
            subtitle: const Text('Apply backdrop blur to the navigation bar'),
            value: prefs.blurBackground,
            onChanged: notifier.setBlurBackground,
          ),

          // Bar Opacity
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Bar Opacity — ${(prefs.barOpacity * 100).round()}%',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                Slider(
                  value: prefs.barOpacity,
                  min: 0.4,
                  max: 1.0,
                  divisions: 12,
                  onChanged: notifier.setBarOpacity,
                ),
              ],
            ),
          ),

          // ── Island Anchor ────────────────────────────────────────────────
          if (prefs.style == ShellStyle.island) ...[
            _SectionHeader('Island Anchor'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SegmentedButton<IslandAnchor>(
                segments: const [
                  ButtonSegment(
                    value: IslandAnchor.bottom,
                    label: Text('Bottom'),
                    icon: Icon(Icons.vertical_align_bottom_rounded),
                  ),
                  ButtonSegment(
                    value: IslandAnchor.left,
                    label: Text('Left'),
                    icon: Icon(Icons.align_horizontal_left_rounded),
                  ),
                  ButtonSegment(
                    value: IslandAnchor.right,
                    label: Text('Right'),
                    icon: Icon(Icons.align_horizontal_right_rounded),
                  ),
                ],
                selected: {prefs.islandAnchor},
                onSelectionChanged: (sel) =>
                    notifier.setIslandAnchor(sel.first),
              ),
            ),
            const SizedBox(height: 8),
          ],

          // ── Module Editor ────────────────────────────────────────────────
          _SectionHeader('Navigation Modules'),
          ListTile(
            leading: const Icon(Icons.reorder_rounded),
            title: const Text('Edit Modules'),
            subtitle: const Text(
              'Reorder or hide navigation tabs',
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => ShellModulesEditor.show(context),
          ),

          const Divider(height: 32),

          // ── Reset ────────────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: OutlinedButton.icon(
              onPressed: () {
                notifier.reset();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Shell reset to default')),
                );
              },
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Reset to Default'),
            ),
          ),

          const SizedBox(height: 40),
        ],
      ),
    );
  }

  IconData _styleIcon(ShellStyle style) => switch (style) {
    ShellStyle.classic => Icons.navigation_rounded,
    ShellStyle.minimal => Icons.radio_button_checked_rounded,
    ShellStyle.frosted => Icons.blur_on_rounded,
    ShellStyle.material => Icons.dashboard_customize_rounded,
    ShellStyle.island => Icons.crop_free_rounded,
    ShellStyle.sidebar => Icons.view_sidebar_rounded,
    ShellStyle.hidden => Icons.visibility_off_outlined,
  };
}

class _SectionHeader extends StatelessWidget {
  final String text;
  const _SectionHeader(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Theme.of(context).colorScheme.primary,
              letterSpacing: 0.5,
            ),
      ),
    );
  }
}
