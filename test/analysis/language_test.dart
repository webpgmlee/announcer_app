import 'package:announcer_app/analysis/language.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('언어 자동 판별', () {
    test('한글이 많으면 한국어', () {
      expect(detectLanguage('시청자 여러분, 안녕하십니까. KBS 뉴스입니다.'), ScriptLanguage.ko);
    });
    test('영어 글자가 많으면 영어', () {
      expect(detectLanguage('Good evening. This is the 9 o\'clock news.'), ScriptLanguage.en);
    });
    test('글자가 없으면 한국어', () {
      expect(detectLanguage('123 ...'), ScriptLanguage.ko);
      expect(detectLanguage(''), ScriptLanguage.ko);
    });
    test('저장 값 이름으로 되돌린다 (모르는 값은 한국어)', () {
      expect(ScriptLanguage.fromCode('en'), ScriptLanguage.en);
      expect(ScriptLanguage.fromCode('ko'), ScriptLanguage.ko);
      expect(ScriptLanguage.fromCode(null), ScriptLanguage.ko);
      expect(ScriptLanguage.fromCode('fr'), ScriptLanguage.ko);
    });
  });

  group('영어 읽기 규칙', () {
    test('소문자로, 문장부호는 버리고, 줄임말 아포스트로피는 붙인다', () {
      expect(englishTokens("Don't STOP, Mr. Kim!"), ['dont', 'stop', 'mr', 'kim']);
    });
    test('숫자는 영어 단어로 읽는다', () {
      expect(englishTokens('25'), ['twenty', 'five']);
      expect(englishTokens('1,500 people'), ['one', 'thousand', 'five', 'hundred', 'people']);
      expect(englishTokens('3.5%'), ['three', 'point', 'five', 'percent']);
      expect(englishTokens('0'), ['zero']);
      expect(englishTokens('2026'), ['two', 'thousand', 'twenty', 'six']);
      expect(englishTokens('110'), ['one', 'hundred', 'ten']);
      expect(englishTokens('7,000,000'), ['seven', 'million']);
    });
    test('하이픈으로 이은 말은 나눈다', () {
      expect(englishTokens('well-known'), ['well', 'known']);
    });
    test('음절 수 짐작: 모음 묶음, 끝의 묵음 e', () {
      expect(englishSyllables('cat'), 1);
      expect(englishSyllables('make'), 1);
      expect(englishSyllables('evening'), 3);
      expect(englishSyllables('international'), 5);
      expect(englishSyllables('the'), 1);
      expect(englishSyllables('table'), 2);
      expect(englishSyllables('rhythm'), 1);
    });
  });

  group('읽기 단위', () {
    test('한국어는 음절, 영어는 단어를 센다', () {
      expect(countUnits('시청자 여러분', ScriptLanguage.ko), 6);
      expect(countUnits('Good evening, everyone.', ScriptLanguage.en), 3);
      expect(countUnits('It is 25 degrees.', ScriptLanguage.en), 5);
    });
    test('진행용 어절 길이: 영어는 단어의 음절 짐작으로 나눈다', () {
      expect(progressOffsets(['시청자', '여러분'], ScriptLanguage.ko), [0, 3, 6]);
      expect(progressOffsets(['Good', 'evening,'], ScriptLanguage.en), [0, 1, 4]);
    });
    test('단위 이름', () {
      expect(ScriptLanguage.ko.rateLabel, '음절/분');
      expect(ScriptLanguage.en.rateLabel, 'WPM');
      expect(ScriptLanguage.ko.unitName, '음절');
      expect(ScriptLanguage.en.unitName, '단어');
    });
  });

  group('속도 범위', () {
    test('한국어 350(200~500, 10단위), 영어 150 WPM(80~250, 5단위)', () {
      expect(ScriptLanguage.ko.pace.defaultPace, 350);
      expect(ScriptLanguage.en.pace.defaultPace, 150);
      expect(ScriptLanguage.en.pace.clamp(300), 250);
      expect(ScriptLanguage.en.pace.clamp(10), 80);
      expect(ScriptLanguage.en.pace.clamp(152), 150);
      expect(ScriptLanguage.en.pace.clamp(double.nan), 150);
      expect(ScriptLanguage.ko.pace.clamp(347), 350);
    });
  });

  group('점수의 속도 기준', () {
    test('언어마다 따로 둔다', () {
      expect(ScriptLanguage.ko.speedRule.fullBand, 0.05);
      expect(ScriptLanguage.ko.speedRule.zeroBand, 0.5);
      expect(ScriptLanguage.en.speedRule, isNot(same(ScriptLanguage.ko.speedRule)));
    });
  });
}
