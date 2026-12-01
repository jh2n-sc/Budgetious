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
  }
}
