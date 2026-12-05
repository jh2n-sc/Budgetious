import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/storage/storage_paths.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The one canonical CSV reader/writer used by every feature.
///
/// Overriding this in a `ProviderContainer` (or `ProviderScope`) redirects all
/// repositories in one place, so tests and desktop builds never need per-feature
/// overrides.
final csvStoreProvider = Provider<CsvStore>((ref) => CsvStore());

/// The one canonical resolver of the local CSV directory.
final storagePathsProvider = Provider<StoragePaths>((ref) => StoragePaths());

/// Monotonic counter bumped whenever local CSV files change outside the feature
/// controllers, such as a merged cloud sync, a ZIP import or a manual refresh.
///
/// Root CSV-backed read providers `watch` this, so bumping it re-reads every
/// affected table without a hand-maintained cross-feature invalidation list.
final dataRevisionProvider = StateProvider<int>((ref) => 0);

/// Signals that the local CSVs changed on disk; re-runs every reader provider.
void notifyLocalDataChanged(Ref ref) {
  ref.read(dataRevisionProvider.notifier).state++;
}

/// [notifyLocalDataChanged] for widgets holding a [WidgetRef].
void notifyLocalDataChangedFromWidget(WidgetRef ref) {
  ref.read(dataRevisionProvider.notifier).state++;
}
