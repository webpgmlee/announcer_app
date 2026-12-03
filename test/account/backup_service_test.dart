import 'dart:io';
import 'dart:typed_data';

import 'package:announcer_app/account/backup_service.dart';
import 'package:announcer_app/account/s3_backup_store.dart';
import 'package:announcer_app/account/snapshot.dart';
import 'package:announcer_app/data/database.dart';
import 'package:announcer_app/data/models.dart';
import 'package:announcer_app/data/script_repository.dart';
import 'package:announcer_app/data/session_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// 메모리에 백업 파일 하나를 들고 있는 가짜 저장소. [fail]이면 모든 호출이 실패한다.
class FakeBackupStore implements BackupStore {
  Uint8List? data;
  bool fail = false;
  int calls = 0;

  void _check() {
    calls++;
    if (fail) throw const BackupException('offline');
  }

  @override
  Future<Uint8List?> read() async {
    _check();
    return data;
  }

  @override
  Future<void> write(Uint8List d) async {
    _check();
    data = d;
  }

  @override
  Future<void> delete() async {
    _check();
    data = null;
  }
}

void main() {
  sqfliteFfiInit();
  late Directory dir;
  late Database a, b;
  late FakeBackupStore store;
  var n = 0;

  Future<Database> open() => openAppDatabase(
    p.join(dir.path, 'phone${n++}.db'),
    factory: databaseFactoryFfiNoIsolate,
  );
  ScriptRepository scripts(Database db) =>
      ScriptRepository(db, SessionRepository(db));
  Future<List<String>> titles(Database db) async =>
      [for (final s in await scripts(db).all()) s.title]..sort();

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('backup_service');
    a = await open();
    b = await open();
    store = FakeBackupStore();
  });
  tearDown(() async {
    await a.close();
    await b.close();
    try {
      await dir.delete(recursive: true);
    } on FileSystemException {
      // 윈도에서 늦게 풀리는 DB 파일은 임시 폴더에 남겨 둔다.
    }
  });

  test('backup은 원격을 먼저 합친 뒤 올린다 (두 폰을 번갈아 써도 안 사라짐)', () async {
    await scripts(a)
        .add(Script(title: 'A 원고', body: '가', createdAt: DateTime(2026)));
    await BackupService(a, store).backup();
    await scripts(b)
        .add(Script(title: 'B 원고', body: '나', createdAt: DateTime(2026)));
    await BackupService(b, store).backup();
    expect(await titles(b), ['A 원고', 'B 원고']);
    final remote = decodeSnapshot(store.data!);
    expect([for (final s in remote.scripts) s['title']]..sort(), [
      'A 원고',
      'B 원고',
    ]);
  });

  test('저장소 오류면 폰 기록은 그대로이고 BackupException', () async {
    await scripts(a)
        .add(Script(title: 'A 원고', body: '가', createdAt: DateTime(2026)));
    store.fail = true;
    await expectLater(
      BackupService(a, store).backup(),
      throwsA(isA<BackupException>()),
    );
    expect(await titles(a), ['A 원고']);
    expect(await BackupService(a, store).needsBackup(), isTrue);
  });

  test('needsBackup: 고친 뒤 true, 백업 뒤 false', () async {
    final s = BackupService(a, store);
    await scripts(a)
        .add(Script(title: 'A 원고', body: '가', createdAt: DateTime(2026)));
    expect(await s.needsBackup(), isTrue);
    final at = await s.backup(now: DateTime(2030));
    expect(at, DateTime(2030));
    expect(await s.lastBackupAt(), DateTime(2030));
    expect(await s.needsBackup(), isFalse);
  });

  test('restore는 원격을 합치고, 원격이 없으면 null', () async {
    expect(await BackupService(a, store).restore(), isNull);
    await scripts(b)
        .add(Script(title: 'B 원고', body: '나', createdAt: DateTime(2026)));
    await BackupService(b, store).backup();
    final r = await BackupService(a, store).restore();
    expect(r!.added, greaterThan(0));
    expect(await titles(a), ['B 원고']);
  });

  test('hasRemote와 deleteRemote', () async {
    final s = BackupService(a, store);
    expect(await s.hasRemote(), isFalse);
    await s.backup();
    expect(await s.hasRemote(), isTrue);
    await s.deleteRemote();
    expect(await s.hasRemote(), isFalse);
  });
}
