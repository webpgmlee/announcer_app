import 'dart:io';

import 'dart:convert';

import 'package:announcer_app/account/snapshot.dart';
import 'package:announcer_app/analysis/diction_score.dart';
import 'package:announcer_app/analysis/pitch.dart';
import 'package:announcer_app/analysis/script_layout.dart';
import 'package:announcer_app/data/challenge_repository.dart';
import 'package:announcer_app/data/database.dart';
import 'package:announcer_app/data/default_scripts.dart';
import 'package:announcer_app/data/folder_repository.dart';
import 'package:announcer_app/data/memo_repository.dart';
import 'package:announcer_app/data/models.dart';
import 'package:announcer_app/data/news_library.dart';
import 'package:announcer_app/data/script_repository.dart';
import 'package:announcer_app/data/session_repository.dart';
import 'package:announcer_app/data/settings_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// 폰 한 대 (메모리 DB와 저장소들).
class Phone {
  Phone(this.db)
    : sessions = SessionRepository(db),
      folders = FolderRepository(db),
      memos = MemoRepository(db),
      settings = SettingsRepository(db),
      challenges = ChallengeRepository(db) {
    scripts = ScriptRepository(db, sessions);
  }
  final Database db;
  final SessionRepository sessions;
  final FolderRepository folders;
  final MemoRepository memos;
  final SettingsRepository settings;
  final ChallengeRepository challenges;
  late final ScriptRepository scripts;

  static var _n = 0;

  /// 폰마다 따로인 DB 파일 (메모리 DB는 한 프로세스에서 하나를 함께 쓴다).
  static Future<Phone> open(Directory dir) async => Phone(
    await openAppDatabase(
      p.join(dir.path, 'phone${_n++}.db'),
      factory: databaseFactoryFfiNoIsolate,
    ),
  );

  Future<Script> script(String title) async =>
      (await scripts.all()).firstWhere((s) => s.title == title);

  Future<int> record(
    int scriptId, {
    String audio = 'C:/rec/take.wav',
    DateTime? at,
  }) => sessions.add(
    PracticeSession(
      scriptId: scriptId,
      audioPath: audio,
      elapsed: const Duration(seconds: 4),
      syllablesPerMinute: 320,
      pitch: const [PitchPoint(t: Duration.zero, hz: 210)],
      transcript: '인식된 글',
      createdAt: at ?? DateTime(2026, 12, 1),
    ),
  );

  Future<void> close() => db.close();
}

DictionScore score(int total) => DictionScore(
  total: total,
  accuracy: 90,
  speed: 90,
  measuredPace: 300,
  stars: starsFor(total),
  perfect: false,
);

void main() {
  sqfliteFfiInit();
  late Phone a, b;
  late Directory dir;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('snapshot_test');
    a = await Phone.open(dir);
    b = await Phone.open(dir);
  });
  tearDown(() async {
    await a.close();
    await b.close();
    try {
      await dir.delete(recursive: true);
    } on FileSystemException {
      // 윈도에서 DB 파일이 늦게 풀리면 남겨 둔다 (임시 폴더).
    }
  });

  Future<MergeReport> bIntoA() async =>
      mergeSnapshot(a.db, await exportSnapshot(b.db));

  test('스냅샷은 녹음 파일 경로를 담지 않는다', () async {
    final id = await a.scripts.add(
      Script(title: '원고', body: '본문입니다', createdAt: DateTime(2026)),
    );
    await a.record(id);
    final json = jsonEncode((await exportSnapshot(a.db)).toJson());
    expect(json, isNot(contains('.wav')));
    expect(json, isNot(contains('audio_path')));
    expect(json, contains('인식된 글'));
  });

  test('encode → decode 하면 같은 내용', () async {
    await a.scripts.add(
      Script(title: '원고', body: '본문입니다', createdAt: DateTime(2026)),
    );
    final snap = await exportSnapshot(a.db);
    expect(
      jsonEncode(decodeSnapshot(encodeSnapshot(snap)).toJson()),
      jsonEncode(snap.toJson()),
    );
  });

  test('모르는 버전이면 FormatException', () {
    expect(
      () => BackupSnapshot.fromJson({'version': 99}),
      throwsFormatException,
    );
  });

  test('B의 새 원고·녹음·메모가 A로 들어오고, 녹음은 소리 없이 들어온다', () async {
    final id = await b.scripts.add(
      Script(title: 'B 원고', body: '가 나 다', createdAt: DateTime(2026)),
    );
    await b.record(id);
    await b.memos.save(
      Memo(
        scriptId: id,
        wordIndex: 1,
        kind: MemoKind.speed,
        text: '천천히',
        createdAt: DateTime(2026),
      ),
    );
    final r = await bIntoA();
    expect(r.added, 3);
    final s = await a.script('B 원고');
    final rec = (await a.sessions.forScript(s.id!)).single;
    expect(rec.audioPath, '');
    expect(rec.transcript, '인식된 글');
    expect((await a.memos.forScript(s.id!))[1]!.text, '천천히');
  });

  test('기본 원고 37개가 양쪽에 있어도 합친 뒤 37개, 폴더 4개', () async {
    for (final p in [a, b]) {
      await seedDefaultScripts(p.db, p.scripts);
      await seedNewsLibrary(p.db, p.scripts, p.folders);
    }
    await bIntoA();
    expect((await a.scripts.all()).length, 37);
    expect((await a.folders.all()).length, 4);
  });

  test('같은 원고를 양쪽에서 고치면 나중에 고친 쪽, 녹음은 양쪽 모두', () async {
    await a.scripts.add(
      Script(uid: 'same', title: '공통', body: '가 나', createdAt: DateTime(2026)),
    );
    await b.scripts.add(
      Script(uid: 'same', title: '공통', body: '가 나', createdAt: DateTime(2026)),
    );
    final sa = await a.script('공통'), sb = await b.script('공통');
    await a.scripts.setPauses(sa.id!, const {0: Pause.pause});
    await a.db.update(
      'scripts',
      {'updated_at': 1000},
      where: 'id = ?',
      whereArgs: [sa.id],
    );
    await b.scripts.setPauses(sb.id!, const {0: Pause.breath});
    await b.db.update(
      'scripts',
      {'updated_at': 2000},
      where: 'id = ?',
      whereArgs: [sb.id],
    );
    await a.record(sa.id!);
    await b.record(sb.id!);
    await bIntoA();
    expect(await a.scripts.pauses(await a.script('공통')), {0: Pause.breath});
    expect((await a.sessions.forScript(sa.id!)).length, 2);
  });

  test('B에서 지운 원고는 A에서도 지워진다 (A가 그 뒤에 고치지 않았으면)', () async {
    await a.scripts.add(
      Script(uid: 'gone', title: '지울 원고', body: '가', createdAt: DateTime(2026)),
    );
    await a.db.update(
      'scripts',
      {'updated_at': 1000},
      where: 'uid = ?',
      whereArgs: ['gone'],
    );
    await b.db.insert('deletions', {
      'uid': 'gone',
      'tbl': 'scripts',
      'deleted_at': 2000,
    });
    final r = await bIntoA();
    expect(r.deleted, 1);
    expect(await a.scripts.all(), isEmpty);
  });

  test('A가 지운 뒤에 B가 고쳤으면 남는다', () async {
    await b.scripts.add(
      Script(uid: 'kept', title: '살릴 원고', body: '가', createdAt: DateTime(2026)),
    );
    await b.db.update(
      'scripts',
      {'updated_at': 3000},
      where: 'uid = ?',
      whereArgs: ['kept'],
    );
    await a.db.insert('deletions', {
      'uid': 'kept',
      'tbl': 'scripts',
      'deleted_at': 2000,
    });
    await bIntoA();
    expect((await a.scripts.all()).single.title, '살릴 원고');
  });

  test('같은 원고·같은 어절의 메모가 양쪽에 있으면 실패하지 않고 나중 메모가 남는다', () async {
    for (final p in [a, b]) {
      await p.scripts.add(
        Script(
          uid: 'memo-s',
          title: '메모 원고',
          body: '가 나',
          createdAt: DateTime(2026),
        ),
      );
    }
    final ia = (await a.script('메모 원고')).id!,
        ib = (await b.script('메모 원고')).id!;
    await a.memos.save(
      Memo(
        scriptId: ia,
        wordIndex: 0,
        kind: MemoKind.speed,
        text: 'A 메모',
        createdAt: DateTime(2026),
      ),
    );
    await a.db.update('memos', {'updated_at': 1000});
    await b.memos.save(
      Memo(
        scriptId: ib,
        wordIndex: 0,
        kind: MemoKind.speed,
        text: 'B 메모',
        createdAt: DateTime(2026),
      ),
    );
    await b.db.update('memos', {'updated_at': 2000});
    await bIntoA();
    expect((await a.memos.forScript(ia))[0]!.text, 'B 메모');
    expect((await a.db.query('memos')).length, 1);
  });

  test('설정은 이 폰 값을 지키고 없을 때만 채운다', () async {
    await a.settings.setPace(400);
    await b.settings.setPace(300);
    await b.db.insert('settings', {'key': 'theme_mode', 'value': 'dark'});
    await bIntoA();
    expect(await a.settings.pace(), 400);
    expect(
      (await a.db.query(
        'settings',
        where: 'key = ?',
        whereArgs: ['theme_mode'],
      )).single['value'],
      'dark',
    );
  });

  test('원고 도전 기록은 원고 uid로 이어져 이 폰의 원고 키로 들어온다', () async {
    for (final p in [a, b]) {
      // 폰마다 정수 번호가 다르게 되도록 A에는 원고 하나를 먼저 넣는다.
      if (p == a) {
        await p.scripts.add(
          Script(title: '먼저', body: '가', createdAt: DateTime(2026)),
        );
      }
      await p.scripts.add(
        Script(
          uid: 'ch',
          title: '도전 원고',
          body: '가 나',
          createdAt: DateTime(2026),
        ),
      );
    }
    final ib = (await b.script('도전 원고')).id!;
    await b.challenges.add(scriptKey(ib), score(90));
    await b.challenges.add('twister:t1', score(80));
    await bIntoA();
    final ia = (await a.script('도전 원고')).id!;
    final best = await a.challenges.best();
    expect(best[scriptKey(ia)]!.score, 90);
    expect(best['twister:t1']!.score, 80);
  });

  test('합치기를 두 번 해도 늘어나지 않는다', () async {
    final id = await b.scripts.add(
      Script(title: 'B 원고', body: '가 나 다', createdAt: DateTime(2026)),
    );
    await b.record(id);
    await bIntoA();
    final r = await bIntoA();
    expect(r.added, 0);
    expect((await a.scripts.all()).length, 1);
    expect((await a.sessions.all()).length, 1);
  });

  test('이 폰에 있는 녹음 파일 경로는 합쳐도 그대로 둔다', () async {
    await a.scripts.add(
      Script(uid: 'x', title: '공통', body: '가', createdAt: DateTime(2026)),
    );
    final ia = (await a.script('공통')).id!;
    await a.record(ia, audio: 'C:/rec/mine.wav');
    await mergeSnapshot(b.db, await exportSnapshot(a.db));
    await mergeSnapshot(a.db, await exportSnapshot(b.db));
    expect(
      (await a.sessions.forScript(ia)).single.audioPath,
      'C:/rec/mine.wav',
    );
  });

  test('새 폰에 막 들어간 기본 원고는 예전 폰에서 고친 기본 원고를 덮지 않는다', () async {
    // A: 오래전에 설치해 기본 원고에 끊어 읽기를 고쳤다.
    await seedNewsLibrary(a.db, a.scripts, a.folders);
    final sa = await a.script(newsLibrary[0].title);
    await a.scripts.setPauses(sa.id!, const {0: Pause.breath});
    await a.db.update(
      'scripts',
      {'updated_at': 1000},
      where: 'id = ?',
      whereArgs: [sa.id],
    );
    // B: 오늘 새로 설치했다 (손대지 않음).
    await seedNewsLibrary(b.db, b.scripts, b.folders);
    await bIntoA();
    expect(await a.scripts.pauses(await a.script(newsLibrary[0].title)), {
      0: Pause.breath,
    });
  });

  test('예전 폰에서 지운 기본 원고는 새 폰과 합쳐도 되살아나지 않는다', () async {
    await seedNewsLibrary(a.db, a.scripts, a.folders);
    await a.scripts.delete((await a.script(newsLibrary[0].title)).id!);
    await a.db.update(
      'deletions',
      {'deleted_at': 1000},
      where: 'uid = ?',
      whereArgs: ['news-0'],
    );
    await seedNewsLibrary(b.db, b.scripts, b.folders);
    await bIntoA();
    expect(
      (await a.scripts.all()).where((s) => s.title == newsLibrary[0].title),
      isEmpty,
    );
    await mergeSnapshot(b.db, await exportSnapshot(a.db));
    expect(
      (await b.scripts.all()).where((s) => s.title == newsLibrary[0].title),
      isEmpty,
    );
  });
}
