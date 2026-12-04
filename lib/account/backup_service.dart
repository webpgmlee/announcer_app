import 'dart:io';

import 'package:sqflite/sqflite.dart';

import '../data/sync_meta.dart';
import 'audio_backup.dart';
import 's3_backup_store.dart';
import 'snapshot.dart';

const _lastBackupKey = 'last_backup_at';

/// 이 폰 기록과 계정 백업을 오가는 일: 올리기(먼저 합친 뒤), 불러와 합치기, 지우기.
class BackupService {
  BackupService(this._db, this._store, {this.audio, this.audioDir});
  final Database _db;
  final BackupStore _store;

  /// 녹음 파일 저장소. 없거나 녹음 백업을 껐으면 녹음 파일은 다루지 않는다.
  final AudioStore? audio;

  /// 백업에서 받은 녹음 파일을 둘 폴더.
  final Future<Directory> Function()? audioDir;

  /// 녹음 백업을 켰으면 녹음 파일을 맞춘다 (올리기·받기·지운 기록 정리).
  Future<AudioSyncReport?> _syncAudio() async {
    final a = audio, dir = audioDir;
    if (a == null || dir == null || !await audioBackupEnabled(_db)) return null;
    return syncAudio(_db, a, await dir());
  }

  Future<bool> hasRemote() async => await _store.read() != null;

  /// 원격 백업이 있으면 먼저 이 폰에 합치고, 합친 결과를 올린다.
  /// 두 폰을 번갈아 써도 한쪽 기록이 덮여 사라지지 않는다.
  Future<DateTime> backup({DateTime? now}) async {
    final remote = await _store.read();
    if (remote != null) await mergeSnapshot(_db, decodeSnapshot(remote));
    final at = now ?? DateTime.now();
    await _store.write(encodeSnapshot(await exportSnapshot(_db, now: at)));
    await _syncAudio();
    await _db.insert('settings', {
      'key': _lastBackupKey,
      'value': '${at.millisecondsSinceEpoch}',
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    return at;
  }

  /// 원격 백업을 이 폰 기록에 합치고, 녹음 백업을 켰으면 없는 녹음 파일을 받는다.
  /// 백업이 없으면 null.
  Future<MergeReport?> restore() async {
    final remote = await _store.read();
    if (remote == null) return null;
    final report = await mergeSnapshot(_db, decodeSnapshot(remote));
    await _syncAudio();
    return report;
  }

  /// 계정 백업을 지운다. 녹음 파일도 (녹음 백업을 껐어도) 모두 지운다.
  Future<void> deleteRemote() async {
    final a = audio;
    if (a != null) await deleteAllAudio(a);
    await _store.delete();
  }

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
