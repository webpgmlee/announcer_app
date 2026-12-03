import 'package:sqflite/sqflite.dart';

import 'models.dart';
import 'sync_meta.dart';

class MemoRepository {
  MemoRepository(this._db);
  final Database _db;

  /// 원고의 메모. 어절 번호 → 메모.
  Future<Map<int, Memo>> forScript(int scriptId) async {
    final rows = await _db.query('memos', where: 'script_id = ?', whereArgs: [scriptId]);
    return {
      for (final r in rows)
        r['word_index'] as int: Memo(
          id: r['id'] as int,
          scriptId: r['script_id'] as int,
          wordIndex: r['word_index'] as int,
          kind: MemoKind.values.byName(r['kind'] as String),
          text: r['text'] as String,
          createdAt: DateTime.fromMillisecondsSinceEpoch(r['created_at'] as int),
          uid: r['uid'] as String?,
        ),
    };
  }

  /// 메모를 저장한다. 같은 어절의 메모는 바꾸고, 글이 비어 있으면 지운다.
  Future<void> save(Memo m) async {
    const where = 'script_id = ? AND word_index = ?';
    final args = [m.scriptId, m.wordIndex];
    final old = await _db.query('memos', columns: ['uid'], where: where, whereArgs: args);
    final oldUid = old.isEmpty ? null : old.single['uid'] as String?;
    if (m.text.trim().isEmpty) {
      await _db.delete('memos', where: where, whereArgs: args);
      if (oldUid != null) await recordDeletion(_db, 'memos', oldUid);
      await markChanged(_db);
      return;
    }
    await _db.insert(
      'memos',
      {
        'script_id': m.scriptId,
        'word_index': m.wordIndex,
        'kind': m.kind.name,
        'text': m.text.trim(),
        'created_at': m.createdAt.millisecondsSinceEpoch,
        // 같은 어절의 메모를 고치면 uid는 그대로 둔다.
        'uid': oldUid ?? m.uid ?? newUid(),
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await markChanged(_db);
  }

  Future<void> deleteForScript(int scriptId) async {
    final rows = await _db.query('memos', columns: ['uid'], where: 'script_id = ?', whereArgs: [scriptId]);
    await _db.delete('memos', where: 'script_id = ?', whereArgs: [scriptId]);
    for (final r in rows) {
      if (r['uid'] != null) await recordDeletion(_db, 'memos', r['uid'] as String);
    }
    await markChanged(_db);
  }
}
