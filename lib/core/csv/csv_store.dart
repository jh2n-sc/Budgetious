import 'dart:io';

import 'package:csv/csv.dart';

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

    final content = await file.readAsString();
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
    await file.parent.create(recursive: true);

    final data = <List<dynamic>>[headers];
    for (final row in rows) {
      data.add(headers.map((header) => row[header] ?? '').toList());
    }

    final csv = _writer.convert(data);
    final tempFile = File('${file.path}.tmp');
    await tempFile.writeAsString(csv, flush: true);
    if (await file.exists()) {
      await file.delete();
    }
    await tempFile.rename(file.path);
  }
}
