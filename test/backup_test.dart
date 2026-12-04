import 'dart:io';
import 'dart:typed_data';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_accounts/data/sync/auto_sync.dart';
import 'package:personal_accounts/data/sync/backup_engine.dart';
import 'package:personal_accounts/data/sync/backup_remote.dart';
import 'package:personal_accounts/data/database/app_database.dart';
import 'package:personal_accounts/data/database/db_file.dart';
import 'package:personal_accounts/data/ledger_repository.dart';
import 'package:personal_accounts/data/models/enums.dart';
import 'package:personal_accounts/features/reports/share_report.dart';

void main() {
  RemoteBackup v(int gen, String day, {int rows = 1}) => RemoteBackup(
        id: 'id$gen',
        name: 'backup_g$gen.sqlite',
        generation: gen,
        day: day,
        rows: rows,
      );

  group('versions', () {
    test('dayKey pads month and day', () {
      expect(dayKey(DateTime(2026, 3, 5, 23, 59)), '2026-03-05');
    });

    test('newest version first, old-style copies after', () {
      final legacy = RemoteBackup(
        id: 'old',
        name: 'backup_today.sqlite',
        modified: DateTime(2026, 11, 30),
      );
      final order = restoreOrder([v(2, 'd'), legacy, v(7, 'd'), v(5, 'd')]);
      expect(order.map((b) => b.id), ['id7', 'id5', 'id2', 'old']);
    });

    test('next version number follows the highest', () {
      expect(nextGeneration([]), 1);
      expect(nextGeneration([v(3, 'd'), v(9, 'd')]), 10);
    });

    test('keeps the newest 5 and yesterday\'s last copy', () {
      final all = [
        for (var g = 1; g <= 4; g++) v(g, '2026-11-29'),
        for (var g = 5; g <= 12; g++) v(g, '2026-11-30'),
      ];
      final pruned = versionsToPrune(all, '2026-11-30').map((b) => b.id);
      // 8..12 are the newest five; 4 is the last copy of the previous day.
      expect(pruned, containsAll(['id1', 'id2', 'id3', 'id5', 'id6', 'id7']));
      expect(pruned, isNot(contains('id4')));
      expect(pruned, isNot(contains('id12')));
    });

    test('copies from older app versions are never removed', () {
      const legacy = RemoteBackup(id: 'old', name: 'backup_yesterday.sqlite');
      final all = [legacy, for (var g = 1; g <= 9; g++) v(g, '2026-11-30')];
      expect(versionsToPrune(all, '2026-11-30').map((b) => b.id),
          isNot(contains('old')));
    });

    test('an empty phone may never overwrite a backup with data', () {
      expect(wouldOverwriteWithEmpty(0, []), isFalse); // first backup ever
      expect(wouldOverwriteWithEmpty(0, [v(1, 'd', rows: 0)]), isFalse);
      expect(wouldOverwriteWithEmpty(0, [v(1, 'd', rows: 40)]), isTrue);
      expect(
        wouldOverwriteWithEmpty(0, [const RemoteBackup(id: 'o', name: 'n')]),
        isTrue, // old-style copy: row count unknown, assume data
      );
      expect(wouldOverwriteWithEmpty(3, [v(1, 'd', rows: 40)]), isFalse);
    });

    test('retry delays grow and are capped', () {
      expect(retryDelay(1), const Duration(seconds: 30));
      expect(retryDelay(3), const Duration(minutes: 2));
      expect(retryDelay(99), const Duration(minutes: 15));
    });
  });

  test('SQLite header check', () {
    final good = Uint8List.fromList([...'SQLite format 3'.codeUnits, 0, 1, 2]);
    final bad = Uint8List.fromList('<html>not a database</html>'.codeUnits);
    expect(hasSqliteHeader(good), isTrue);
    expect(hasSqliteHeader(bad), isFalse);
    expect(hasSqliteHeader(Uint8List(3)), isFalse);
  });

  test('exportTo writes a complete copy that opens as a database', () async {
    final dir = await Directory.systemTemp.createTemp('backup_test');
    addTearDown(() => dir.delete(recursive: true));
    final db = AppDatabase(NativeDatabase.memory());
    final repo = LedgerRepository(db);
    final id = await repo.getOrCreatePerson(Section.hawala, 'Ahmad');
    await repo.addEntry(
      personId: id,
      section: Section.hawala,
      type: TxType.receive,
      currency: Currency.afn,
      amount: 5000,
      commission: 100,
    );

    final copy = File('${dir.path}/copy.sqlite');
    await copy.writeAsString('old file is replaced');
    await db.exportTo(copy);
    await db.close();
    await db.close(); // closing twice is harmless

    expect(await isSqliteFile(copy), isTrue);
    final restored = AppDatabase(NativeDatabase(copy));
    final list = await LedgerRepository(restored).personSummaries(Section.hawala);
    expect(list.single.person.name, 'Ahmad');
    expect(list.single.balances[Currency.afn], 4900);
    await restored.close();
  });

  test('report file name is safe and dated', () {
    final name = reportFileName('Ahmad / Khan', DateTime(2026, 11, 27));
    expect(name, 'Ahmad_Khan_1405-09-06.pdf');
    expect(reportFileName('???', DateTime(2026, 11, 27)), startsWith('report_'));
  });
}
