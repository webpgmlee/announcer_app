import 'dart:io';
import 'dart:typed_data';

import 'package:announcer_app/account/audio_backup.dart';
import 'package:announcer_app/account/backup_service.dart';
import 'package:announcer_app/analysis/pitch.dart';
import 'package:announcer_app/data/database.dart';
import 'package:announcer_app/data/models.dart';
import 'package:announcer_app/data/script_repository.dart';
import 'package:announcer_app/data/session_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fakes.dart';

void main() {
  sqfliteFfiInit();
  late Directory dir;
  late Directory recA, recB;
  late Database a, b;
  late FakeBackupStore store;
  late FakeAudioStore audio;
  var n = 0;

  Future<Database> open() => openAppDatabase(
    p.join(dir.path, 'phone${n++}.db'),
    factory: databaseFactoryFfiNoIsolate,
  );

  BackupService service(Database db, Directory rec) =>
      BackupService(db, store, audio: audio, audioDir: () async => rec);

  /// 녹음 파일을 만들고 연습 기록을 남긴다. 기록의 uid를 돌려준다.
  Future<String> record(Database db, Directory rec, List<int> bytes) async {
    final scripts = ScriptRepository(db, SessionRepository(db));
    final all = await scripts.all();
    final scriptId = all.isNotEmpty
        ? all.first.id!
        : await scripts.add(
            Script(title: '원고', body: '가 나', createdAt: DateTime(2026)),
          );
    final file = File(p.join(rec.path, 'rec_${n++}.wav'))
      ..writeAsBytesSync(bytes);
    final id = await SessionRepository(db).add(
      PracticeSession(
        scriptId: scriptId,
        audioPath: file.path,
        elapsed: const Duration(seconds: 3),
        syllablesPerMinute: 300,
        pitch: const [PitchPoint(t: Duration.zero, hz: 200)],
        createdAt: DateTime(2026, 12, 4),
      ),
    );
    final row = await db.query('sessions', where: 'id = ?', whereArgs: [id]);
    return row.single['uid'] as String;
  }

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('audio_backup');
    recA = await Directory(p.join(dir.path, 'recA')).create();
    recB = await Directory(p.join(dir.path, 'recB')).create();
    a = await open();
    b = await open();
    store = FakeBackupStore();
    audio = FakeAudioStore();
  });
  tearDown(() async {
    await a.close();
    await b.close();
    try {
      await dir.delete(recursive: true);
    } on FileSystemException {
      // 윈도에서 늦게 풀리는 파일은 임시 폴더에 남겨 둔다.
    }
  });

  test('녹음 백업은 기본으로 꺼져 있고, 꺼져 있으면 녹음 파일을 올리지 않는다', () async {
    expect(await audioBackupEnabled(a), isFalse);
    await record(a, recA, [1, 2, 3]);
    await service(a, recA).backup();
    expect(store.data, isNotNull);
    expect(audio.files, isEmpty);
  });

  test('켜면 이 폰 녹음을 올리고, 다른 폰은 백업을 불러올 때 녹음 파일을 받아 다시 들을 수 있다', () async {
    await setAudioBackupEnabled(a, true);
    final uid = await record(a, recA, [1, 2, 3]);
    await service(a, recA).backup();
    expect(audio.files[uid], [1, 2, 3]);

    await setAudioBackupEnabled(b, true);
    await service(b, recB).restore();
    final sessions = await SessionRepository(b).all();
    expect(sessions, hasLength(1));
    final path = sessions.single.audioPath;
    expect(p.isWithin(recB.path, path), isTrue);
    expect(File(path).readAsBytesSync(), [1, 2, 3]);
  });

  test('이미 올린 녹음은 다시 올리지 않는다', () async {
    await setAudioBackupEnabled(a, true);
    final uid = await record(a, recA, [1]);
    await service(a, recA).backup();
    audio.files[uid] = Uint8List.fromList([9]);
    await service(a, recA).backup();
    expect(audio.files[uid], [9]);
  });

  test('녹음을 지우면 다음 백업 때 백업의 녹음 파일도 지운다', () async {
    await setAudioBackupEnabled(a, true);
    final keep = await record(a, recA, [1]);
    final gone = await record(a, recA, [2]);
    await service(a, recA).backup();
    expect(audio.files.keys, unorderedEquals([keep, gone]));

    final id =
        (await a.query(
              'sessions',
              where: 'uid = ?',
              whereArgs: [gone],
            )).single['id']
            as int;
    await SessionRepository(a).delete(id);
    await service(a, recA).backup();
    expect(audio.files.keys, [keep]);
  });

  test('다른 폰이 아직 받지 않은 녹음은 지우지 않는다 (삭제 표시가 있을 때만 지움)', () async {
    audio.files['other-phone'] = Uint8List.fromList([7]);
    await setAudioBackupEnabled(a, true);
    await record(a, recA, [1]);
    await service(a, recA).backup();
    expect(audio.files, contains('other-phone'));
  });

  test('백업 지우기는 녹음 파일도 모두 지운다 (녹음 백업을 껐어도)', () async {
    await setAudioBackupEnabled(a, true);
    await record(a, recA, [1]);
    await service(a, recA).backup();
    await setAudioBackupEnabled(a, false);
    await service(a, recA).deleteRemote();
    expect(audio.files, isEmpty);
    expect(store.data, isNull);
  });

  test('녹음 파일을 올리다 실패하면 백업이 실패로 끝난다 (다음에 다시 올림)', () async {
    await setAudioBackupEnabled(a, true);
    await record(a, recA, [1]);
    audio.fail = true;
    await expectLater(service(a, recA).backup(), throwsA(anything));
    expect(await service(a, recA).lastBackupAt(), isNull);
  });
}
