import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:sqflite/sqflite.dart';

import '../data/sync_meta.dart';

/// 계정 백업 파일: 이 폰의 글 기록 전체와 지운 표시. 녹음 소리와 녹음 파일 경로는 넣지 않는다.
/// 폰마다 다른 정수 번호(id) 대신 uid로 기록을 잇는다.
class BackupSnapshot {
  const BackupSnapshot({
    this.version = currentVersion,
    required this.exportedAt,
    required this.scripts,
    required this.folders,
    required this.memos,
    required this.sessions,
    required this.challenges,
    required this.deletions,
    required this.settings,
  });

  static const currentVersion = 1;

  final int version;
  final DateTime exportedAt;
  final List<Map<String, Object?>> scripts;
  final List<Map<String, Object?>> folders;
  final List<Map<String, Object?>> memos;
  final List<Map<String, Object?>> sessions;
  final List<Map<String, Object?>> challenges;
  final List<Map<String, Object?>> deletions;
  final Map<String, String> settings;

  Map<String, Object?> toJson() => {
    'version': version,
    'exportedAt': exportedAt.millisecondsSinceEpoch,
    'scripts': scripts,
    'folders': folders,
    'memos': memos,
    'sessions': sessions,
    'challenges': challenges,
    'deletions': deletions,
    'settings': settings,
  };

  factory BackupSnapshot.fromJson(Map<String, Object?> json) {
    if (json['version'] != currentVersion) {
      throw const FormatException('지원하지 않는 백업이에요');
    }
    List<Map<String, Object?>> rows(String key) => [
      for (final r in (json[key] as List? ?? const []))
        Map<String, Object?>.from(r as Map),
    ];
    return BackupSnapshot(
      exportedAt: DateTime.fromMillisecondsSinceEpoch(
        json['exportedAt'] as int,
      ),
      scripts: rows('scripts'),
      folders: rows('folders'),
      memos: rows('memos'),
      sessions: rows('sessions'),
      challenges: rows('challenges'),
      deletions: rows('deletions'),
      settings: Map<String, String>.from(json['settings'] as Map? ?? const {}),
    );
  }
}

/// 백업에 넣는 설정 (기기마다 다른 표시나 계정 정보는 넣지 않는다).
const backedUpSettings = ['pace', 'pace_en', 'theme_mode'];

const _scriptKeyPrefix = 'script:';

Uint8List encodeSnapshot(BackupSnapshot s) =>
    Uint8List.fromList(gzip.encode(utf8.encode(jsonEncode(s.toJson()))));

BackupSnapshot decodeSnapshot(Uint8List data) => BackupSnapshot.fromJson(
  jsonDecode(utf8.decode(gzip.decode(data))) as Map<String, Object?>,
);

Future<Map<int, String>> _uidsById(DatabaseExecutor db, String table) async => {
  for (final r in await db.query(table, columns: ['id', 'uid']))
    r['id'] as int: r['uid'] as String,
};

/// 이 폰의 글 기록을 백업 파일 내용으로 만든다.
Future<BackupSnapshot> exportSnapshot(Database db, {DateTime? now}) async {
  final folderUids = await _uidsById(db, 'folders');
  final scriptUids = await _uidsById(db, 'scripts');

  final folders = [
    for (final r in await db.query('folders'))
      {
        'uid': r['uid'],
        'name': r['name'],
        'created_at': r['created_at'],
        'updated_at': r['updated_at'],
      },
  ];
  final scripts = [
    for (final r in await db.query('scripts'))
      {
        'uid': r['uid'],
        'title': r['title'],
        'body': r['body'],
        'category': r['category'],
        'difficulty': r['difficulty'],
        'is_premium': r['is_premium'],
        'folder_uid': folderUids[r['folder_id']],
        'completed_at': r['completed_at'],
        'language': r['language'],
        'pause_json': r['pause_json'],
        'created_at': r['created_at'],
        'updated_at': r['updated_at'],
      },
  ];
  final memos = [
    for (final r in await db.query('memos'))
      if (scriptUids[r['script_id']] != null)
        {
          'uid': r['uid'],
          'script_uid': scriptUids[r['script_id']],
          'word_index': r['word_index'],
          'kind': r['kind'],
          'text': r['text'],
          'created_at': r['created_at'],
          'updated_at': r['updated_at'],
        },
  ];
  final sessions = [
    for (final r in await db.query('sessions'))
      if (scriptUids[r['script_id']] != null)
        {
          'uid': r['uid'],
          'script_uid': scriptUids[r['script_id']],
          'elapsed_ms': r['elapsed_ms'],
          'spm': r['spm'],
          'pitch_json': r['pitch_json'],
          'marks_json': r['marks_json'],
          'transcript': r['transcript'],
          'created_at': r['created_at'],
        },
  ];
  final challenges = <Map<String, Object?>>[];
  for (final r in await db.query('challenge_results')) {
    final key = r['challenge_key'] as String;
    String? scriptUid;
    if (key.startsWith(_scriptKeyPrefix)) {
      scriptUid =
          scriptUids[int.tryParse(key.substring(_scriptKeyPrefix.length))];
      if (scriptUid == null) continue;
    }
    challenges.add({
      'uid': r['uid'],
      'challenge_key': scriptUid == null ? key : _scriptKeyPrefix,
      'script_uid': scriptUid,
      'score': r['score'],
      'accuracy': r['accuracy'],
      'speed': r['speed'],
      'stars': r['stars'],
      'created_at': r['created_at'],
    });
  }
  final settings = {
    for (final r in await db.query(
      'settings',
      where: 'key IN (${List.filled(backedUpSettings.length, '?').join(',')})',
      whereArgs: backedUpSettings,
    ))
      r['key'] as String: r['value'] as String,
  };
  return BackupSnapshot(
    exportedAt: now ?? DateTime.now(),
    scripts: scripts,
    folders: folders,
    memos: memos,
    sessions: sessions,
    challenges: challenges,
    deletions: [
      for (final r in await db.query('deletions'))
        {'uid': r['uid'], 'tbl': r['tbl'], 'deleted_at': r['deleted_at']},
    ],
    settings: settings,
  );
}

class MergeReport {
  const MergeReport({this.added = 0, this.updated = 0, this.deleted = 0});
  final int added;
  final int updated;
  final int deleted;
  bool get changed => added + updated + deleted > 0;
}

int _time(Map<String, Object?> r) =>
    (r['updated_at'] ?? r['created_at']) as int? ?? 0;

/// 백업을 이 폰 기록에 합친다 (한 트랜잭션).
/// - 이 폰에 없는 기록은 추가 (연습 기록은 녹음 소리 없이).
/// - 둘 다 있으면 나중에 고친 쪽.
/// - 지운 표시가 기록보다 늦으면 지운다. 이 폰에서 먼저 지운 기록은 다시 들이지 않는다.
/// - 설정은 이 폰에 없을 때만.
Future<MergeReport> mergeSnapshot(Database db, BackupSnapshot remote) async {
  var added = 0, updated = 0, deleted = 0;
  final orphanAudio = <String>[];

  await db.transaction((txn) async {
    // 지운 표시: 이 폰 것과 받은 것을 합쳐 늦은 시각으로.
    final deletedAt = <String, int>{
      for (final r in await txn.query('deletions'))
        r['uid'] as String: r['deleted_at'] as int,
    };
    for (final d in remote.deletions) {
      final uid = d['uid'] as String, at = d['deleted_at'] as int;
      if ((deletedAt[uid] ?? -1) < at) {
        deletedAt[uid] = at;
        await txn.insert('deletions', {
          'uid': uid,
          'tbl': d['tbl'],
          'deleted_at': at,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    }
    bool deletedAfter(String uid, int time) => (deletedAt[uid] ?? -1) > time;

    Future<Map<String, Map<String, Object?>>> byUid(String table) async => {
      for (final r in await txn.query(table)) r['uid'] as String: r,
    };

    // 폴더 (이름이 같으면 같은 폴더로 본다: 이름은 겹칠 수 없다).
    final localFolders = await byUid('folders');
    final folderIdByUid = {
      for (final e in localFolders.entries) e.key: e.value['id'] as int,
    };
    for (final f in remote.folders) {
      final uid = f['uid'] as String;
      if (deletedAfter(uid, _time(f))) continue;
      final local = localFolders[uid];
      if (local == null) {
        final same = await txn.query(
          'folders',
          columns: ['id'],
          where: 'name = ?',
          whereArgs: [f['name']],
        );
        if (same.isNotEmpty) {
          folderIdByUid[uid] = same.single['id'] as int;
          continue;
        }
        folderIdByUid[uid] = await txn.insert('folders', {
          'uid': uid,
          'name': f['name'],
          'created_at': f['created_at'],
          'updated_at': f['updated_at'],
        });
        added++;
      } else if (_time(f) > _time(local)) {
        final clash = await txn.query(
          'folders',
          columns: ['id'],
          where: 'name = ? AND id != ?',
          whereArgs: [f['name'], local['id']],
        );
        if (clash.isEmpty) {
          await txn.update(
            'folders',
            {'name': f['name'], 'updated_at': f['updated_at']},
            where: 'id = ?',
            whereArgs: [local['id']],
          );
          updated++;
        }
      }
    }

    // 원고
    final localScripts = await byUid('scripts');
    final scriptIdByUid = {
      for (final e in localScripts.entries) e.key: e.value['id'] as int,
    };
    for (final s in remote.scripts) {
      final uid = s['uid'] as String;
      if (deletedAfter(uid, _time(s))) continue;
      final values = {
        'title': s['title'],
        'body': s['body'],
        'category': s['category'],
        'difficulty': s['difficulty'],
        'is_premium': s['is_premium'] ?? 0,
        'folder_id': folderIdByUid[s['folder_uid']],
        'completed_at': s['completed_at'],
        'language': s['language'] ?? 'ko',
        'pause_json': s['pause_json'],
        'updated_at': s['updated_at'],
      };
      final local = localScripts[uid];
      if (local == null) {
        scriptIdByUid[uid] = await txn.insert('scripts', {
          ...values,
          'uid': uid,
          'created_at': s['created_at'],
        });
        added++;
      } else if (_time(s) > _time(local)) {
        await txn.update(
          'scripts',
          values,
          where: 'id = ?',
          whereArgs: [local['id']],
        );
        updated++;
      }
    }

    // 메모: uid가 달라도 (원고, 어절)이 같으면 같은 메모로 보고 나중 것을 남긴다.
    final localMemos = await byUid('memos');
    for (final m in remote.memos) {
      final uid = m['uid'] as String;
      final scriptId = scriptIdByUid[m['script_uid']];
      if (scriptId == null || deletedAfter(uid, _time(m))) continue;
      var local = localMemos[uid];
      if (local == null) {
        final atPlace = await txn.query(
          'memos',
          where: 'script_id = ? AND word_index = ?',
          whereArgs: [scriptId, m['word_index']],
        );
        if (atPlace.isNotEmpty) local = atPlace.single;
      }
      final values = {
        'uid': uid,
        'script_id': scriptId,
        'word_index': m['word_index'],
        'kind': m['kind'],
        'text': m['text'],
        'created_at': m['created_at'],
        'updated_at': m['updated_at'],
      };
      if (local == null) {
        await txn.insert('memos', values);
        added++;
      } else if (_time(m) > _time(local)) {
        await txn.update(
          'memos',
          values,
          where: 'id = ?',
          whereArgs: [local['id']],
        );
        updated++;
      }
    }

    // 연습 기록 (바뀌지 않는다): 없으면 녹음 소리 없이 추가.
    final localSessions = await byUid('sessions');
    for (final r in remote.sessions) {
      final uid = r['uid'] as String;
      final scriptId = scriptIdByUid[r['script_uid']];
      if (scriptId == null ||
          localSessions.containsKey(uid) ||
          deletedAfter(uid, _time(r)))
        continue;
      await txn.insert('sessions', {
        'uid': uid,
        'script_id': scriptId,
        'audio_path': '',
        'elapsed_ms': r['elapsed_ms'],
        'spm': r['spm'],
        'pitch_json': r['pitch_json'],
        'marks_json': r['marks_json'],
        'transcript': r['transcript'],
        'created_at': r['created_at'],
      });
      added++;
    }

    // 퍼펙트딕션 도전 기록 (바뀌지 않는다). 원고 도전은 이 폰의 원고 번호로 키를 다시 만든다.
    final localChallenges = await byUid('challenge_results');
    for (final c in remote.challenges) {
      final uid = c['uid'] as String;
      if (localChallenges.containsKey(uid) || deletedAfter(uid, _time(c)))
        continue;
      final scriptUid = c['script_uid'] as String?;
      String key = c['challenge_key'] as String;
      if (scriptUid != null) {
        final id = scriptIdByUid[scriptUid];
        if (id == null) continue;
        key = '$_scriptKeyPrefix$id';
      }
      await txn.insert('challenge_results', {
        'uid': uid,
        'challenge_key': key,
        'score': c['score'],
        'accuracy': c['accuracy'],
        'speed': c['speed'],
        'stars': c['stars'],
        'created_at': c['created_at'],
      });
      added++;
    }

    // 지운 표시가 기록보다 늦으면 이 폰에서도 지운다.
    for (final e in deletedAt.entries) {
      for (final table in [
        'scripts',
        'folders',
        'memos',
        'sessions',
        'challenge_results',
      ]) {
        final rows = await txn.query(
          table,
          where: 'uid = ?',
          whereArgs: [e.key],
        );
        if (rows.isEmpty || _time(rows.single) >= e.value) continue;
        final id = rows.single['id'];
        if (table == 'scripts') {
          for (final s in await txn.query(
            'sessions',
            where: 'script_id = ?',
            whereArgs: [id],
          )) {
            orphanAudio.add(s['audio_path'] as String);
            await recordDeletion(txn, 'sessions', s['uid'] as String);
          }
          for (final m in await txn.query(
            'memos',
            columns: ['uid'],
            where: 'script_id = ?',
            whereArgs: [id],
          )) {
            await recordDeletion(txn, 'memos', m['uid'] as String);
          }
          await txn.delete('sessions', where: 'script_id = ?', whereArgs: [id]);
          await txn.delete('memos', where: 'script_id = ?', whereArgs: [id]);
        } else if (table == 'folders') {
          await txn.update(
            'scripts',
            {'folder_id': null},
            where: 'folder_id = ?',
            whereArgs: [id],
          );
        } else if (table == 'sessions') {
          orphanAudio.add(rows.single['audio_path'] as String);
        }
        await txn.delete(table, where: 'id = ?', whereArgs: [id]);
        deleted++;
      }
    }

    // 설정은 이 폰에 없을 때만.
    for (final e in remote.settings.entries) {
      if (!backedUpSettings.contains(e.key)) continue;
      await txn.insert('settings', {
        'key': e.key,
        'value': e.value,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    }

    if (added + updated + deleted > 0) await markChanged(txn);
  });

  for (final path in orphanAudio) {
    if (path.isEmpty) continue;
    final f = File(path);
    if (f.existsSync()) f.deleteSync();
  }
  return MergeReport(added: added, updated: updated, deleted: deleted);
}
