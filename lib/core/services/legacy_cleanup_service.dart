import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shonenx/core/utils/app_logger.dart';
import 'package:shonenx/shared/providers/storage_provider.dart';

/// Cleans up data formats and directories from older app versions that are no
/// longer used. Each cleanup task is idempotent and guarded by a completed-flag
/// in [SharedPreferences] so it only runs once per installation.
class LegacyCleanupService {
  static final _log = AppLogger.scope('LegacyCleanupService');

  final SharedPreferences _prefs;

  LegacyCleanupService(this._prefs);

  /// Run all cleanup tasks asynchronously. Safe to call on every app launch —
  /// already-completed tasks are skipped immediately.
  Future<void> runAll() async {
    await Future.wait([
      _cleanupOldDslProviders(),
      _cleanupOldExtensionCache(),
      _cleanupObsoletePrefsKeys(),
    ]);
  }

  // ---------------------------------------------------------------------------
  // Task 1 — Remove old DSL providers directory
  // ---------------------------------------------------------------------------
  static const _dslCleanedKey = 'legacy_cleanup_dsl_providers_v1';

  Future<void> _cleanupOldDslProviders() async {
    if (_prefs.getBool(_dslCleanedKey) == true) return;

    try {
      final dir = await getApplicationDocumentsDirectory();
      final dslDir =
          Platform.isAndroid || Platform.isIOS || Platform.isMacOS
          ? Directory(p.join(dir.path, 'dsl_providers'))
          : Directory(p.join(dir.path, 'KuroX', 'dsl_providers'));

      if (await dslDir.exists()) {
        await dslDir.delete(recursive: true);
        _log.i('Deleted old dsl_providers directory: ${dslDir.path}');
      }

      await _prefs.setBool(_dslCleanedKey, true);
    } catch (e, st) {
      _log.w('DSL providers cleanup failed (non-fatal)', e, st);
    }
  }

  // ---------------------------------------------------------------------------
  // Task 2 — Remove stale extension cache from pre-bridge-rewrite
  // ---------------------------------------------------------------------------
  static const _extCacheCleanedKey = 'legacy_cleanup_ext_cache_v1';

  Future<void> _cleanupOldExtensionCache() async {
    if (_prefs.getBool(_extCacheCleanedKey) == true) return;

    try {
      final dir = await getApplicationDocumentsDirectory();
      final candidates = [
        Directory(p.join(dir.path, 'extension_cache')),
        Directory(p.join(dir.path, 'KuroX', 'extension_cache')),
        Directory(p.join(dir.path, 'ext_cache')),
      ];

      for (final candidate in candidates) {
        if (await candidate.exists()) {
          await candidate.delete(recursive: true);
          _log.i('Deleted old extension cache: ${candidate.path}');
        }
      }

      await _prefs.setBool(_extCacheCleanedKey, true);
    } catch (e, st) {
      _log.w('Extension cache cleanup failed (non-fatal)', e, st);
    }
  }

  // ---------------------------------------------------------------------------
  // Task 3 — Remove obsolete SharedPreferences keys
  // ---------------------------------------------------------------------------
  static const _prefsCleanedKey = 'legacy_cleanup_prefs_v1';

  /// Keys that existed in older versions and are no longer read.
  static const _obsoleteKeys = [
    'discovery_mode_v1',      // replaced by discovery_active_sources
    'player_engine_v1',       // replaced by media_kit_prefs
    'subtitle_use_custom',    // replaced by subtitle_prefs engineMode field
    'nav_bar_island_enabled', // replaced by shell_prefs
    'home_layout_v1',         // replaced by home_layout_data
    'theme_data_v1',          // replaced by app_theme_data
  ];

  Future<void> _cleanupObsoletePrefsKeys() async {
    if (_prefs.getBool(_prefsCleanedKey) == true) return;

    try {
      for (final key in _obsoleteKeys) {
        if (_prefs.containsKey(key)) {
          await _prefs.remove(key);
          _log.i('Removed obsolete prefs key: $key');
        }
      }
      await _prefs.setBool(_prefsCleanedKey, true);
    } catch (e, st) {
      _log.w('Prefs cleanup failed (non-fatal)', e, st);
    }
  }
}

// ---------------------------------------------------------------------------
// Riverpod provider
// ---------------------------------------------------------------------------

final legacyCleanupServiceProvider = Provider<LegacyCleanupService>((ref) {
  return LegacyCleanupService(ref.read(sharedPreferencesProvider));
});
