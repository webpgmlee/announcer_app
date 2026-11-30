import 'package:announcer_app/analysis/compare.dart';
import 'package:announcer_app/analysis/language.dart';
import 'package:flutter_test/flutter_test.dart';

List<MarkStatus> statuses(List<WordMark> marks) =>
    marks.map((m) => m.status).toList();

void main() {
  test('같은 문장 → 모두 matched', () {
    final marks = compareToScript('경제가 크게 성장했습니다.', '경제가 크게 성장했습니다');
    expect(statuses(marks), everyElement(MarkStatus.matched));
    expect(marks.map((m) => m.scriptWord), ['경제가', '크게', '성장했습니다.']);
  });

  test('다르게 들린 단어 → misheard와 들린 말', () {
    final marks = compareToScript('경제가 성장했습니다', '경제가 생장했습니다');
    expect(statuses(marks), [MarkStatus.matched, MarkStatus.misheard]);
    expect(marks[1].heardWord, '생장했습니다');
  });

  test('단어 하나 빠짐 → missing', () {
    final marks = compareToScript('경제가 크게 성장했습니다', '경제가 성장했습니다');
    expect(statuses(marks),
        [MarkStatus.matched, MarkStatus.missing, MarkStatus.matched]);
    expect(marks[1].scriptWord, '크게');
  });

  test('단어 하나 더함 → extra', () {
    final marks = compareToScript('경제가 크게 성장했습니다', '경제가 아주 크게 성장했습니다');
    expect(statuses(marks), [
      MarkStatus.matched,
      MarkStatus.extra,
      MarkStatus.matched,
      MarkStatus.matched,
    ]);
    expect(marks[1].heardWord, '아주');
  });

  test('띄어쓰기만 다름 → 모두 matched', () {
    final marks = compareToScript('성장 했습니다', '성장했습니다');
    expect(statuses(marks), everyElement(MarkStatus.matched));
    final marks2 = compareToScript('성장했습니다', '성장 했습니다');
    expect(statuses(marks2), everyElement(MarkStatus.matched));
  });

  test('숫자 표기 차이 → matched', () {
    final marks = compareToScript('2026년', '이천이십육년');
    expect(statuses(marks), [MarkStatus.matched]);
  });

  test('인식이 빈 문자열 → 모두 missing (Review Focus 1)', () {
    final marks = compareToScript('경제가 크게 성장했습니다', '');
    expect(statuses(marks), everyElement(MarkStatus.missing));
    expect(marks, hasLength(3));
  });

  test('빈 원고 → 빈 결과', () {
    expect(compareToScript('', '아무 말'), isEmpty);
  });

  test('v1에서 score는 항상 null', () {
    final marks = compareToScript('경제가 성장했습니다', '경제가 생장했습니다');
    expect(marks.every((m) => m.score == null), isTrue);
  });

  group('영어 원고 (단어 단위)', () {
    List<String> st(List<WordMark> ms) => [for (final m in ms) '${m.scriptWord}:${m.status.name}:${m.heardWord ?? ''}'];
    List<WordMark> en(String s, String t) => compareToScript(s, t, language: ScriptLanguage.en);

    test('대소문자·문장부호·숫자 표기 차이는 무시한다', () {
      expect(
        en('It is 25 degrees, Mr. Kim.', 'it is twenty-five degrees mr kim').every((m) => m.status == MarkStatus.matched),
        isTrue,
      );
    });

    test('다른 단어는 다르게 들림, 단어 하나가 통째로 틀린다', () {
      expect(st(en('Good evening everyone.', 'Good morning everyone')), [
        'Good:matched:',
        'evening:misheard:morning',
        'everyone.:matched:',
      ]);
    });

    test('빠뜨린 단어와 덧붙인 단어', () {
      expect(st(en('Good evening everyone.', 'good evening')).last, 'everyone.:missing:');
      expect(st(en('Good evening everyone.', 'good evening to everyone')), [
        'Good:matched:',
        'evening:matched:',
        ':extra:to',
        'everyone.:matched:',
      ]);
    });

    test('숫자 단어 일부만 틀리면 들린 말을 띄어 쓴다', () {
      expect(st(en('It is 25 degrees.', 'it is twenty six degrees'))[2], '25:misheard:twenty six');
    });
  });
}
