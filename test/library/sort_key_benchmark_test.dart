import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import 'package:aestheticy/library/sort_key.dart';
import 'package:aestheticy/library/sqlite/sqlite_db_initializer.dart';

void main() {
  test('Benchmark ORDER BY sort_key vs stored sort column on 50,000 tracks', () {
    final db = sqlite3.openInMemory();
    addTearDown(db.close);
    SqliteDbInitializer.init(db, attachMemoryUserData: true);

    db.execute("INSERT INTO main.folders (path) VALUES ('C:\\Music');");

    db.execute('BEGIN IMMEDIATE TRANSACTION;');
    final stmt = db.prepare('''
      INSERT INTO main.tracks (
        path, folder_id, title, artist, album, duration_ms, mtime_ms, size_bytes, added_at, search_text, title_sort_key
      ) VALUES (?, 1, ?, ?, ?, 180000, 1000, 5000000, 1000, '', ?);
    ''');
    const titles = [
      'The Beatles - Track 2',
      'Track 10',
      'القمر الجميل',
      'شمس الأصيل',
      'أغنية رقم ١٢',
      'A Night in Cairo',
      'مُحَمَّد عَبْدُه',
      'An Evening 3',
    ];
    for (var i = 0; i < 50000; i++) {
      final title = '${titles[i % titles.length]} #$i';
      final sortKey = SortKey.compute(title);
      stmt.execute([
        'C:\\Music\\track_$i.mp3',
        title,
        'Artist ${i % 500}',
        'Album ${i % 1000}',
        sortKey,
      ]);
    }
    stmt.close();
    db.execute('COMMIT;');

    db.execute(
      'CREATE INDEX idx_bench_title_sort ON tracks(title_sort_key);',
    );

    final swScalar = Stopwatch()..start();
    final rowsScalar = db.select(
      "SELECT id, title FROM main.tracks ORDER BY sort_key(COALESCE(title, path), 1, 'latinFirst') ASC;",
    );
    swScalar.stop();

    final swStored = Stopwatch()..start();
    final rowsStored = db.select(
      'SELECT id, title FROM main.tracks ORDER BY title_sort_key ASC;',
    );
    swStored.stop();

    // ignore: avoid_print
    print(
      '50k ORDER BY sort_key(): ${swScalar.elapsedMilliseconds} ms | '
      'stored indexed column: ${swStored.elapsedMilliseconds} ms '
      '(rows=${rowsScalar.length}/${rowsStored.length})',
    );

    expect(rowsScalar.length, equals(50000));
    expect(rowsStored.length, equals(50000));
  });
}
