import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

/// A custom [LocalizationsDelegate] that maps the `yue` (Cantonese) locale
/// to `zh` so that Flutter's built-in localizations work correctly for
/// Cantonese speakers who use the `yue` language tag.
///
/// Flutter does not ship a `yue` locale, so this delegate acts as a shim,
/// proxying all calls to the standard `zh` (Traditional Chinese) locale.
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

/// All localization delegates to pass to [MaterialApp.localizationsDelegates].
/// Includes the Cantonese shim plus the standard Flutter delegates.
const kLocalizationDelegates = [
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
  Locale('yue'), // Cantonese (proxied to zh-Hant via the delegate above)
];
