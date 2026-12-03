import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../analysis/language.dart';
import '../analysis/script_layout.dart';
import 'memo_repository.dart';
import 'models.dart';
import 'session_repository.dart';
import 'sync_meta.dart';

class ScriptRepository {
  ScriptRepository(this._db, this._sessions);
  final Database _db;
  final SessionRepository _sessions;

  /// 원고를 저장한다. 본문이 비어 있거나 공백뿐이면 [ArgumentError].
  Future<int> add(Script s) async {
    if (s.body.trim().isEmpty) {
      throw ArgumentError.value(s.body, 'body', '원고 본문이 비어 있어요');
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    final id = await _db.insert('scripts', {
      'uid': s.uid ?? newUid(),
      'updated_at': now,
      'title': s.title,
      'body': s.body,
      'category': s.category,
      'difficulty': s.difficulty,
      'is_premium': s.isPremium ? 1 : 0,
      'folder_id': s.folderId,
      'language': s.lang.code,
      'created_at': s.createdAt.millisecondsSinceEpoch,
    });
    await markChanged(_db);
    return id;
  }

  /// 원고 한 줄을 고치고, 고친 시각과 "바뀜" 표시를 남긴다.
  Future<void> _touch(int scriptId, Map<String, Object?> values) async {
    await _db.update('scripts', {...values, 'updated_at': DateTime.now().millisecondsSinceEpoch},
        where: 'id = ?', whereArgs: [scriptId]);
    await markChanged(_db);
  }

  /// 최근에 추가한 원고부터.
  Future<List<Script>> all() async {
    final rows =
        await _db.query('scripts', orderBy: 'created_at DESC, id DESC');
    return rows
        .map((r) => Script(
              id: r['id'] as int,
              title: r['title'] as String,
              body: r['body'] as String,
              category: r['category'] as String?,
              difficulty: r['difficulty'] as int?,
              isPremium: r['is_premium'] == 1,
              folderId: r['folder_id'] as int?,
              completedAt: r['completed_at'] == null
                  ? null
                  : DateTime.fromMillisecondsSinceEpoch(r['completed_at'] as int),
              language: ScriptLanguage.fromCode(r['language'] as String?),
              uid: r['uid'] as String?,
              createdAt:
                  DateTime.fromMillisecondsSinceEpoch(r['created_at'] as int),
            ))
        .toList();
  }

  /// 원고와 그 연습 기록, 오디오 파일, 메모를 함께 지운다.
  Future<void> delete(int id) async {
    await _sessions.deleteForScript(id);
    await MemoRepository(_db).deleteForScript(id);
    final rows = await _db.query('scripts', columns: ['uid'], where: 'id = ?', whereArgs: [id]);
    await _db.delete('scripts', where: 'id = ?', whereArgs: [id]);
    for (final r in rows) {
      if (r['uid'] != null) await recordDeletion(_db, 'scripts', r['uid'] as String);
    }
    await markChanged(_db);
  }

  /// 원고의 끊어 읽기 표시. 아직 없으면(예전 원고, 새 원고) 문장부호로 만들어 저장한다.
  Future<Map<int, Pause>> pauses(Script s) async {
    final rows = await _db.query('scripts',
        columns: ['pause_json'], where: 'id = ?', whereArgs: [s.id]);
    final json = rows.isEmpty ? null : rows.single['pause_json'] as String?;
    if (json != null) {
      return {
        for (final e in (jsonDecode(json) as Map<String, dynamic>).entries)
          int.parse(e.key): Pause.values.byName(e.value as String),
      };
    }
    final auto = autoPauses(scriptWords(s.body));
    await _db.update('scripts', {'pause_json': _encodePauses(auto)},
        where: 'id = ?', whereArgs: [s.id]);
    return auto;
  }

  Future<void> setPauses(int scriptId, Map<int, Pause> pauses) =>
      _touch(scriptId, {'pause_json': _encodePauses(pauses)});

  static String _encodePauses(Map<int, Pause> pauses) => jsonEncode({
        for (final e in pauses.entries)
          if (e.value != Pause.none) '${e.key}': e.value.name,
      });

  /// "연습 완료": 연습 중 목록에서 빼서 분야 목록으로 돌려보낸다. 다시 녹음하면 연습 중이 된다.
  Future<void> markCompleted(int scriptId, {DateTime? at}) =>
      _touch(scriptId, {'completed_at': (at ?? DateTime.now()).millisecondsSinceEpoch});

  /// 원고를 다른 폴더로 옮긴다. [folderId]가 null이면 폴더 없음.
  /// 원고 언어를 바꾼다 (자동으로 정한 값이 틀렸을 때).
  Future<void> setLanguage(int scriptId, ScriptLanguage language) =>
      _touch(scriptId, {'language': language.code});

  Future<void> moveToFolder(int scriptId, int? folderId) =>
      _touch(scriptId, {'folder_id': folderId});

  /// 원고를 복제한다. 제목 뒤에 "(복사본)"을 붙이고 끊어 읽기 표시와 메모를 복사한다.
  /// 녹음 기록은 복사하지 않는다. 새 원고 번호를 돌려준다.
  Future<int> duplicate(Script s) async {
    final pauseMarks = await pauses(s);
    final id = await add(Script(
      title: '${s.title} (복사본)',
      body: s.body,
      category: s.category,
      difficulty: s.difficulty,
      isPremium: s.isPremium,
      folderId: s.folderId,
      language: s.lang,
      createdAt: DateTime.now(),
    ));
    await setPauses(id, pauseMarks);
    final memos = MemoRepository(_db);
    for (final m in (await memos.forScript(s.id!)).values) {
      await memos.save(Memo(
        scriptId: id,
        wordIndex: m.wordIndex,
        kind: m.kind,
        text: m.text,
        createdAt: m.createdAt,
      ));
    }
    return id;
  }
}
