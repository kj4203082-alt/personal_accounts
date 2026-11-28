import 'dart:io';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:personal_accounts/data/backup_controller.dart';
import 'package:personal_accounts/data/backup_service.dart';
import 'package:personal_accounts/data/database/app_database.dart';
import 'package:personal_accounts/data/database/db_file.dart';
import 'package:personal_accounts/data/ledger_repository.dart';
import 'package:personal_accounts/data/models/enums.dart';
import 'package:personal_accounts/features/reports/share_report.dart';

void main() {
  group('daily rotation (only today + yesterday copies)', () {
    test('no remote copy: create today', () {
      expect(
        decideRotation(remoteTodayDay: null, today: '2026-11-27'),
        RotationAction.createToday,
      );
    });
    test('second backup on the same day keeps yesterday untouched', () {
      expect(
        decideRotation(remoteTodayDay: '2026-11-27', today: '2026-11-27'),
        RotationAction.replaceToday,
      );
    });
    test('first backup of a new day moves today into yesterday', () {
      expect(
        decideRotation(remoteTodayDay: '2026-11-26', today: '2026-11-27'),
        RotationAction.rotate,
      );
    });
    test('dayKey pads month and day', () {
      expect(dayKey(DateTime(2026, 3, 5, 23, 59)), '2026-03-05');
    });
  });

  group('automatic backup timing', () {
    final now = DateTime(2026, 11, 27, 12);
    test('never backed up: due', () {
      expect(isBackupDue(null, now), isTrue);
    });
    test('backed up an hour ago: not due', () {
      expect(isBackupDue(now.subtract(const Duration(hours: 1)), now), isFalse);
    });
    test('backed up long ago: due', () {
      expect(isBackupDue(now.subtract(autoBackupInterval), now), isTrue);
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
