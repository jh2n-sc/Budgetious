import 'dart:io';

import 'package:budgetious/core/storage/atomic_file_writer.dart';
import 'package:csv/csv.dart';

/// Normalizes CSV text read from disk or from a cloud drive so the parser only
/// ever sees LF line endings and no byte order mark.
///
/// A UTF-8 BOM survives into the first header cell as `\uFEFF`, which silently
/// renames the `id` column and breaks every merge keyed on it. CRLF and lone CR
/// line endings make the parser fold whole rows into one cell. Both are fixed
/// here, at the read boundary, instead of in each caller.
String normalizeCsvText(String content) {
  var text = content;
  if (text.startsWith('\uFEFF')) {
    text = text.substring(1);
  }
  if (text.contains('\r')) {
    text = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  }
  return text;
}

class CsvStore {
  CsvStore({CsvToListConverter? reader, ListToCsvConverter? writer})
      : _reader = reader ??
            const CsvToListConverter(eol: '\n', shouldParseNumbers: false),
        _writer = writer ?? const ListToCsvConverter(eol: '\n');

  final CsvToListConverter _reader;
  final ListToCsvConverter _writer;

  Future<List<Map<String, String>>> readAll(File file) async {
    if (!await file.exists()) {
      return const [];
    }

    final content = normalizeCsvText(await file.readAsString());
    final rows = _reader.convert(content);
    if (rows.isEmpty) {
      return const [];
    }

    final headers = rows.first.map((cell) => cell.toString()).toList();
    final result = <Map<String, String>>[];

    for (final row in rows.skip(1)) {
      final map = <String, String>{};
      for (var i = 0; i < headers.length; i++) {
        final value = i < row.length ? row[i].toString() : '';
        map[headers[i]] = value;
      }
      result.add(map);
    }

    return result;
  }

  Future<void> writeAll(
    File file,
    List<String> headers,
    List<Map<String, String>> rows,
  ) async {
    final data = <List<dynamic>>[headers];
    for (final row in rows) {
      data.add(headers.map((header) => row[header] ?? '').toList());
    }

    await atomicWriteString(file, _writer.convert(data));
  }
}
