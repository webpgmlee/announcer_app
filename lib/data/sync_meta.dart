import 'dart:math';

import 'package:sqflite/sqflite.dart';

/// 기록을 다른 폰과 맞추기 위한 표시들: 폰마다 같은 고유 번호(uid), 지운 표시, 마지막으로 바꾼 시각.

final _random = Random.secure();

/// 무작위 UUID v4.
String newUid() {
  final b = List<int>.generate(16, (_) => _random.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  String hex(int from, int to) =>
      [for (var i = from; i < to; i++) b[i].toRadixString(16).padLeft(2, '0')]
          .join();
  return '${hex(0, 4)}-${hex(4, 6)}-${hex(6, 8)}-${hex(8, 10)}-${hex(10, 16)}';
}

int _now(DateTime? at) => (at ?? DateTime.now()).millisecondsSinceEpoch;

/// 지운 기록의 표시를 남긴다 (이미 있으면 시각만 바꾼다).
Future<void> recordDeletion(
  DatabaseExecutor db,
  String table,
  String uid, {
  DateTime? at,
}) => db.insert('deletions', {
  'uid': uid,
  'tbl': table,
  'deleted_at': _now(at),
}, conflictAlgorithm: ConflictAlgorithm.replace);

const _changedKey = 'local_changed_at';

/// 이 폰 기록이 바뀌었음을 적는다 (자동 백업이 필요한지 판단).
Future<void> markChanged(DatabaseExecutor db, {DateTime? at}) => db.insert(
  'settings',
  {'key': _changedKey, 'value': '${_now(at)}'},
  conflictAlgorithm: ConflictAlgorithm.replace,
);

Future<DateTime?> localChangedAt(DatabaseExecutor db) async {
  final rows = await db.query(
    'settings',
    where: 'key = ?',
    whereArgs: [_changedKey],
  );
  final v = rows.isEmpty ? null : int.tryParse(rows.single['value'] as String);
  return v == null ? null : DateTime.fromMillisecondsSinceEpoch(v);
}
