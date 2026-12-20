import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shonenx/shared/providers/storage_provider.dart';

/// Represents a supported application interface language.
class AppLanguageInfo {
  final String code;
  final String nativeName;
  final String englishName;
  final bool isRtl;

  const AppLanguageInfo({
    required this.code,
    required this.nativeName,
    required this.englishName,
    this.isRtl = false,
  });

  Locale get locale => Locale(code);

  String get displayName => '$nativeName ($englishName)';
}

/// Languages that have translations shipped in lib/l10n.
const List<AppLanguageInfo> kSupportedAppLanguages = [
  AppLanguageInfo(code: 'en', nativeName: 'English', englishName: 'English'),
  AppLanguageInfo(
    code: 'zh',
    nativeName: '繁體中文',
    englishName: 'Traditional Chinese',
  ),
  AppLanguageInfo(code: 'yue', nativeName: '廣東話', englishName: 'Cantonese'),
];

AppLanguageInfo? appLanguageForLocale(Locale? locale) {
  if (locale == null) return null;
  for (final lang in kSupportedAppLanguages) {
    if (lang.code == locale.languageCode) return lang;
  }
  return null;
}

class AppLocaleNotifier extends Notifier<Locale?> {
  static const _keyLocale = 'app_locale_code';

  SharedPreferences get _storage => ref.read(sharedPreferencesProvider);

  @override
  Locale? build() {
    final storage = ref.watch(sharedPreferencesProvider);
    final savedCode = storage.getString(_keyLocale);
    if (savedCode == null || savedCode.isEmpty) return null;

    final matched = kSupportedAppLanguages.any((lang) => lang.code == savedCode);
    if (!matched) return null;

    return Locale(savedCode);
  }

  Future<void> setLocale(Locale? locale) async {
    state = locale;
    try {
      if (locale == null) {
        await _storage.remove(_keyLocale);
      } else {
        await _storage.setString(_keyLocale, locale.languageCode);
      }
    } catch (_) {
      // Persistence failure should not prevent switching language for this run.
    }
  }
}

final appLocaleProvider =
    NotifierProvider<AppLocaleNotifier, Locale?>(AppLocaleNotifier.new);
