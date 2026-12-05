import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'remote_csv_codec.dart';
import 'remote_csv_store.dart';

/// A [RemoteCsvStore] that reads and writes the sync bundle inside a plain
/// local directory chosen by the user.
///
/// Any already-synced folder works: a local Dropbox, Google Drive, OneDrive or
/// Syncthing directory, a USB stick, or a mounted network share. The folder is
/// treated as remote storage, so the sync engine can merge it with the local
/// CSVs exactly as it merges a cloud drive. Nothing here talks to a network or
/// to a specific vendor: the external sync client owns replication.
class LocalFolderSyncStore implements RemoteCsvStore {
  const LocalFolderSyncStore({required String? folderPath})
      : _folderPath = folderPath;

  final String? _folderPath;

  @override
  Future<List<Map<String, String>>> download(String fileName) async {
    final dir = await _requireFolder();
    final file = _fileIn(dir, fileName);
    if (!await file.exists()) {
      return const [];
    }

    final content = await file.readAsString(encoding: utf8);
    if (content.trim().isEmpty) {
      return const [];
    }
    return RemoteCsvCodec.decode(content);
  }

  @override
  Future<void> upload(
    String fileName,
    List<String> headers,
    List<Map<String, String>> rows,
  ) async {
    final dir = await _requireFolder();
    final bytes = Uint8List.fromList(
      utf8.encode(RemoteCsvCodec.encode(headers, rows)),
    );
    await _writeAtomically(dir, fileName, bytes);
  }

  @override
  Future<RemoteBundleMetadata?> fetchBundleMetadata(String fileName) async {
    final dir = await _requireFolder();
    final file = _fileIn(dir, fileName);
    if (!await file.exists()) {
      return null;
    }

    final bytes = await file.readAsBytes();
    final stat = await file.stat();
    final modifiedAt = stat.modified.toUtc();
    return RemoteBundleMetadata(
      revision: modifiedAt.toIso8601String(),
      contentHash: sha256.convert(bytes).toString(),
      modifiedAt: modifiedAt,
    );
  }

  @override
  Future<RemoteBundleDownload?> downloadBundle(String fileName) async {
    final dir = await _requireFolder();
    final file = _fileIn(dir, fileName);
    if (!await file.exists()) {
      return null;
    }

    final bytes = await file.readAsBytes();
    final stat = await file.stat();
    final modifiedAt = stat.modified.toUtc();
    return RemoteBundleDownload(
      bytes: bytes,
      metadata: RemoteBundleMetadata(
        revision: modifiedAt.toIso8601String(),
        contentHash: sha256.convert(bytes).toString(),
        modifiedAt: modifiedAt,
      ),
    );
  }

  @override
  Future<RemoteBundleMetadata?> uploadBundle(
    String fileName,
    Uint8List bytes,
  ) async {
    final dir = await _requireFolder();
    final file = await _writeAtomically(dir, fileName, bytes);

    final stat = await file.stat();
    final modifiedAt = stat.modified.toUtc();
    return RemoteBundleMetadata(
      revision: modifiedAt.toIso8601String(),
      contentHash: sha256.convert(bytes).toString(),
      modifiedAt: modifiedAt,
    );
  }

  /// Resolves the configured sync folder, or throws [OfflineException] when the
  /// user has not picked one yet or it is no longer reachable (ejected drive,
  /// unmounted share, deleted directory).
  Future<Directory> _requireFolder() async {
    final configured = _folderPath?.trim();
    if (configured == null || configured.isEmpty) {
      throw const OfflineException('No local sync folder selected.');
    }

    final dir = Directory(configured);
    if (!await dir.exists()) {
      throw const OfflineException(
        'Local sync folder does not exist or is unavailable.',
      );
    }
    return dir;
  }

  /// Maps [fileName] to a file directly inside [dir].
  ///
  /// Only the basename is honoured; anything that could escape the sync folder
  /// (a `..` segment, an absolute path) is rejected with an [ArgumentError]
  /// instead of silently touching a file outside it.
  File _fileIn(Directory dir, String fileName) {
    final basename = _basename(fileName);
    return File('${dir.path}${Platform.pathSeparator}$basename');
  }

  String _basename(String fileName) {
    final normalized = fileName.replaceAll(r'\', '/');
    final segments = normalized.split('/').where((s) => s.isNotEmpty).toList();
    if (segments.isEmpty) {
      throw ArgumentError.value(fileName, 'fileName', 'Must name a file.');
    }
    if (segments.any((segment) => segment == '..')) {
      throw ArgumentError.value(
        fileName,
        'fileName',
        'Must not contain path traversal segments.',
      );
    }

    final name = segments.last;
    if (name.trim().isEmpty || name == '.' || name == '..') {
      throw ArgumentError.value(fileName, 'fileName', 'Must name a file.');
    }
    return name;
  }

  /// Writes [bytes] to [fileName] through a sibling temp file so a reader (or a
  /// crash) never observes a half-written bundle.
  Future<File> _writeAtomically(
    Directory dir,
    String fileName,
    Uint8List bytes,
  ) async {
    final name = _basename(fileName);
    final separator = Platform.pathSeparator;
    final target = File('${dir.path}$separator$name');
    final tmpFile = File('${dir.path}$separator.$name.tmp');

    try {
      await tmpFile.writeAsBytes(bytes, flush: true);
      try {
        return await tmpFile.rename(target.path);
      } on FileSystemException {
        // Windows refuses to rename onto an existing file on some filesystems,
        // so drop the old bundle and retry once before giving up.
        if (await target.exists()) {
          await target.delete();
        }
        return await tmpFile.rename(target.path);
      }
    } catch (_) {
      if (await tmpFile.exists()) {
        await tmpFile.delete();
      }
      rethrow;
    }
  }
}
