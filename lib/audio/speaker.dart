import 'package:flutter_tts/flutter_tts.dart';

import '../analysis/language.dart';

/// 올바른 소리를 들려줄 목소리.
enum VoiceGender {
  female('여성'),
  male('남성');

  const VoiceGender(this.label);
  final String label;

  static VoiceGender fromName(String? name) =>
      values.where((v) => v.name == name).firstOrNull ?? female;
}

/// 원고 글을 소리 내어 읽어 준다 (폰의 음성 합성).
abstract class Speaker {
  Future<void> speak(
    String text, {
    required ScriptLanguage language,
    required VoiceGender voice,
  });
  Future<void> stop();
}

/// 폰에 깔린 음성 합성 엔진의 목소리 하나.
typedef TtsVoice = ({String name, String locale, String? gender});

/// 구글 음성 합성 엔진의 목소리 이름(예: ko-kr-x-ism-local)에 들어 있는 성별 표시.
const _femaleIds = {'ism', 'kob', 'sfg', 'tpc', 'tpf', 'iob', 'iog'};
const _maleIds = {'jun', 'koc', 'kod', 'iol', 'iom', 'tpd'};

VoiceGender? _genderOf(TtsVoice v) {
  final g = v.gender?.toLowerCase();
  if (g == 'female') return VoiceGender.female;
  if (g == 'male') return VoiceGender.male;
  final name = v.name.toLowerCase();
  if (_femaleIds.any((id) => name.contains('-x-$id')))
    return VoiceGender.female;
  if (_maleIds.any((id) => name.contains('-x-$id'))) return VoiceGender.male;
  if (name.contains('female')) return VoiceGender.female;
  if (name.contains('male')) return VoiceGender.male;
  return null;
}

/// [voices]에서 [language]와 [gender]에 맞는 목소리를 고른다.
/// 폰 안에서 만드는 목소리(이름에 network가 없는 것)를 먼저 고르고, 없으면 null.
TtsVoice? pickVoice(
  List<TtsVoice> voices,
  ScriptLanguage language,
  VoiceGender gender,
) {
  final prefix = language == ScriptLanguage.en ? 'en-us' : 'ko';
  final matches =
      [
        for (final v in voices)
          if (v.locale.toLowerCase().replaceAll('_', '-').startsWith(prefix) &&
              _genderOf(v) == gender)
            v,
      ]..sort((a, b) {
        final na = a.name.contains('network') ? 1 : 0;
        final nb = b.name.contains('network') ? 1 : 0;
        return na - nb;
      });
  return matches.firstOrNull;
}

/// flutter_tts로 읽는다. 맞는 목소리가 없으면 기본 목소리의 높낮이로 남녀를 나눈다.
class FlutterTtsSpeaker implements Speaker {
  final _tts = FlutterTts();
  List<TtsVoice>? _voices;

  Future<List<TtsVoice>> _allVoices() async {
    final cached = _voices;
    if (cached != null) return cached;
    final raw = await _tts.getVoices as List? ?? const [];
    return _voices = [
      for (final v in raw)
        if (v is Map && v['name'] != null && v['locale'] != null)
          (
            name: '${v['name']}',
            locale: '${v['locale']}',
            gender: v['gender'] as String?,
          ),
    ];
  }

  @override
  Future<void> speak(
    String text, {
    required ScriptLanguage language,
    required VoiceGender voice,
  }) async {
    await _tts.stop();
    await _tts.setLanguage(language == ScriptLanguage.en ? 'en-US' : 'ko-KR');
    await _tts.setSpeechRate(0.45);
    final picked = pickVoice(await _allVoices(), language, voice);
    if (picked != null) {
      await _tts.setVoice({'name': picked.name, 'locale': picked.locale});
      await _tts.setPitch(1.0);
    } else {
      await _tts.setPitch(voice == VoiceGender.male ? 0.75 : 1.2);
    }
    await _tts.speak(text);
  }

  @override
  Future<void> stop() => _tts.stop();
}
