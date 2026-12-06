import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:budgetious/core/csv/csv_schema.dart';
import 'package:budgetious/features/settings/domain/app_settings.dart';

import 'remote_csv_codec.dart';

/// A decoded `budgetious_sync.zip` bundle.
///
/// [tables] is keyed by the CSV file name (`budgets.csv`, `expenses.csv`, …)
/// and holds the decoded rows for each table.
class SyncBundle {
  const SyncBundle({
    required this.bundleVersion,
    required this.schemaVersion,
    required this.exportedAt,
    required this.tables,
    this.settings,
  });

  final int bundleVersion;
  final int schemaVersion;
  final DateTime exportedAt;
  final Map<String, List<Map<String, String>>> tables;

  /// Synced preferences carried by the manifest, or `null` for a bundle from a
  /// build that did not sync settings yet.
  final SyncedSettings? settings;

  /// Rows found in [fileName], or an empty list when absent.
  List<Map<String, String>> rowsFor(String fileName) =>
      tables[fileName] ?? const [];
}

/// Packs and unpacks the single `budgetious_sync.zip` bundle used for cloud
/// sync and whole-app import/export.
///
/// A bundle is a ZIP containing `manifest.json` plus one `.csv` per synced
/// table. The CSVs are encoded with [RemoteCsvCodec] so the exact same format
/// is used locally, remotely and inside backups. Local storage keeps its
/// individual `.csv` files; this codec only wraps them.
class SyncBundleCodec {
  const SyncBundleCodec();

  static const String bundleFileName = 'budgetious_sync.zip';
  static const String manifestFileName = 'manifest.json';
  static const int currentBundleVersion = 1;

  /// Packs [tables] into a ZIP bundle.
  ///
  /// Each key is a CSV file name (with or without a `.csv` suffix) and each
  /// value carries the table's headers plus rows. A manifest describing the
  /// bundle version, CSV schema version and contained files is added first,
  /// plus [settings] when they carry a value.
  Uint8List encode({
    required Map<String,
            ({List<String> headers, List<Map<String, String>> rows})>
        tables,
    DateTime? exportedAt,
    SyncedSettings? settings,
  }) {
    final timestamp = (exportedAt ?? DateTime.now()).toUtc();
    final archive = Archive();
    final files = <String>[];

    for (final entry in tables.entries) {
      final fileName =
          entry.key.endsWith('.csv') ? entry.key : '${entry.key}.csv';
      final table = entry.value;
      final content = RemoteCsvCodec.encode(table.headers, table.rows);
      archive.addFile(ArchiveFile.string(fileName, content));
      files.add(fileName);
    }

    final manifest = <String, dynamic>{
      'bundleVersion': currentBundleVersion,
      'schemaVersion': CsvSchema.schemaVersion,
      'exportedAt': timestamp.toIso8601String(),
      'files': files,
      if (settings != null && !settings.isEmpty) 'settings': settings.toJson(),
    };
    archive.addFile(ArchiveFile.string(manifestFileName, jsonEncode(manifest)));

    final encoded = ZipEncoder().encode(archive);
    if (encoded == null) {
      throw const FormatException('Could not encode the sync bundle.');
    }
    return Uint8List.fromList(encoded);
  }

  /// Decodes and validates [bytes], throwing [FormatException] when the data
  /// is not a readable ZIP bundle.
  SyncBundle decode(Uint8List bytes) {
    if (bytes.isEmpty) {
      throw const FormatException('The sync bundle is empty.');
    }

    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes);
    } catch (error) {
      throw FormatException('The sync bundle is not a valid ZIP file: $error');
    }

    if (archive.isEmpty) {
      throw const FormatException('The sync bundle contains no files.');
    }

    final tables = <String, List<Map<String, String>>>{};
    for (final file in archive) {
      if (!file.isFile || !file.name.toLowerCase().endsWith('.csv')) {
        continue;
      }
      final content = utf8.decode(_bytesOf(file));
      tables[file.name] = RemoteCsvCodec.decode(content);
    }

    final manifestFile = archive.findFile(manifestFileName);
    var bundleVersion = currentBundleVersion;
    var schemaVersion = CsvSchema.schemaVersion;
    var exportedAt = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    SyncedSettings? settings;

    if (manifestFile != null) {
      final manifest = _parseManifest(manifestFile);
      bundleVersion = _readInt(manifest['bundleVersion']) ?? bundleVersion;
      if (bundleVersion != currentBundleVersion) {
        throw FormatException(
          'Unsupported sync bundle version $bundleVersion '
          '(expected $currentBundleVersion).',
        );
      }
      schemaVersion = _readInt(manifest['schemaVersion']) ?? schemaVersion;
      if (schemaVersion > CsvSchema.schemaVersion) {
        throw FormatException(
          'Unsupported sync bundle schema version: $schemaVersion',
        );
      }
      exportedAt = _readDate(manifest['exportedAt']) ?? exportedAt;
      settings = SyncedSettings.fromJson(manifest['settings']);
    } else if (tables.isEmpty) {
      throw const FormatException(
        'The sync bundle has no manifest and no CSV files.',
      );
    }

    return SyncBundle(
      bundleVersion: bundleVersion,
      schemaVersion: schemaVersion,
      exportedAt: exportedAt,
      tables: tables,
      settings: settings,
    );
  }

  Map<String, dynamic> _parseManifest(ArchiveFile file) {
    try {
      final decoded = jsonDecode(utf8.decode(_bytesOf(file)));
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
    } catch (error) {
      throw FormatException('The sync bundle manifest is invalid: $error');
    }
    throw const FormatException('The sync bundle manifest is invalid.');
  }

  Uint8List _bytesOf(ArchiveFile file) {
    final content = file.content;
    if (content is Uint8List) {
      return content;
    }
    if (content is List<int>) {
      return Uint8List.fromList(content);
    }
    throw FormatException('Unreadable entry in the sync bundle: ${file.name}');
  }

  int? _readInt(Object? value) {
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    return int.tryParse(value?.toString() ?? '');
  }

  DateTime? _readDate(Object? value) {
    if (value is String) {
      return DateTime.tryParse(value)?.toUtc();
    }
    return null;
  }
}
