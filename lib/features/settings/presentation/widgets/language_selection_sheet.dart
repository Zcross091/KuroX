import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shonenx/core/localization/l10n_extension.dart';
import 'package:shonenx/features/settings/presentation/widgets/settings_ui_components.dart';
import 'package:shonenx/shared/providers/locale_prefs_provider.dart';
import 'package:shonenx/shared/widgets/app_bottom_sheet.dart';

class LanguageSelectionSheet extends ConsumerWidget {
  const LanguageSelectionSheet({super.key});

  static Future<void> show(BuildContext context) {
    final l10n = context.l10n;
    return AppBottomSheet.show(
      context: context,
      title: l10n.language,
      titleIcon: Icons.translate_rounded,
      child: const LanguageSelectionSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeLocale = ref.watch(appLocaleProvider);
    final l10n = context.l10n;

    return ListView(
      shrinkWrap: true,
      physics: const BouncingScrollPhysics(),
      children: [
        SettingsSelectionTile(
          leading: Icon(
            activeLocale == null
                ? Icons.check_circle_rounded
                : Icons.circle_outlined,
            color: activeLocale == null
                ? Theme.of(context).colorScheme.primary
                : Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          title: l10n.systemDefault,
          subtitle: l10n.followSystemLanguage,
          isSelected: activeLocale == null,
          onSelect: () {
            ref.read(appLocaleProvider.notifier).setLocale(null);
            Navigator.of(context).pop();
          },
        ),
        const SizedBox(height: 4),
        ...kSupportedAppLanguages.map((lang) {
          final isSelected = activeLocale?.languageCode == lang.code;
          return SettingsSelectionTile(
            leading: Icon(
              isSelected ? Icons.check_circle_rounded : Icons.circle_outlined,
              color: isSelected
                  ? Theme.of(context).colorScheme.primary
                  : Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            title: lang.nativeName,
            subtitle: lang.englishName,
            isSelected: isSelected,
            onSelect: () {
              ref.read(appLocaleProvider.notifier).setLocale(lang.locale);
              Navigator.of(context).pop();
            },
          );
        }),
      ],
    );
  }
}
