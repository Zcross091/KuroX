import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shonenx/core/localization/l10n_extension.dart';
import 'package:shonenx/core/shell/shell_models.dart';
import 'package:shonenx/core/shell/shell_modules_editor.dart';
import 'package:shonenx/core/shell/shell_prefs_provider.dart';
import 'package:shonenx/shared/widgets/app_scaffold.dart';
import 'package:shonenx/core/utils/motion.dart';

class ShellCustomizerScreen extends ConsumerWidget {
  const ShellCustomizerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final prefs = ref.watch(shellPrefsProvider);
    final notifier = ref.read(shellPrefsProvider.notifier);
    final cs = Theme.of(context).colorScheme;

    void maybeHaptic() {
      if (prefs.enableHaptics) {
        HapticFeedback.selectionClick();
      }
    }

    return AppScaffold(
      title: l10n.shellCustomizer,
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 12),
        children: [
          // ── Style Picker ─────────────────────────────────────────────────
          _SectionHeader(l10n.navigationStyle),
          SizedBox(
            height: 110,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: ShellStyle.values.map((style) {
                final active = prefs.style == style;
                return Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: Semantics(
                    button: true,
                    selected: active,
                    label: style.displayName,
                    child: Tooltip(
                      message: style.displayName,
                      child: AnimatedContainer(
                        duration: Motion.duration(context, const Duration(milliseconds: 250)),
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
                        child: Material(
                          type: MaterialType.transparency,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            focusColor: cs.primary.withValues(alpha: 0.15),
                            onTap: () {
                              maybeHaptic();
                              notifier.setStyle(style);
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    _styleIcon(style),
                                    size: 22,
                                    color: active
                                        ? cs.primary
                                        : cs.onSurfaceVariant,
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
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),

          const SizedBox(height: 8),

          // ── Preset Gallery ───────────────────────────────────────────────
          _SectionHeader(l10n.quickPresets),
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
                    onPressed: () {
                      maybeHaptic();
                      notifier.applyPreset(preset);
                    },
                  ),
                );
              }).toList(),
            ),
          ),

          const SizedBox(height: 8),

          // ── Options ──────────────────────────────────────────────────────
          _SectionHeader(l10n.options),
          SwitchListTile(
            title: Text(l10n.shellShowLabels),
            subtitle: Text(l10n.shellShowLabelsSubtitle),
            value: prefs.showLabels,
            onChanged: notifier.setShowLabels,
          ),
          SwitchListTile(
            title: Text(l10n.shellShowDownload),
            subtitle: Text(l10n.shellShowDownloadSubtitle),
            value: prefs.showDownloadButton,
            onChanged: notifier.setShowDownloadButton,
          ),
          SwitchListTile(
            title: Text(l10n.shellBlurBackground),
            subtitle: Text(l10n.shellBlurBackgroundSubtitle),
            value: prefs.blurBackground,
            onChanged: notifier.setBlurBackground,
          ),
          SwitchListTile(
            title: Text(l10n.shellHaptics),
            subtitle: Text(l10n.shellHapticsSubtitle),
            value: prefs.enableHaptics,
            onChanged: (v) {
              notifier.setEnableHaptics(v);
              if (v) HapticFeedback.selectionClick();
            },
          ),

          // Bar Opacity
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${l10n.shellBarOpacity} — ${(prefs.barOpacity * 100).round()}%',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                Slider(
                  value: prefs.barOpacity,
                  min: 0.4,
                  max: 1.0,
                  divisions: 12,
                  label: '${(prefs.barOpacity * 100).round()}%',
                  semanticFormatterCallback: (value) =>
                      '${(value * 100).round()}%',
                  onChanged: notifier.setBarOpacity,
                ),
              ],
            ),
          ),

          // ── Island Anchor ────────────────────────────────────────────────
          if (prefs.style == ShellStyle.island) ...[
            _SectionHeader(l10n.islandAnchor),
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
                onSelectionChanged: (sel) {
                  maybeHaptic();
                  notifier.setIslandAnchor(sel.first);
                },
              ),
            ),
            const SizedBox(height: 8),
          ],

          // ── Module Editor ────────────────────────────────────────────────
          _SectionHeader(l10n.navigationModules),
          ListTile(
            leading: const Icon(Icons.reorder_rounded),
            title: Text(l10n.shellEditModules),
            subtitle: Text(l10n.shellEditModulesSubtitle),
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
                  SnackBar(content: Text(l10n.shellResetDone)),
                );
              },
              icon: const Icon(Icons.refresh_rounded),
              label: Text(l10n.resetToDefault),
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
