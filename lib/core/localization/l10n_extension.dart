import 'package:flutter/material.dart';
import 'package:shonenx/l10n/app_localizations.dart';

extension L10nContextX on BuildContext {
  /// Quick accessor for generated [AppLocalizations].
  AppLocalizations get l10n => AppLocalizations.of(this)!;
}
