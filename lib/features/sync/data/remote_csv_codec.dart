import 'package:budgetious/core/csv/csv_store.dart';
import 'package:csv/csv.dart';

/// Converts CSV rows to and from the text stored in a cloud drive.
///
/// Kept separate from [CsvStore] because remote files have no local path.
abstract final class RemoteCsvCodec {
  static const ListToCsvConverter _writer = ListToCsvConverter(eol: '\n');
  static const CsvToListConverter _reader = CsvToListConverter(
    eol: '\n',
    shouldParseNumbers: false,
  );

  static String encode(List<String> headers, List<Map<String, String>> rows) {
    final data = <List<dynamic>>[headers];
    for (final row in rows) {
      data.add(headers.map((header) => row[header] ?? '').toList());
    }
    return _writer.convert(data);
  }

  static List<Map<String, String>> decode(String content) {
    if (content.trim().isEmpty) {
      return const [];
    }

    final rows = _reader.convert(normalizeCsvText(content));
    if (rows.isEmpty) {
      return const [];
    }

    final headers = rows.first.map((cell) => cell.toString()).toList();
    final result = <Map<String, String>>[];
    for (final row in rows.skip(1)) {
      if (row.isEmpty) {
        continue;
      }
      final map = <String, String>{};
      for (var i = 0; i < headers.length; i++) {
        map[headers[i]] = i < row.length ? row[i].toString() : '';
      }
      result.add(map);
    }
    return result;
  }
}
