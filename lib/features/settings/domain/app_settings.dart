import 'package:budgetious/core/domain/month_bounds.dart';
import 'package:flutter/material.dart';

/// Currencies the app can display. Extend this list when adding a new symbol
/// mapping in `core/widgets/currency_text.dart`.
const List<String> supportedCurrencyCodes = [
  'USD',
  'EUR',
  'GBP',
  'PHP',
  'JPY',
];

/// Human-readable labels shown in the currency picker.
const Map<String, String> currencyDisplayNames = {
  'USD': 'US Dollar',
  'EUR': 'Euro',
  'GBP': 'British Pound',
  'PHP': 'Philippine Peso',
  'JPY': 'Japanese Yen',
};

const String defaultCurrencyCode = 'USD';

/// How local CSV files are snapshotted before a cloud sync.
enum BackupStrategy {
  /// Keep one snapshot per sync, pruned to the configured maximum.
  timestamped,

  /// Keep only the most recent snapshot.
  single,
}

/// Retains the newest snapshot when [BackupStrategy.single] is selected.
const int singleBackupCount = 1;

const int minBackupCount = 1;
const int maxBackupCount = 50;

/// Values offered in the Settings UI for the retained backup count.
const List<int> supportedBackupCounts = [1, 3, 5, 10, 20];

const int defaultBackupCount = 5;

/// Default "starting day of the month" (1–31), i.e. the calendar day a new
/// budget month begins. Values beyond a month's length (29–31 in February,
/// 31 in 30-day months) are clamped to that month's last day at use time.
const int defaultMonthStartDay = 1;

const int minMonthStartDay = 1;
const int maxMonthStartDay = 31;

/// User-controlled, non-secret preferences persisted with shared_preferences.
class AppSettings {
  const AppSettings({
    this.currencyCode = defaultCurrencyCode,
    this.themeMode = ThemeMode.system,
    this.backupBeforeSync = true,
    this.backupStrategy = BackupStrategy.timestamped,
    this.backupMaxCount = defaultBackupCount,
    this.monthStartDay = defaultMonthStartDay,
  });

  final String currencyCode;
  final ThemeMode themeMode;
  final bool backupBeforeSync;
  final BackupStrategy backupStrategy;
  final int backupMaxCount;
  final int monthStartDay;

  AppSettings copyWith({
    String? currencyCode,
    ThemeMode? themeMode,
    bool? backupBeforeSync,
    BackupStrategy? backupStrategy,
    int? backupMaxCount,
    int? monthStartDay,
  }) {
    return AppSettings(
      currencyCode: currencyCode ?? this.currencyCode,
      themeMode: themeMode ?? this.themeMode,
      backupBeforeSync: backupBeforeSync ?? this.backupBeforeSync,
      backupStrategy: backupStrategy ?? this.backupStrategy,
      backupMaxCount: backupMaxCount ?? this.backupMaxCount,
      monthStartDay: monthStartDay ?? this.monthStartDay,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is AppSettings &&
        other.currencyCode == currencyCode &&
        other.themeMode == themeMode &&
        other.backupBeforeSync == backupBeforeSync &&
        other.backupStrategy == backupStrategy &&
        other.backupMaxCount == backupMaxCount &&
        other.monthStartDay == monthStartDay;
  }

  @override
  int get hashCode => Object.hash(
        currencyCode,
        themeMode,
        backupBeforeSync,
        backupStrategy,
        backupMaxCount,
        monthStartDay,
      );
}

/// Maps a persisted [BackupStrategy.name] back to a strategy, defaulting to
/// timestamped snapshots for unknown or missing values.
BackupStrategy backupStrategyFromName(String? name) {
  return switch (name) {
    'single' => BackupStrategy.single,
    _ => BackupStrategy.timestamped,
  };
}

/// Clamps a stored month start day into the supported 1–31 range.
int clampMonthStartDay(int day) => MonthBounds.clampStartDay(day);

/// Clamps an arbitrary stored count into the supported range.
int clampBackupCount(int count) {
  if (count < minBackupCount) {
    return minBackupCount;
  }
  if (count > maxBackupCount) {
    return maxBackupCount;
  }
  return count;
}

/// Maps a persisted [ThemeMode.name] back to a [ThemeMode], defaulting to
/// system for unknown or missing values.
ThemeMode themeModeFromName(String? name) {
  return switch (name) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };
}
