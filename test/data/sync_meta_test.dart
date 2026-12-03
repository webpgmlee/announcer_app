import 'package:announcer_app/analysis/pitch.dart';
import 'package:announcer_app/data/database.dart';
import 'package:announcer_app/data/default_scripts.dart';
import 'package:announcer_app/data/folder_repository.dart';
import 'package:announcer_app/data/memo_repository.dart';
import 'package:announcer_app/data/models.dart';
import 'package:announcer_app/data/news_library.dart';
import 'package:announcer_app/data/script_repository.dart';
import 'package:announcer_app/data/session_repository.dart';
import 'package:announcer_app/data/sync_meta.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  late Database db;
  late SessionRepository sessions;
  late ScriptRepository scripts;
  late FolderRepository folders;
  late MemoRepository memos;

  setUp(() async {
    db = await openAppDatabase(inMemoryDatabasePath, factory: databaseFactoryFfiNoIsolate);
    sessions = SessionRepository(db);
    scripts = ScriptRepository(db, sessions);
    folders = FolderRepository(db);
    memos = MemoRepository(db);
  });
  tearDown(() => db.close());

  Future<Map<String, Object?>> scriptRow(int id) async =>
      (await db.query('scripts', where: 'id = ?', whereArgs: [id])).single;

  test('newUid는 UUID v4 모양이고 매번 다르다', () {
    final a = newUid(), b = newUid();
    expect(
      a,
      matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')),
    );
    expect(a, isNot(b));
  });

  test('원고를 추가하면 uid·updated_at이 생기고 바뀐 시각이 기록된다', () async {
    expect(await localChangedAt(db), isNull);
    final id = await scripts.add(Script(title: 't', body: '본문', createdAt: DateTime(2026)));
    final row = await scriptRow(id);
    expect(row['uid'], isNotNull);
    expect(row['updated_at'], isNotNull);
    expect(await localChangedAt(db), isNotNull);
    expect((await scripts.all()).single.uid, row['uid']);
  });

  test('원고를 지우면 원고·녹음·메모의 지운 표시가 남는다', () async {
    final id = await scripts.add(Script(title: 't', body: '본문 입니다', createdAt: DateTime(2026)));
    await sessions.add(PracticeSession(
      scriptId: id,
      audioPath: 'none.wav',
      elapsed: const Duration(seconds: 3),
      syllablesPerMinute: 300,
      pitch: const [PitchPoint(t: Duration.zero, hz: 200)],
      createdAt: DateTime(2026),
    ));
    await memos.save(Memo(
        scriptId: id, wordIndex: 0, kind: MemoKind.pronunciation, text: '강조', createdAt: DateTime(2026)));
    await scripts.delete(id);
    final dels = await db.query('deletions');
    expect(dels.map((r) => r['tbl']).toSet(), {'scripts', 'sessions', 'memos'});
  });

  test('setPauses는 updated_at을 앞으로 옮긴다', () async {
    final id = await scripts.add(Script(title: 't', body: '가 나', createdAt: DateTime(2026)));
    await db.update('scripts', {'updated_at': 1}, where: 'id = ?', whereArgs: [id]);
    await scripts.setPauses(id, const {});
    expect((await scriptRow(id))['updated_at'] as int, greaterThan(1));
  });

  test('메모를 고쳐도 uid는 그대로다', () async {
    final id = await scripts.add(Script(title: 't', body: '가 나', createdAt: DateTime(2026)));
    Memo m(String text) =>
        Memo(scriptId: id, wordIndex: 1, kind: MemoKind.pronunciation, text: text, createdAt: DateTime(2026));
    await memos.save(m('처음'));
    final first = (await memos.forScript(id))[1]!.uid;
    await memos.save(m('고침'));
    expect((await memos.forScript(id))[1]!.uid, first);
  });

  test('기본 원고·뉴스 원고·기본 폴더는 정해진 uid를 쓴다', () async {
    await seedDefaultScripts(db, scripts);
    await seedNewsLibrary(db, scripts, folders);
    final uids = (await db.query('scripts', columns: ['uid'])).map((r) => r['uid']).toSet();
    expect(uids, containsAll(['default-heavy-rain', 'news-0', 'news-35']));
    final fuids = (await db.query('folders', columns: ['uid'])).map((r) => r['uid']).toSet();
    expect(fuids, containsAll(['folder-경제', 'folder-시사', 'folder-연예', 'folder-스포츠']));
  });

  test('처음 끊어 읽기 표시를 자동으로 만들 때는 고친 것으로 치지 않는다', () async {
    final id = await scripts.add(Script(title: 't', body: '가, 나.', createdAt: DateTime(2026)));
    await db.update('scripts', {'updated_at': 1}, where: 'id = ?', whereArgs: [id]);
    await scripts.pauses((await scripts.all()).single);
    expect((await scriptRow(id))['updated_at'], 1);
  });
}
