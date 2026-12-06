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

/// Desktop window sizes offered in the Settings UI.
///
/// [auto] lets the app pick a size from the display workarea, the others pin a
/// fixed footprint so the layout stays predictable on large monitors.
enum DesktopWindowSizePreset { auto, standard, large, maximized }

/// Preset the desktop window is restored with on launch.
const DesktopWindowSizePreset defaultWindowSizePreset =
    DesktopWindowSizePreset.auto;

/// Neutral UI scale; also the value [resetZoom] returns to.
const double defaultUiScale = 1.0;

const double minUiScale = 0.9;
const double maxUiScale = 1.5;

/// Values offered by the zoom controls, in ascending order.
const List<double> supportedUiScales = [0.9, 1.0, 1.1, 1.25, 1.4, 1.5];

/// The subset of preferences that follows the user across devices through
/// cloud sync.
///
/// Device-local choices (theme, backups, window size, …) stay on the device and
/// must never be carried in here. [updatedAt] is the last local edit, which
/// `SyncEngine.mergeSyncedSettings` uses to pick a winner.
///
/// [isEmpty] and [hasNonDefaultValues] drive the merge and the snapshot writer:
/// nothing is written or merged when there is no value worth carrying.
class SyncedSettings {
  const SyncedSettings({
    this.currencyCode,
    this.monthStartDay,
    this.updatedAt,
  });

  /// Builds a value the app can hold, whatever the caller passed.
  ///
  /// An unknown currency is dropped and [monthStartDay] is clamped into the
  /// supported range, so a manifest written by a newer build cannot corrupt
  /// local preferences. [updatedAt] is normalised to UTC.
  factory SyncedSettings.sanitized({
    String? currencyCode,
    int? monthStartDay,
    DateTime? updatedAt,
  }) {
    return SyncedSettings(
      currencyCode:
          supportedCurrencyCodes.contains(currencyCode) ? currencyCode : null,
      monthStartDay:
          monthStartDay == null ? null : clampMonthStartDay(monthStartDay),
      updatedAt: updatedAt?.toUtc(),
    );
  }

  final String? currencyCode;
  final int? monthStartDay;

  /// UTC time of the last edit to a synced field on the device that owns it.
  final DateTime? updatedAt;

  /// Whether there is no synced value at all (a timestamp alone is empty).
  bool get isEmpty => currencyCode == null && monthStartDay == null;

  /// Whether any synced value differs from the built-in default.
  bool get hasNonDefaultValues =>
      (currencyCode != null && currencyCode != defaultCurrencyCode) ||
      (monthStartDay != null && monthStartDay != defaultMonthStartDay);

  SyncedSettings copyWith({
    String? currencyCode,
    int? monthStartDay,
    DateTime? updatedAt,
    bool clearUpdatedAt = false,
  }) {
    return SyncedSettings(
      currencyCode: currencyCode ?? this.currencyCode,
      monthStartDay: monthStartDay ?? this.monthStartDay,
      updatedAt: clearUpdatedAt ? null : (updatedAt ?? this.updatedAt),
    );
  }

  Map<String, dynamic> toJson() => {
        if (currencyCode != null) 'currencyCode': currencyCode,
        if (monthStartDay != null) 'monthStartDay': monthStartDay,
        if (updatedAt != null)
          'updatedAt': updatedAt!.toUtc().toIso8601String(),
      };

  /// Parses a persisted or remote map, returning `null` when nothing usable is
  /// present.
  static SyncedSettings? fromJson(Object? raw) {
    if (raw is! Map) {
      return null;
    }
    final rawCurrency = raw['currencyCode'];
    final rawDay = raw['monthStartDay'];
    final rawUpdatedAt = raw['updatedAt'];

    final settings = SyncedSettings.sanitized(
      currencyCode: rawCurrency is String ? rawCurrency : null,
      monthStartDay: switch (rawDay) {
        int value => value,
        num value => value.toInt(),
        String value => int.tryParse(value),
        _ => null,
      },
      updatedAt:
          rawUpdatedAt is String ? DateTime.tryParse(rawUpdatedAt) : null,
    );
    return settings.isEmpty ? null : settings;
  }

  @override
  bool operator ==(Object other) {
    return other is SyncedSettings &&
        other.currencyCode == currencyCode &&
        other.monthStartDay == monthStartDay &&
        other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hash(currencyCode, monthStartDay, updatedAt);
}

/// User-controlled, non-secret preferences persisted with shared_preferences.
class AppSettings {
  const AppSettings({
    this.currencyCode = defaultCurrencyCode,
    this.themeMode = ThemeMode.system,
    this.backupBeforeSync = true,
    this.backupStrategy = BackupStrategy.timestamped,
    this.backupMaxCount = defaultBackupCount,
    this.monthStartDay = defaultMonthStartDay,
    this.customBackupDir,
    this.localSyncFolderPath,
    this.preferredSyncProviderId,
    this.uiScale = defaultUiScale,
    this.windowSizePreset = defaultWindowSizePreset,
    this.syncedSettingsUpdatedAt,
  });

  final String currencyCode;
  final ThemeMode themeMode;
  final bool backupBeforeSync;
  final BackupStrategy backupStrategy;
  final int backupMaxCount;
  final int monthStartDay;

  /// User-chosen folder for local snapshots; `null` uses the app documents
  /// directory.
  final String? customBackupDir;

  /// User-chosen folder for a plain-file local sync target.
  final String? localSyncFolderPath;

  /// Cloud provider the sync screen preselects.
  final String? preferredSyncProviderId;

  /// Global UI scale factor, always within [minUiScale]–[maxUiScale].
  final double uiScale;

  /// Desktop window size restored on launch.
  final DesktopWindowSizePreset windowSizePreset;

  /// UTC time the synced fields ([currencyCode], [monthStartDay]) last changed
  /// on this device; `null` until they are edited or adopted from a remote
  /// bundle. Device-local edits never move it.
  final DateTime? syncedSettingsUpdatedAt;

  /// The synced subset of these settings, ready for a manifest or snapshot.
  SyncedSettings get syncedSettings => SyncedSettings(
        currencyCode: currencyCode,
        monthStartDay: monthStartDay,
        updatedAt: syncedSettingsUpdatedAt,
      );

  AppSettings copyWith({
    String? currencyCode,
    ThemeMode? themeMode,
    bool? backupBeforeSync,
    BackupStrategy? backupStrategy,
    int? backupMaxCount,
    int? monthStartDay,
    String? customBackupDir,
    String? localSyncFolderPath,
    String? preferredSyncProviderId,
    double? uiScale,
    DesktopWindowSizePreset? windowSizePreset,
    DateTime? syncedSettingsUpdatedAt,
    bool clearCustomBackupDir = false,
    bool clearLocalSyncFolderPath = false,
    bool clearPreferredSyncProviderId = false,
  }) {
    return AppSettings(
      currencyCode: currencyCode ?? this.currencyCode,
      themeMode: themeMode ?? this.themeMode,
      backupBeforeSync: backupBeforeSync ?? this.backupBeforeSync,
      backupStrategy: backupStrategy ?? this.backupStrategy,
      backupMaxCount: backupMaxCount ?? this.backupMaxCount,
      monthStartDay: monthStartDay ?? this.monthStartDay,
      customBackupDir: clearCustomBackupDir
          ? null
          : (customBackupDir ?? this.customBackupDir),
      localSyncFolderPath: clearLocalSyncFolderPath
          ? null
          : (localSyncFolderPath ?? this.localSyncFolderPath),
      preferredSyncProviderId: clearPreferredSyncProviderId
          ? null
          : (preferredSyncProviderId ?? this.preferredSyncProviderId),
      uiScale: uiScale ?? this.uiScale,
      windowSizePreset: windowSizePreset ?? this.windowSizePreset,
      syncedSettingsUpdatedAt:
          syncedSettingsUpdatedAt ?? this.syncedSettingsUpdatedAt,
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
        other.monthStartDay == monthStartDay &&
        other.customBackupDir == customBackupDir &&
        other.localSyncFolderPath == localSyncFolderPath &&
        other.preferredSyncProviderId == preferredSyncProviderId &&
        other.uiScale == uiScale &&
        other.windowSizePreset == windowSizePreset &&
        other.syncedSettingsUpdatedAt == syncedSettingsUpdatedAt;
  }

  @override
  int get hashCode => Object.hash(
        currencyCode,
        themeMode,
        backupBeforeSync,
        backupStrategy,
        backupMaxCount,
        monthStartDay,
        customBackupDir,
        localSyncFolderPath,
        preferredSyncProviderId,
        uiScale,
        windowSizePreset,
        syncedSettingsUpdatedAt,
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

/// Maps a persisted [DesktopWindowSizePreset.name] back to a preset,
/// defaulting to [DesktopWindowSizePreset.auto] for unknown or missing values.
DesktopWindowSizePreset windowSizePresetFromName(String? name) {
  return switch (name) {
    'standard' => DesktopWindowSizePreset.standard,
    'large' => DesktopWindowSizePreset.large,
    'maximized' => DesktopWindowSizePreset.maximized,
    _ => DesktopWindowSizePreset.auto,
  };
}

/// Clamps [scale] into [minUiScale]–[maxUiScale].
///
/// Non-finite values (a corrupt preference can decode to NaN or infinity) fall
/// back to [defaultUiScale] so the UI never renders at an unusable size.
double clampUiScale(double scale) {
  if (!scale.isFinite) {
    return defaultUiScale;
  }
  if (scale < minUiScale) {
    return minUiScale;
  }
  if (scale > maxUiScale) {
    return maxUiScale;
  }
  return scale;
}
