import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shonenx/core/localization/l10n_extension.dart';
import 'package:shonenx/core/shell/shell_models.dart';
import 'package:shonenx/core/shell/shell_modules.dart';
import 'package:shonenx/core/shell/shell_prefs_provider.dart';
import 'package:shonenx/shared/widgets/app_bottom_sheet.dart';

/// Full-screen editor that lets the user toggle and reorder navigation modules.
class ShellModulesEditor extends ConsumerStatefulWidget {
  const ShellModulesEditor({super.key});

  static Future<void> show(BuildContext context) {
    return AppBottomSheet.show(
      context: context,
      title: context.l10n.moduleEditor,
      useRootNavigator: true,
      child: const ShellModulesEditor(),
    );
  }

  @override
  ConsumerState<ShellModulesEditor> createState() => _ShellModulesEditorState();
}

class _ShellModulesEditorState extends ConsumerState<ShellModulesEditor> {
  late List<ShellModuleSlot> _slots;

  @override
  void initState() {
    super.initState();
    final saved = ref.read(shellPrefsProvider).modules;
    _slots = saved.isNotEmpty
        ? List.from(saved)
        : List.from(kDefaultModuleSlots);
  }

  void _save() {
    ref.read(shellPrefsProvider.notifier).update(
          (s) => s.copyWith(modules: List.unmodifiable(_slots)),
        );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l10n = context.l10n;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Text(
            l10n.shellModuleEditorHint,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
          ),
        ),
        Flexible(
          child: ReorderableListView.builder(
            shrinkWrap: true,
            physics: const ClampingScrollPhysics(),
            buildDefaultDragHandles: false,
            itemCount: _slots.length,
            onReorder: (oldIndex, newIndex) {
              setState(() {
                if (newIndex > oldIndex) newIndex--;
                final item = _slots.removeAt(oldIndex);
                _slots.insert(newIndex, item);
              });
              _save();
            },
            itemBuilder: (context, i) {
              final slot = _slots[i];
              return ListTile(
                key: ValueKey(slot.type),
                leading: Icon(shellModuleIcon(slot.type)),
                title: Text(slot.type.label),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Switch(
                      value: slot.visible,
                      onChanged: (v) {
                        setState(() {
                          _slots[i] = slot.copyWith(visible: v);
                        });
                        _save();
                      },
                    ),
                    const SizedBox(width: 8),
                    Semantics(
                      button: true,
                      label: '${l10n.reorder} ${slot.type.label}',
                      child: Tooltip(
                        message: '${l10n.reorder} ${slot.type.label}',
                        child: ReorderableDragStartListener(
                          index: i,
                          child: const Padding(
                            padding: EdgeInsets.all(4),
                            child: Icon(Icons.drag_handle_rounded),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: FilledButton.tonalIcon(
            onPressed: () {
              setState(() {
                _slots = List.from(kDefaultModuleSlots);
              });
              _save();
            },
            icon: const Icon(Icons.refresh_rounded),
            label: Text(l10n.resetToDefault),
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}
