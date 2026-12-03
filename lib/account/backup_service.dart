import 'package:sqflite/sqflite.dart';

import '../data/sync_meta.dart';
import 's3_backup_store.dart';
import 'snapshot.dart';

const _lastBackupKey = 'last_backup_at';

/// 이 폰 기록과 계정 백업을 오가는 일: 올리기(먼저 합친 뒤), 불러와 합치기, 지우기.
class BackupService {
  BackupService(this._db, this._store);
  final Database _db;
  final BackupStore _store;

  Future<bool> hasRemote() async => await _store.read() != null;

  /// 원격 백업이 있으면 먼저 이 폰에 합치고, 합친 결과를 올린다.
  /// 두 폰을 번갈아 써도 한쪽 기록이 덮여 사라지지 않는다.
  Future<DateTime> backup({DateTime? now}) async {
    final remote = await _store.read();
    if (remote != null) await mergeSnapshot(_db, decodeSnapshot(remote));
    final at = now ?? DateTime.now();
    await _store.write(encodeSnapshot(await exportSnapshot(_db, now: at)));
    await _db.insert('settings', {
      'key': _lastBackupKey,
      'value': '${at.millisecondsSinceEpoch}',
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    return at;
  }

  /// 원격 백업을 이 폰 기록에 합친다. 백업이 없으면 null.
  Future<MergeReport?> restore() async {
    final remote = await _store.read();
    if (remote == null) return null;
    return mergeSnapshot(_db, decodeSnapshot(remote));
  }

  Future<void> deleteRemote() => _store.delete();

  Future<DateTime?> lastBackupAt() async {
    final rows = await _db.query(
      'settings',
      where: 'key = ?',
      whereArgs: [_lastBackupKey],
    );
    final v = rows.isEmpty
        ? null
        : int.tryParse(rows.single['value'] as String);
    return v == null ? null : DateTime.fromMillisecondsSinceEpoch(v);
  }

  /// 마지막 백업 뒤에 이 폰 기록이 바뀌었는지.
  Future<bool> needsBackup() async {
    final changed = await localChangedAt(_db);
    final last = await lastBackupAt();
    if (changed == null) return last == null;
    return last == null || changed.isAfter(last);
  }
}
