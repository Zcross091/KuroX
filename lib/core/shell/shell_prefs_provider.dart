import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shonenx/core/shell/shell_models.dart';
import 'package:shonenx/core/utils/app_logger.dart';
import 'package:shonenx/core/utils/swallowed_error.dart';
import 'package:shonenx/shared/providers/storage_provider.dart';
import 'package:shonenx/shared/providers/ui_prefs_provider.dart';

class ShellPrefsNotifier extends Notifier<ShellPrefsState> {
  static const _key = 'shell_preferences';
  static final _log = AppLogger.scope('ShellPrefsNotifier');
  Timer? _debounce;

  @override
  ShellPrefsState build() {
    ref.onDispose(() => _debounce?.cancel());

    final prefs = ref.read(sharedPreferencesProvider);
    final raw = prefs.getString(_key);
    if (raw != null) {
      try {
        return ShellPrefsState.fromJson(raw);
      } catch (e, st) {
        logSwallowedError(e, st);
      }
    }

    // Migrate/inherit the legacy uiPrefs.navBarStyle until shell preferences
    // are explicitly saved.
    final legacyStyle = ref.read(uiPrefsProvider).navBarStyle;
    return ShellPrefsState(style: _fromLegacyStyle(legacyStyle));
  }

  static ShellStyle _fromLegacyStyle(NavBarStyle style) => switch (style) {
    NavBarStyle.classic => ShellStyle.classic,
    NavBarStyle.minimal => ShellStyle.minimal,
    NavBarStyle.frosted => ShellStyle.frosted,
    NavBarStyle.material => ShellStyle.material,
  };

  void update(ShellPrefsState Function(ShellPrefsState) updater) {
    state = updater(state);
    _save();
  }

  void setStyle(ShellStyle style) => update((s) => s.copyWith(style: style));

  void setShowLabels(bool v) => update((s) => s.copyWith(showLabels: v));

  void setShowDownloadButton(bool v) =>
      update((s) => s.copyWith(showDownloadButton: v));

  void setEnableHaptics(bool v) => update((s) => s.copyWith(enableHaptics: v));

  void setBlurBackground(bool v) =>
      update((s) => s.copyWith(blurBackground: v));

  void setBarOpacity(double v) => update((s) => s.copyWith(barOpacity: v));

  void setIslandAnchor(IslandAnchor anchor) =>
      update((s) => s.copyWith(islandAnchor: anchor));

  void applyPreset(ShellStylePreset preset) {
    state = preset.config;
    _save();
  }

  void reset() {
    _debounce?.cancel();
    const defaults = ShellPrefsState();
    state = defaults;
    // Persist the defaults instead of deleting the key. Removing it would make
    // the next build() fall back to the stale legacy uiPrefs.navBarStyle and
    // re-migrate the old style.
    unawaited(_persist(defaults.toJson()));
    if (ref.read(uiPrefsProvider).navBarStyle != NavBarStyle.classic) {
      ref.read(uiPrefsProvider.notifier).updateNavBarStyle(NavBarStyle.classic);
    }
  }

  void _save() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      unawaited(_persist(state.toJson()));
    });
  }

  Future<void> _persist(String encoded) async {
    try {
      final ok = await ref
          .read(sharedPreferencesProvider)
          .setString(_key, encoded);
      if (!ok) {
        _log.w('Failed to save shell preferences (setString returned false)');
      }
    } catch (e, st) {
      logSwallowedError(e, st);
    }
  }
}

final shellPrefsProvider =
    NotifierProvider<ShellPrefsNotifier, ShellPrefsState>(
  ShellPrefsNotifier.new,
);
