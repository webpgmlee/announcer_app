import 'dart:io';
import 'dart:typed_data';

import 'package:aws_common/aws_common.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 's3_backup_store.dart';

/// 녹음 파일 백업을 켰는지 (이 폰 설정, 백업에는 넣지 않는다). 기본은 꺼짐.
const backupAudioKey = 'backup_audio';

Future<bool> audioBackupEnabled(DatabaseExecutor db) async {
  final rows = await db.query(
    'settings',
    where: 'key = ?',
    whereArgs: [backupAudioKey],
  );
  return rows.isNotEmpty && rows.single['value'] == '1';
}

Future<void> setAudioBackupEnabled(DatabaseExecutor db, bool on) => db.insert(
  'settings',
  {'key': backupAudioKey, 'value': on ? '1' : '0'},
  conflictAlgorithm: ConflictAlgorithm.replace,
);

/// 계정 백업 안의 녹음 파일들. 연습 기록 uid 하나에 파일 하나.
abstract class AudioStore {
  /// 올라가 있는 녹음 파일들의 연습 기록 uid.
  Future<Set<String>> list();

  /// 없으면 null.
  Future<Uint8List?> get(String uid);
  Future<void> put(String uid, Uint8List data);
  Future<void> delete(String uid);
}

/// S3 `private/<identityId>/audio/<uid>.wav`.
class S3AudioStore implements AudioStore {
  S3AudioStore(this._s3);
  final S3Client _s3;

  static const _dir = 'audio/';
  String _key(String uid) => _s3.keyFor('$_dir$uid.wav');

  @override
  Future<Set<String>> list() async {
    final prefix = _s3.keyFor(_dir);
    return {
      for (final k in await _s3.list(_dir))
        if (k.startsWith(prefix) && k.endsWith('.wav'))
          k.substring(prefix.length, k.length - '.wav'.length),
    };
  }

  @override
  Future<Uint8List?> get(String uid) async {
    final res = await _s3.send(AWSHttpMethod.get, key: _key(uid));
    if (res.statusCode == 404) return null;
    if (res.statusCode != 200) {
      throw BackupException('녹음 파일을 받지 못했어요 (${res.statusCode})');
    }
    return res.bodyBytes;
  }

  @override
  Future<void> put(String uid, Uint8List data) async {
    final res = await _s3.send(
      AWSHttpMethod.put,
      key: _key(uid),
      body: data,
      contentType: 'audio/wav',
    );
    if (res.statusCode != 200) {
      throw BackupException('녹음 파일을 올리지 못했어요 (${res.statusCode})');
    }
  }

  @override
  Future<void> delete(String uid) async {
    final res = await _s3.send(AWSHttpMethod.delete, key: _key(uid));
    if (!S3Client.deleted(res.statusCode)) {
      throw BackupException('녹음 파일을 지우지 못했어요 (${res.statusCode})');
    }
  }
}

typedef AudioSyncReport = ({int uploaded, int downloaded, int removed});

/// 이 폰 녹음 파일과 계정 백업의 녹음 파일을 맞춘다.
/// - 이 폰에만 있는 녹음은 올린다.
/// - 이 폰 기록에 소리가 없고 백업에 있으면 받아서 [dir]에 둔다.
/// - 지운 연습 기록(삭제 표시가 있는 uid)의 녹음은 백업에서도 지운다.
Future<AudioSyncReport> syncAudio(
  Database db,
  AudioStore store,
  Directory dir,
) async {
  final remote = await store.list();
  var uploaded = 0, downloaded = 0, removed = 0;
  final rows = await db.query(
    'sessions',
    columns: ['id', 'uid', 'audio_path'],
    where: 'uid IS NOT NULL',
  );
  for (final r in rows) {
    final uid = r['uid'] as String;
    final path = r['audio_path'] as String? ?? '';
    final file = path.isEmpty ? null : File(path);
    final hasLocal = file != null && file.existsSync();
    if (hasLocal && !remote.contains(uid)) {
      await store.put(uid, await file.readAsBytes());
      uploaded++;
    } else if (!hasLocal && remote.contains(uid)) {
      final data = await store.get(uid);
      if (data == null) continue;
      final target = File(p.join(dir.path, '$uid.wav'));
      await target.writeAsBytes(data, flush: true);
      await db.update(
        'sessions',
        {'audio_path': target.path},
        where: 'id = ?',
        whereArgs: [r['id']],
      );
      downloaded++;
    }
  }
  final live = {for (final r in rows) r['uid'] as String};
  final gone = {
    for (final d in await db.query(
      'deletions',
      columns: ['uid'],
      where: 'tbl = ?',
      whereArgs: ['sessions'],
    ))
      d['uid'] as String,
  };
  for (final uid in remote) {
    if (!live.contains(uid) && gone.contains(uid)) {
      await store.delete(uid);
      removed++;
    }
  }
  return (uploaded: uploaded, downloaded: downloaded, removed: removed);
}

/// 백업에 올라간 녹음 파일을 모두 지운다.
Future<void> deleteAllAudio(AudioStore store) async {
  for (final uid in await store.list()) {
    await store.delete(uid);
  }
}
