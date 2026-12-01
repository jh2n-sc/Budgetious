import 'dart:async';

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

  @override
  AppSettings build() {
    unawaited(_restore());
    return const AppSettings();
  }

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

  Future<void> setCurrencyCode(String currencyCode) {
    return _update(state.copyWith(currencyCode: currencyCode));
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
    return _update(
      state.copyWith(backupMaxCount: clampBackupCount(maxCount)),
    );
  }

  Future<void> setMonthStartDay(int day) {
    return _update(
      state.copyWith(monthStartDay: clampMonthStartDay(day)),
    );
  }

  Future<void> _update(AppSettings settings) async {
    _edited = true;
    state = settings;
    await ref.read(settingsRepositoryProvider).save(settings);
  }
}

final settingsControllerProvider =
    NotifierProvider<SettingsController, AppSettings>(SettingsController.new);
