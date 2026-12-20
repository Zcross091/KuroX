import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shonenx/l10n/app_localizations.dart';
import 'package:shonenx/l10n/app_localizations_zh.dart';

/// A custom [LocalizationsDelegate] that maps the `yue` (Cantonese) locale
/// to `zh-Hant` so that Flutter's built-in Material localizations work
/// correctly for Cantonese speakers who use the `yue` language tag.
class CantoneseLocalizationsDelegate
    extends LocalizationsDelegate<MaterialLocalizations> {
  const CantoneseLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => locale.languageCode == 'yue';

  @override
  Future<MaterialLocalizations> load(Locale locale) {
    // Map Cantonese to Traditional Chinese for all Material widgets.
    return GlobalMaterialLocalizations.delegate.load(
      const Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
    );
  }

  @override
  bool shouldReload(CantoneseLocalizationsDelegate old) => false;
}

/// Proxies [AppLocalizations] requests for the `yue` locale to
/// [AppLocalizationsZh] so generated app strings never resolve to null.
class CantoneseAppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const CantoneseAppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => locale.languageCode == 'yue';

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(AppLocalizationsZh());
  }

  @override
  bool shouldReload(CantoneseAppLocalizationsDelegate old) => false;
}

/// All localization delegates to pass to [MaterialApp.localizationsDelegates].
/// Includes the Cantonese shims plus the standard Flutter delegates.
const List<LocalizationsDelegate<dynamic>> kLocalizationDelegates = [
  CantoneseAppLocalizationsDelegate(),
  CantoneseLocalizationsDelegate(),
  GlobalMaterialLocalizations.delegate,
  GlobalWidgetsLocalizations.delegate,
  GlobalCupertinoLocalizations.delegate,
];

/// Supported locales for the app.
const kSupportedLocales = [
  Locale('en'), // English
  Locale('zh'), // Chinese (Traditional — used by Cantonese)
  Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'), // zh-Hant
  Locale('yue'), // Cantonese (proxied to zh-Hant via the delegates above)
];
