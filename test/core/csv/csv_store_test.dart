import 'dart:async';
import 'dart:io';

import 'package:budgetious/core/csv/csv_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory tempDir;
  late CsvStore store;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('budgetious_csv_store_');
    store = CsvStore();
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('v1.1 blocker regressions (B3, B4)', () {
    test('B3: readAll strips UTF-8 BOM and normalizes CRLF line endings',
        () async {
      final file = File('${tempDir.path}/budgets.csv');
      await file.writeAsString(
        '\uFEFFid,name,amount\r\n1,Groceries,12.50\r\n2,Coffee,4.25\r\n',
      );

      final rows = await store.readAll(file);
      expect(rows, hasLength(2));
      expect(rows.first['id'], '1');
      expect(rows.first['name'], 'Groceries');
      expect(rows.first['amount'], '12.50');
      expect(rows.last['id'], '2');
      expect(rows.last['amount'], '4.25');
    });

    test(
      'B4: writeAll replaces an existing CSV atomically without deleting it first',
      () async {
        final file = File('${tempDir.path}/expenses.csv');
        await store.writeAll(
          file,
          const ['id', 'amount'],
          const [
            {'id': '1', 'amount': '10.00'},
          ],
        );

        final deleteEvents = <FileSystemEvent>[];
        final sub = tempDir.watch().listen((event) {
          if (event.path == file.path && event.type == FileSystemEvent.delete) {
            deleteEvents.add(event);
          }
        });
        addTearDown(sub.cancel);

        // Give the directory watcher a moment to attach on Linux inotify.
        await Future<void>.delayed(const Duration(milliseconds: 50));

        for (var i = 0; i < 10; i++) {
          await store.writeAll(
            file,
            const ['id', 'amount'],
            [
              {'id': '1', 'amount': '${10 + i}.00'},
            ],
          );
        }

        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(
          deleteEvents,
          isEmpty,
          reason:
              'writeAll must use atomic rename-over-target instead of deleting '
              'the live CSV before renaming',
        );
      },
      skip: Platform.isWindows,
    );
  });
}
