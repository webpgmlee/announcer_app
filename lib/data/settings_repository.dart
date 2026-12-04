// ignore: deprecated_member_use
import 'package:flutter/material.dart' show ThemeMode;
import 'package:sqflite/sqflite.dart';

import '../analysis/language.dart';
import '../audio/speaker.dart';

/// 앱 설정: 노래방식 진행 속도(언어별: 한국어 1분당 음절, 영어 WPM), 화면 테마.
class SettingsRepository {
  SettingsRepository(this._db);
  final Database _db;

  /// 한국어는 예전 키를 그대로 쓴다 (이미 저장한 속도 유지).
  static String _paceKey(ScriptLanguage l) =>
      l == ScriptLanguage.ko ? 'pace' : 'pace_${l.code}';
  static const _themeKey = 'theme_mode';
  static const _voiceKey = 'tts_voice';

  /// 저장된 속도. 없거나 깨졌으면 언어의 기본값(한국어 350, 영어 150), 범위 밖이면 범위로 맞춘다.
  Future<double> pace([ScriptLanguage language = ScriptLanguage.ko]) async {
    final rows = await _db.query(
      'settings',
      columns: ['value'],
      where: 'key = ?',
      whereArgs: [_paceKey(language)],
    );
    final v = rows.isEmpty
        ? null
        : double.tryParse(rows.single['value'] as String);
    return v == null ? language.pace.defaultPace : language.pace.clamp(v);
  }

  Future<void> setPace(
    double pace, [
    ScriptLanguage language = ScriptLanguage.ko,
  ]) => _db.insert('settings', {
    'key': _paceKey(language),
    'value': language.pace.clamp(pace).toString(),
  }, conflictAlgorithm: ConflictAlgorithm.replace);

  /// 화면 테마. 저장한 적이 없거나 깨졌으면 기기 설정을 따른다.
  Future<ThemeMode> themeMode() async {
    final rows = await _db.query(
      'settings',
      columns: ['value'],
      where: 'key = ?',
      whereArgs: [_themeKey],
    );
    final v = rows.isEmpty ? null : rows.single['value'] as String;
    return ThemeMode.values.where((m) => m.name == v).firstOrNull ??
        ThemeMode.system;
  }

  Future<void> setThemeMode(ThemeMode mode) => _db.insert('settings', {
    'key': _themeKey,
    'value': mode.name,
  }, conflictAlgorithm: ConflictAlgorithm.replace);

  /// 올바른 소리를 들려줄 목소리. 저장한 적이 없으면 여성.
  Future<VoiceGender> voiceGender() async {
    final rows = await _db.query(
      'settings',
      columns: ['value'],
      where: 'key = ?',
      whereArgs: [_voiceKey],
    );
    return VoiceGender.fromName(
      rows.isEmpty ? null : rows.single['value'] as String,
    );
  }

  Future<void> setVoiceGender(VoiceGender v) => _db.insert('settings', {
    'key': _voiceKey,
    'value': v.name,
  }, conflictAlgorithm: ConflictAlgorithm.replace);
}
