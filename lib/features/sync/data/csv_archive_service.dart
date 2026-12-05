import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:budgetious/core/csv/csv_store.dart';
import 'package:budgetious/core/storage/storage_paths.dart';
import 'package:budgetious/features/settings/data/backup_service.dart';
import 'package:budgetious/features/settings/domain/app_settings.dart';
import 'package:file_picker/file_picker.dart';

import '../domain/sync_engine.dart';
import '../domain/sync_orchestrator.dart';
import 'sync_bundle_codec.dart';
import 'sync_tables.dart';

/// Native open/save dialogs used by the whole-app archive.
///
/// An interface so the flow can be faked in tests and so widgets never touch
/// the `file_picker` plugin directly.
abstract interface class BundleArchivePicker {
  /// Shows a save dialog for [fileName] and writes the ZIP [bytes].
  ///
  /// Returns the saved path, or `null` when the dialog was cancelled.
  Future<String?> saveBundle({
    required String fileName,
    required Uint8List bytes,
    String? dialogTitle,
  });

  /// Opens a single `.zip` picker and returns its bytes, or `null` when
  /// cancelled.
  Future<Uint8List?> pickBundle({String? dialogTitle});
}

/// [BundleArchivePicker] backed by `file_picker`.
///
/// `file_picker` ships native implementations for Linux (XDG portal), Windows
/// (Win32 common dialogs), Android and iOS. Its `saveFile` writes the bytes
/// itself, which keeps the export working on mobile scoped storage.
class FilePickerBundleArchivePicker implements BundleArchivePicker {
  const FilePickerBundleArchivePicker();

  static const List<String> _extensions = ['zip'];

  @override
  Future<String?> saveBundle({
    required String fileName,
    required Uint8List bytes,
    String? dialogTitle,
  }) {
    return FilePicker.saveFile(
      dialogTitle: dialogTitle,
      fileName: fileName,
      bytes: bytes,
      type: FileType.custom,
      allowedExtensions: _extensions,
    );
  }

  @override
  Future<Uint8List?> pickBundle({String? dialogTitle}) async {
    final result = await FilePicker.pickFiles(
      dialogTitle: dialogTitle,
      type: FileType.custom,
      allowedExtensions: _extensions,
      withData: true,
    );
    final file = result?.files.singleOrNull;
    if (file == null) {
      return null;
    }
    if (file.bytes != null) {
      return file.bytes;
    }
    final path = file.path;
    if (path == null) {
      return null;
    }
    return File(path).readAsBytes();
  }
}

/// A decoded ZIP waiting for user confirmation, with row counts per table.
class BundleImportPreview {
  const BundleImportPreview({required this.bundle, required this.rowCounts});

  final SyncBundle bundle;

  /// Rows found per CSV file name inside the bundle.
  final Map<String, int> rowCounts;

  int get totalRows => rowCounts.values.fold(0, (sum, count) => sum + count);

  /// Synced preferences carried by the bundle, or `null` for a legacy ZIP.
  SyncedSettings? get settings => bundle.settings;

  bool get isEmpty => totalRows == 0 && bundle.settings == null;
}

/// Rows written per CSV file after applying an imported bundle.
class BundleImportSummary {
  const BundleImportSummary(
      {required this.counts, this.settingsApplied = false});

  /// Resulting local row count per CSV file name.
  final Map<String, int> counts;

  /// Whether the bundle's synced preferences were written locally.
  final bool settingsApplied;

  int get total => counts.values.fold(0, (sum, count) => sum + count);
}

/// Exports and imports the whole app as a single `budgetious_sync.zip`
/// containing all nine synced CSV tables plus a manifest.
///
/// Encoding/decoding is delegated to [SyncBundleCodec]; importing delegates
/// the merge to [SyncOrchestrator], so an import runs exactly the same
/// tombstone-first protocol as a cloud sync.
class AppDataArchiveService {
  AppDataArchiveService({
    required StoragePaths paths,
    required CsvStore store,
    BundleArchivePicker? picker,
    SyncBundleCodec? codec,
    SyncEngine? engine,
    BackupService? backupService,
    DateTime Function()? clock,
    Future<SyncedSettings?> Function()? readSettings,
    Future<void> Function(SyncedSettings settings)? writeSettings,
  })  : _paths = paths,
        _store = store,
        _picker = picker ?? const FilePickerBundleArchivePicker(),
        _codec = codec ?? const SyncBundleCodec(),
        _engine = engine ?? const SyncEngine(),
        _backupService = backupService,
        _clock = clock ?? DateTime.now,
        _readSettings = readSettings,
        _writeSettings = writeSettings {
    _orchestrator = SyncOrchestrator(
      paths: paths,
      store: store,
      engine: _engine,
      codec: _codec,
    );
  }

  final StoragePaths _paths;
  final CsvStore _store;
  final BundleArchivePicker _picker;
  final SyncBundleCodec _codec;
  final SyncEngine _engine;
  late final SyncOrchestrator _orchestrator;
  final BackupService? _backupService;
  final DateTime Function() _clock;

  /// Reads the device's current synced preferences, or `null` when settings
  /// are not wired (the ZIP then carries no preferences).
  final Future<SyncedSettings?> Function()? _readSettings;

  /// Persists merged or replaced synced preferences after an import.
  final Future<void> Function(SyncedSettings settings)? _writeSettings;

  /// Packs every existing local synced CSV into one `.zip` and saves it via a
  /// single native dialog as `budgetious-backup-YYYY-MM-DD.zip`.
  ///
  /// Returns the saved path, or `null` when the dialog was cancelled.
  Future<String?> exportBundle() async {
    final tables =
        <String, ({List<String> headers, List<Map<String, String>> rows})>{};
    for (final table in syncedTables) {
      final file = await table.resolve(_paths);
      final rows = await _store.readAll(file);
      tables[table.fileName] = (headers: table.headers, rows: rows);
    }

    final settings = await _readSettings?.call();
    final bytes = _codec.encode(
      tables: tables,
      exportedAt: _clock(),
      settings: settings,
    );
    return _picker.saveBundle(
      fileName: _backupFileName(_clock()),
      bytes: bytes,
      dialogTitle: 'Export app data',
    );
  }

  /// Packs one saved [BackupSnapshot] into a `.zip` and saves it through a
  /// single native dialog as `budgetious-snapshot-<name>.zip`.
  ///
  /// Every synced table is written with its canonical headers, so a snapshot
  /// taken before some tables existed still re-imports cleanly through
  /// `Import ZIP`. Only the snapshot folder is read; the app's live CSVs are
  /// never touched.
  ///
  /// Returns the saved path, or `null` when the dialog was cancelled.
  Future<String?> exportSnapshot(BackupSnapshot snapshot) async {
    final tables =
        <String, ({List<String> headers, List<Map<String, String>> rows})>{};
    for (final table in syncedTables) {
      final file = File(
        '${snapshot.directory.path}${Platform.pathSeparator}'
        '${table.fileName}',
      );
      final rows = await _store.readAll(file);
      tables[table.fileName] = (headers: table.headers, rows: rows);
    }

    final snapshotSettings = await _readSnapshotSettings(snapshot);
    final bytes = _codec.encode(
      tables: tables,
      exportedAt: snapshot.createdAt,
      settings: snapshotSettings,
    );
    return _picker.saveBundle(
      fileName: 'budgetious-snapshot-${snapshot.name}.zip',
      bytes: bytes,
      dialogTitle: 'Export snapshot',
    );
  }

  /// The `settings.json` saved beside the snapshot's CSVs, or `null` when the
  /// snapshot predates settings syncing or the file is unreadable.
  Future<SyncedSettings?> _readSnapshotSettings(BackupSnapshot snapshot) async {
    final settingsFile = File(
      '${snapshot.directory.path}${Platform.pathSeparator}'
      '${BackupService.settingsFileName}',
    );
    try {
      if (!await settingsFile.exists()) {
        return null;
      }
      final decoded = jsonDecode(await settingsFile.readAsString());
      return SyncedSettings.fromJson(decoded);
    } catch (_) {
      // A broken settings file must never block exporting the snapshot's data.
      return null;
    }
  }

  /// Picks one `.zip` via a native dialog and decodes it for preview.
  ///
  /// Returns `null` when the dialog was cancelled. Throws [FormatException]
  /// when the picked file is not a valid bundle.
  Future<BundleImportPreview?> pickBundleForPreview() async {
    final bytes = await _picker.pickBundle(dialogTitle: 'Import app data');
    if (bytes == null) {
      return null;
    }

    final bundle = _codec.decode(bytes);
    final rowCounts = <String, int>{
      for (final entry in bundle.tables.entries) entry.key: entry.value.length,
    };
    return BundleImportPreview(bundle: bundle, rowCounts: rowCounts);
  }

  /// Applies [bundle] to the local CSVs.
  ///
  /// When [replaceExisting] is `false` (the default) each table is merged by
  /// [SyncOrchestrator] so nothing is lost; when `true` the bundle's rows
  /// replace the local rows for every table present in the bundle. A
  /// pre-import snapshot is taken first when a [BackupService] was supplied,
  /// and a snapshot failure never blocks the import.
  Future<BundleImportSummary> applyImportedBundle(
    SyncBundle bundle, {
    bool replaceExisting = false,
  }) async {
    final summary = await _orchestrator.mergeBundle(
      bundle,
      replaceExisting: replaceExisting,
      backup: () async {
        await _snapshotBeforeImport();
        return null;
      },
    );
    final settingsApplied = await _applySettings(
      bundle,
      replaceExisting: replaceExisting,
    );
    return BundleImportSummary(
      counts: summary.counts,
      settingsApplied: settingsApplied,
    );
  }

  /// Writes the bundle's synced preferences locally, returning whether
  /// anything changed.
  ///
  /// [replaceExisting] adopts the bundle verbatim (stamped with the bundle's
  /// export time when it carries none); a merge runs the same last-write-wins
  /// rule as a cloud sync, so a fresher local customization survives.
  Future<bool> _applySettings(
    SyncBundle bundle, {
    required bool replaceExisting,
  }) async {
    final writeSettings = _writeSettings;
    final incoming = bundle.settings;
    if (incoming == null || writeSettings == null) {
      return false;
    }

    if (replaceExisting) {
      final toApply = incoming.updatedAt != null
          ? incoming
          : incoming.copyWith(updatedAt: bundle.exportedAt);
      await writeSettings(toApply);
      return true;
    }

    final local = await _readSettings?.call() ?? const SyncedSettings();
    final merged = _engine.mergeSyncedSettings(local: local, remote: incoming);
    if (merged == local) {
      return false;
    }
    await writeSettings(merged);
    return true;
  }

  Future<void> _snapshotBeforeImport() async {
    final service = _backupService;
    if (service == null) {
      return;
    }
    try {
      await service.createSnapshot(
        strategy: BackupStrategy.timestamped,
        maxCount: defaultBackupCount,
        settings: await _readSettings?.call(),
      );
    } catch (_) {
      // A missing snapshot must never block an import.
    }
  }

  static String _backupFileName(DateTime time) {
    String two(int value) => value.toString().padLeft(2, '0');
    return 'budgetious-backup-${time.year}-${two(time.month)}-'
        '${two(time.day)}.zip';
  }
}
