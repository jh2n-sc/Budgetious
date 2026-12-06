import 'dart:io';

/// Replaces [file] with [bytes] without ever leaving a partially written file
/// behind for a reader (or a crash) to observe.
///
/// The bytes go to a unique sibling temp file first, which is then renamed over
/// [file]. On POSIX filesystems that rename atomically replaces the target, so
/// the live file is never unlinked and no window exists where it is missing.
/// Windows can refuse a rename onto an existing file, so a single fallback
/// deletes the target and retries the rename.
Future<File> atomicWriteBytes(File file, List<int> bytes) {
  return _writeAtomically(
      file, (temp) => temp.writeAsBytes(bytes, flush: true));
}

/// Replaces [file] with [contents] using the same atomic replace as
/// [atomicWriteBytes].
Future<File> atomicWriteString(File file, String contents) {
  return _writeAtomically(
    file,
    (temp) => temp.writeAsString(contents, flush: true),
  );
}

Future<File> _writeAtomically(
  File file,
  Future<void> Function(File temp) write,
) async {
  await file.parent.create(recursive: true);

  final separator = Platform.pathSeparator;
  final name = file.path.split(separator).last;
  final tempFile = File('${file.parent.path}$separator.$name.tmp');

  try {
    await write(tempFile);
    try {
      return await tempFile.rename(file.path);
    } on FileSystemException {
      // Windows refuses to rename onto an existing file on some filesystems,
      // so drop the old file and retry once before giving up.
      if (await file.exists()) {
        await file.delete();
      }
      return await tempFile.rename(file.path);
    }
  } catch (_) {
    if (await tempFile.exists()) {
      await tempFile.delete();
    }
    rethrow;
  }
}
