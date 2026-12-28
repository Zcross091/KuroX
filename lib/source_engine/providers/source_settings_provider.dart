import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shonenx/shared/providers/storage_provider.dart';
import 'package:shonenx/source_engine/adapters/base_source_adapter.dart';
import 'package:shonenx/source_engine/models/source_setting.dart';
import 'package:shonenx/source_engine/providers/media_source.dart';

final sourceSettingsProvider =
    NotifierProvider.family<
      SourceSettingsNotifier,
      Map<String, dynamic>,
      String
    >(SourceSettingsNotifier.new, name: 'sourceSettingsProvider');

class SourceSettingsNotifier extends Notifier<Map<String, dynamic>> {
  late final SharedPreferences _storage = ref.read(sharedPreferencesProvider);

  SourceSettingsNotifier(this.sourceId);

  final String sourceId;

  @override
  Map<String, dynamic> build() {
    return _loadSettings();
  }

  static const _legacyHianimeBaseUrl = 'https://hianime.at';
  static const _hianimeBaseUrl = 'https://hianime.fm';

  Map<String, dynamic> _loadSettings() {
    final keys = _storage.getKeys();
    final prefix = 'source_setting_${sourceId}_';
    final map = <String, dynamic>{};

    for (final key in keys) {
      if (key.startsWith(prefix)) {
        final settingId = key.replaceFirst(prefix, '');
        var value = _storage.get(key);
        // One-time migration: Public API now stores per-backend endpoints
        // (`anime_base_url` / `cartoon_base_url`) and moved to hianime.fm.
        if (sourceId == 'inbuilt_hianime' && settingId == 'base_url') {
          var migrated =
              (value is String && value.isNotEmpty) ? value : _hianimeBaseUrl;
          if (migrated == _legacyHianimeBaseUrl) {
            migrated = _hianimeBaseUrl;
          }
          _storage.remove(key);
          _storage.setString('${prefix}anime_base_url', migrated);
          map['anime_base_url'] = migrated;
          continue;
        }
        map[settingId] = value;
      }
    }
    return map;
  }

  void updateSetting(
    String settingId,
    dynamic value, {
    MediaSource? mediaSource,
  }) {
    final key = 'source_setting_${sourceId}_$settingId';

    if (value is String) {
      _storage.setString(key, value);
    } else if (value is bool) {
      _storage.setBool(key, value);
    } else if (value is int) {
      _storage.setInt(key, value);
    } else if (value is double) {
      _storage.setDouble(key, value);
    } else if (value is List<String>) {
      _storage.setStringList(key, value);
    } else if (value is List) {
      final strList = value.map((e) => e.toString()).toList();
      _storage.setStringList(key, strList);
    }

    state = {...state, settingId: value};

    if (mediaSource is SourceConfigurable) {
      (mediaSource as SourceConfigurable).saveSetting(settingId, value);
    }
  }

  void syncSchemaDefaults(List<SourceSetting> schema) {
    final updated = Map<String, dynamic>.from(state);
    bool changed = false;
    for (final setting in schema) {
      if (!updated.containsKey(setting.id) && setting.defaultValue != null) {
        updated[setting.id] = setting.defaultValue;
        changed = true;
      }
    }
    if (changed) {
      state = updated;
    }
  }

  dynamic getSetting(String settingId, {dynamic defaultValue}) {
    return state[settingId] ?? defaultValue;
  }
}
