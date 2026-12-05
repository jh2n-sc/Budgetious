import 'package:shared_preferences/shared_preferences.dart';

import '../domain/app_settings.dart';

/// Persists non-secret user preferences in shared_preferences.
///
/// OAuth tokens and other secrets belong in secure storage instead.
class SettingsRepository {
  static const String currencyKey = 'settings.currency_code';
  static const String themeModeKey = 'settings.theme_mode';
  static const String backupEnabledKey = 'settings.backup_enabled';
  static const String backupStrategyKey = 'settings.backup_strategy';
  static const String backupMaxCountKey = 'settings.backup_max_count';
  static const String monthStartDayKey = 'settings.month_start_day';
  static const String backupDirKey = 'settings.backup_dir';
  static const String localSyncFolderKey = 'settings.local_sync_folder';
  static const String syncProviderKey = 'settings.sync_provider';
  static const String uiScaleKey = 'settings.ui_scale';
  static const String windowSizePresetKey = 'settings.window_size_preset';
  static const String syncedSettingsUpdatedAtKey =
      'settings.synced_settings_updated_at';

  Future<AppSettings> load() async {
    final preferences = await SharedPreferences.getInstance();
    final storedCurrency = preferences.getString(currencyKey);
    final currencyCode = supportedCurrencyCodes.contains(storedCurrency)
        ? storedCurrency!
        : defaultCurrencyCode;
    final storedMaxCount =
        preferences.getInt(backupMaxCountKey) ?? defaultBackupCount;

    return AppSettings(
      currencyCode: currencyCode,
      themeMode: themeModeFromName(preferences.getString(themeModeKey)),
      backupBeforeSync: preferences.getBool(backupEnabledKey) ?? true,
      backupStrategy:
          backupStrategyFromName(preferences.getString(backupStrategyKey)),
      backupMaxCount: clampBackupCount(storedMaxCount),
      monthStartDay: clampMonthStartDay(
        preferences.getInt(monthStartDayKey) ?? defaultMonthStartDay,
      ),
      customBackupDir: _readPath(preferences.getString(backupDirKey)),
      localSyncFolderPath: _readPath(preferences.getString(localSyncFolderKey)),
      preferredSyncProviderId: _readPath(
        preferences.getString(syncProviderKey),
      ),
      uiScale: clampUiScale(
        preferences.getDouble(uiScaleKey) ?? defaultUiScale,
      ),
      windowSizePreset: windowSizePresetFromName(
        preferences.getString(windowSizePresetKey),
      ),
      syncedSettingsUpdatedAt: _readTimestamp(
        preferences.getString(syncedSettingsUpdatedAtKey),
      ),
    );
  }

  Future<void> save(AppSettings settings) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(currencyKey, settings.currencyCode);
    await preferences.setString(themeModeKey, settings.themeMode.name);
    await preferences.setBool(backupEnabledKey, settings.backupBeforeSync);
    await preferences.setString(
        backupStrategyKey, settings.backupStrategy.name);
    await preferences.setInt(backupMaxCountKey, settings.backupMaxCount);
    await preferences.setInt(monthStartDayKey, settings.monthStartDay);
    await _writePath(preferences, backupDirKey, settings.customBackupDir);
    await _writePath(
      preferences,
      localSyncFolderKey,
      settings.localSyncFolderPath,
    );
    await _writePath(
      preferences,
      syncProviderKey,
      settings.preferredSyncProviderId,
    );
    await preferences.setDouble(uiScaleKey, settings.uiScale);
    await preferences.setString(
      windowSizePresetKey,
      settings.windowSizePreset.name,
    );
    final syncedUpdatedAt = settings.syncedSettingsUpdatedAt;
    if (syncedUpdatedAt == null) {
      await preferences.remove(syncedSettingsUpdatedAtKey);
    } else {
      await preferences.setString(
        syncedSettingsUpdatedAtKey,
        syncedUpdatedAt.toUtc().toIso8601String(),
      );
    }
  }

  /// Parses a stored ISO-8601 timestamp as UTC, or `null` when unreadable.
  static DateTime? _readTimestamp(String? value) {
    if (value == null) {
      return null;
    }
    return DateTime.tryParse(value)?.toUtc();
  }

  /// Treats a stored empty or whitespace-only string as "not set".
  static String? _readPath(String? value) {
    if (value == null) {
      return null;
    }
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  /// Stores [value] when it has content and removes the key otherwise, so a
  /// cleared preference never lingers as an empty string.
  static Future<void> _writePath(
    SharedPreferences preferences,
    String key,
    String? value,
  ) async {
    final normalized = _readPath(value);
    if (normalized == null) {
      await preferences.remove(key);
      return;
    }
    await preferences.setString(key, normalized);
  }
}
