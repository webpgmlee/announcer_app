import 'package:announcer_app/analysis/language.dart';
import 'package:announcer_app/audio/speaker.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const voices = <TtsVoice>[
    (name: 'ko-kr-x-ism-network', locale: 'ko-KR', gender: null),
    (name: 'ko-kr-x-ism-local', locale: 'ko-KR', gender: null),
    (name: 'ko-kr-x-jun-local', locale: 'ko-KR', gender: null),
    (name: 'en-us-x-iom-local', locale: 'en-US', gender: null),
    (name: 'en-us-x-sfg-local', locale: 'en-US', gender: null),
    (name: 'Yuna', locale: 'ko_KR', gender: 'female'),
  ];

  test('언어와 성별에 맞는 목소리를 고르고, 폰 안 목소리를 먼저 고른다', () {
    expect(pickVoice(voices, ScriptLanguage.ko, VoiceGender.female)!.name, 'ko-kr-x-ism-local');
    expect(pickVoice(voices, ScriptLanguage.ko, VoiceGender.male)!.name, 'ko-kr-x-jun-local');
    expect(pickVoice(voices, ScriptLanguage.en, VoiceGender.male)!.name, 'en-us-x-iom-local');
    expect(pickVoice(voices, ScriptLanguage.en, VoiceGender.female)!.name, 'en-us-x-sfg-local');
  });

  test('엔진이 알려 준 성별도 쓰고, 맞는 목소리가 없으면 null', () {
    expect(pickVoice([voices.last], ScriptLanguage.ko, VoiceGender.female)!.name, 'Yuna');
    expect(pickVoice([voices.last], ScriptLanguage.ko, VoiceGender.male), isNull);
  });
}
