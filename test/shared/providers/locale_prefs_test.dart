import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shonenx/shared/providers/locale_prefs_provider.dart';

void main() {
  test('appLanguageForLocale maps supported and unsupported locales', () {
    expect(appLanguageForLocale(null), isNull);
    expect(appLanguageForLocale(const Locale('en'))?.code, 'en');
    expect(appLanguageForLocale(const Locale('zh'))?.code, 'zh');
    expect(appLanguageForLocale(const Locale('yue'))?.code, 'yue');
    expect(appLanguageForLocale(const Locale('fr')), isNull);
  });

  test('kSupportedAppLanguages covers all generated app locales', () {
    final codes = kSupportedAppLanguages.map((l) => l.code).toSet();
    expect(codes, containsAll(<String>['en', 'zh', 'yue']));
  });
}
