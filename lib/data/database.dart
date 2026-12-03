import 'package:sqflite/sqflite.dart';

import '../analysis/language.dart';
import 'default_scripts.dart';
import 'folder_repository.dart';
import 'news_library.dart';
import 'sync_meta.dart';

/// 현재 DB 스키마 버전. 올릴 때는 [_migrations]에 단계를 추가만 한다.
/// 테이블을 지우거나 다시 만들지 않는다 (기록 보존, 스펙 4장).
const currentSchemaVersion = 9;

/// _migrations[i]는 버전 i+1로 올리는 단계다.
final List<Future<void> Function(Database db)> _migrations = [
  // v1: 원고와 연습 기록
  (db) async {
    await db.execute('''
      CREATE TABLE scripts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        body TEXT NOT NULL,
        category TEXT,
        difficulty INTEGER,
        is_premium INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL
      )''');
    await db.execute('''
      CREATE TABLE sessions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        script_id INTEGER NOT NULL REFERENCES scripts(id),
        audio_path TEXT NOT NULL,
        elapsed_ms INTEGER NOT NULL,
        spm REAL NOT NULL,
        pitch_json TEXT NOT NULL,
        marks_json TEXT,
        created_at INTEGER NOT NULL
      )''');
    await db.execute('CREATE INDEX sessions_script ON sessions(script_id)');
  },
  // v2: 인식된 글 저장
  (db) async {
    await db.execute('ALTER TABLE sessions ADD COLUMN transcript TEXT');
  },
  // v3: 끊어 읽기 표시와 어절 메모
  (db) async {
    await db.execute('ALTER TABLE scripts ADD COLUMN pause_json TEXT');
    await db.execute('''
      CREATE TABLE memos (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        script_id INTEGER NOT NULL REFERENCES scripts(id),
        word_index INTEGER NOT NULL,
        kind TEXT NOT NULL,
        text TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        UNIQUE (script_id, word_index)
      )''');
  },
  // v4: 앱 설정 (진행 속도 등)
  (db) async {
    await db.execute('CREATE TABLE settings (key TEXT PRIMARY KEY, value TEXT NOT NULL)');
  },
  // v5: 원고 폴더
  (db) async {
    await db.execute('''
      CREATE TABLE folders (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE,
        created_at INTEGER NOT NULL
      )''');
    await db.execute('ALTER TABLE scripts ADD COLUMN folder_id INTEGER REFERENCES folders(id)');
  },
  // v6: 연습 완료 시각 (이보다 나중에 녹음하면 다시 연습 중)
  (db) async {
    await db.execute('ALTER TABLE scripts ADD COLUMN completed_at INTEGER');
  },
  // v7: 퍼펙트딕션 도전 기록 (점수만, 녹음은 남기지 않음)
  (db) async {
    await db.execute('''
      CREATE TABLE challenge_results (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        challenge_key TEXT NOT NULL,
        score INTEGER NOT NULL,
        accuracy REAL NOT NULL,
        speed REAL NOT NULL,
        stars INTEGER NOT NULL,
        created_at INTEGER NOT NULL
      )''');
    await db.execute('CREATE INDEX challenge_key_idx ON challenge_results(challenge_key)');
  },
  // v8: 원고 언어 (ko/en). 이미 있는 원고는 본문 글자로 정한다.
  (db) async {
    await db.execute("ALTER TABLE scripts ADD COLUMN language TEXT NOT NULL DEFAULT 'ko'");
    for (final r in await db.query('scripts', columns: ['id', 'body'])) {
      final lang = detectLanguage(r['body'] as String);
      if (lang != ScriptLanguage.ko) {
        await db.update('scripts', {'language': lang.code}, where: 'id = ?', whereArgs: [r['id']]);
      }
    }
  },
  // v9: 다른 폰과 맞추기 위한 고유 번호(uid), 고친 시각, 지운 표시.
  // 앱에 처음부터 들어 있는 원고·폴더는 폰마다 같은 uid를 받는다 (합칠 때 두 벌이 되지 않게).
  (db) async {
    const withUid = ['scripts', 'folders', 'sessions', 'memos', 'challenge_results'];
    for (final t in withUid) {
      await db.execute('ALTER TABLE $t ADD COLUMN uid TEXT');
    }
    for (final t in ['scripts', 'folders', 'memos']) {
      await db.execute('ALTER TABLE $t ADD COLUMN updated_at INTEGER');
      await db.execute('UPDATE $t SET updated_at = created_at');
    }
    await db.execute('CREATE TABLE deletions ('
        'uid TEXT PRIMARY KEY, tbl TEXT NOT NULL, deleted_at INTEGER NOT NULL)');

    final taken = <String>{};
    for (final r in await db.query('scripts', columns: ['id', 'title', 'body'])) {
      var uid = seededScriptUid(r['title'] as String, r['body'] as String);
      if (uid == null || !taken.add(uid)) uid = newUid();
      await db.update('scripts', {'uid': uid}, where: 'id = ?', whereArgs: [r['id']]);
    }
    for (final r in await db.query('folders', columns: ['id', 'name'])) {
      final name = r['name'] as String;
      final uid = defaultFolderNames.contains(name) ? defaultFolderUid(name) : newUid();
      await db.update('folders', {'uid': uid}, where: 'id = ?', whereArgs: [r['id']]);
    }
    for (final t in ['sessions', 'memos', 'challenge_results']) {
      for (final r in await db.query(t, columns: ['id'])) {
        await db.update(t, {'uid': newUid()}, where: 'id = ?', whereArgs: [r['id']]);
      }
    }
    for (final t in withUid) {
      await db.execute('CREATE UNIQUE INDEX ${t}_uid ON $t(uid)');
    }
  },
];

/// 앱에 들어 있는 기본 원고면 정해진 uid, 아니면 null (제목·본문이 모두 같을 때만).
String? seededScriptUid(String title, String body) {
  for (var i = 0; i < newsLibrary.length; i++) {
    if (newsLibrary[i].title == title && newsLibrary[i].body == body) return newsUid(i);
  }
  for (final d in defaultScripts) {
    if (d.title == title && d.body == body) return d.uid;
  }
  return null;
}

Future<Database> openAppDatabase(
  String path, {
  DatabaseFactory? factory,
  int version = currentSchemaVersion,
}) {
  Future<void> migrate(Database db, int from, int to) async {
    for (var v = from; v < to; v++) {
      await _migrations[v](db);
    }
  }

  return (factory ?? databaseFactory).openDatabase(
    path,
    options: OpenDatabaseOptions(
      version: version,
      onCreate: (db, v) => migrate(db, 0, v),
      onUpgrade: (db, from, to) => migrate(db, from, to),
    ),
  );
}
