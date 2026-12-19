import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shonenx/core/shell/shell_models.dart';
import 'package:shonenx/core/utils/swallowed_error.dart';
import 'package:shonenx/shared/providers/storage_provider.dart';

class ShellPrefsNotifier extends Notifier<ShellPrefsState> {
  static const _key = 'shell_preferences';
  Timer? _debounce;

  @override
  ShellPrefsState build() {
    final prefs = ref.read(sharedPreferencesProvider);
    final raw = prefs.getString(_key);
    if (raw != null) {
      try {
        return ShellPrefsState.fromJson(raw);
      } catch (e, st) {
        logSwallowedError(e, st);
      }
    }
    return const ShellPrefsState();
  }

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
    state = const ShellPrefsState();
    ref.read(sharedPreferencesProvider).remove(_key);
  }

  void _save() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      try {
        ref.read(sharedPreferencesProvider).setString(_key, state.toJson());
      } catch (e, st) {
        logSwallowedError(e, st);
      }
    });
  }
}

final shellPrefsProvider =
    NotifierProvider<ShellPrefsNotifier, ShellPrefsState>(
  ShellPrefsNotifier.new,
);
