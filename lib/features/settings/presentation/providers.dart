import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/settings_repository.dart';
import '../domain/app_settings.dart';

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => SettingsRepository(),
);

/// Current persisted preferences. Defaults are used until the stored values
/// finish loading, so the app always has a usable configuration.
class SettingsController extends Notifier<AppSettings> {
  bool _edited = false;

  /// Tracks the in-flight restore of persisted preferences.
  ///
  /// Initialized eagerly (never `late`) so [ensureLoaded] is safe to call even
  /// when a subclass overrides [build] without calling `super.build()`.
  Future<void> _loadFuture = Future<void>.value();

  @override
  AppSettings build() {
    _edited = false;
    // Errors are swallowed inside _restore(), so this future never completes
    // with an unhandled error and needs no unawaited() wrapper.
    _loadFuture = _restore();
    return const AppSettings();
  }

  /// Completes once persisted preferences have been read from storage.
  ///
  /// Startup and sync callers must await this before reading settings that
  /// gate their behavior (for example `backupBeforeSync` for the pre-sync
  /// snapshot); otherwise they observe the defaults from [build] instead of
  /// the values the user actually stored.
  Future<void> ensureLoaded() => _loadFuture;

  Future<void> _restore() async {
    try {
      final stored = await ref.read(settingsRepositoryProvider).load();
      // A change made while preferences were loading must not be overwritten.
      if (!_edited) {
        state = stored;
      }
    } catch (_) {
      // Preferences may be unavailable (for example in a unit test); the
      // defaults returned by build() stay in effect.
    }
  }

  /// Sets the display currency and stamps the synced-fields timestamp so the
  /// change wins the next sync merge. Device-local setters never stamp.
  Future<void> setCurrencyCode(String currencyCode) {
    return _update(
      state.copyWith(
        currencyCode: currencyCode,
        syncedSettingsUpdatedAt: DateTime.now().toUtc(),
      ),
    );
  }

  Future<void> setThemeMode(ThemeMode themeMode) {
    return _update(state.copyWith(themeMode: themeMode));
  }

  Future<void> setBackupBeforeSync({required bool enabled}) {
    return _update(state.copyWith(backupBeforeSync: enabled));
  }

  Future<void> setBackupStrategy(BackupStrategy strategy) {
    return _update(state.copyWith(backupStrategy: strategy));
  }

  Future<void> setBackupMaxCount(int maxCount) {
    return _update(state.copyWith(backupMaxCount: clampBackupCount(maxCount)));
  }

  Future<void> setMonthStartDay(int day) {
    return _update(
      state.copyWith(
        monthStartDay: clampMonthStartDay(day),
        syncedSettingsUpdatedAt: DateTime.now().toUtc(),
      ),
    );
  }

  /// Adopts the synced fields from a remote bundle.
  ///
  /// Unknown currencies and out-of-range month start days are dropped rather
  /// than trusted, and a missing remote timestamp keeps the local one so a
  /// stale manifest cannot rewind this device's merge position.
  Future<void> applySyncedSettings(SyncedSettings incoming) {
    final currency = incoming.currencyCode != null &&
            supportedCurrencyCodes.contains(incoming.currencyCode)
        ? incoming.currencyCode
        : null;
    final startDay = incoming.monthStartDay != null
        ? clampMonthStartDay(incoming.monthStartDay!)
        : null;
    return _update(
      state.copyWith(
        currencyCode: currency,
        monthStartDay: startDay,
        syncedSettingsUpdatedAt:
            incoming.updatedAt ?? state.syncedSettingsUpdatedAt,
      ),
    );
  }

  Future<void> setCustomBackupDir(String? path) {
    final trimmed = path?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return _update(state.copyWith(clearCustomBackupDir: true));
    }
    return _update(state.copyWith(customBackupDir: trimmed));
  }

  Future<void> setLocalSyncFolderPath(String? path) {
    final trimmed = path?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return _update(state.copyWith(clearLocalSyncFolderPath: true));
    }
    return _update(state.copyWith(localSyncFolderPath: trimmed));
  }

  Future<void> setPreferredSyncProviderId(String? providerId) {
    final trimmed = providerId?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return _update(state.copyWith(clearPreferredSyncProviderId: true));
    }
    return _update(state.copyWith(preferredSyncProviderId: trimmed));
  }

  Future<void> setUiScale(double scale) {
    return _update(state.copyWith(uiScale: clampUiScale(scale)));
  }

  /// Steps up to the next supported scale, stopping at the largest one.
  Future<void> zoomIn() {
    for (final scale in supportedUiScales) {
      if (scale > state.uiScale) {
        return setUiScale(scale);
      }
    }
    return setUiScale(maxUiScale);
  }

  /// Steps down to the next supported scale, stopping at the smallest one.
  Future<void> zoomOut() {
    for (final scale in supportedUiScales.reversed) {
      if (scale < state.uiScale) {
        return setUiScale(scale);
      }
    }
    return setUiScale(minUiScale);
  }

  Future<void> resetZoom() => setUiScale(defaultUiScale);

  Future<void> setWindowSizePreset(DesktopWindowSizePreset preset) {
    return _update(state.copyWith(windowSizePreset: preset));
  }

  Future<void> _update(AppSettings settings) async {
    _edited = true;
    state = settings;
    await ref.read(settingsRepositoryProvider).save(settings);
  }
}

final settingsControllerProvider =
    NotifierProvider<SettingsController, AppSettings>(SettingsController.new);
