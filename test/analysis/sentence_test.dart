import 'package:announcer_app/analysis/compare.dart';
import 'package:announcer_app/analysis/sentence.dart';
import 'package:flutter_test/flutter_test.dart';

WordMark m(String w, [MarkStatus s = MarkStatus.matched]) =>
    WordMark(scriptWord: w, status: s);

void main() {
  final marks = [
    m('오늘은'),
    m('비가'),
    m('옵니다.'),
    m('내일은', MarkStatus.misheard),
    const WordMark(scriptWord: '', heardWord: '음', status: MarkStatus.extra),
    m('맑겠습니다.'),
    m('Good'),
    m('night!'),
  ];

  test('틀린 어절이 들어 있는 문장만 고르고, 덧붙인 말은 뺀다', () {
    expect(sentenceAround(marks, 3), '내일은 맑겠습니다.');
    expect(sentenceAround(marks, 1), '오늘은 비가 옵니다.');
    expect(sentenceAround(marks, 4), '내일은 맑겠습니다.');
  });

  test('마침표가 없는 마지막 문장과 영어 문장', () {
    expect(sentenceAround(marks, 7), 'Good night!');
    expect(sentenceAround([m('가'), m('나')], 0), '가 나');
  });
}
