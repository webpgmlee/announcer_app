/// 비교 결과에서 어절 하나가 들어 있는 원고 문장을 찾는다 (올바른 소리 듣기).
library;

import 'compare.dart';

final _sentenceEnd = RegExp(r'[.?!。…]["”’)\]]*$');

/// [index]번 표시가 들어 있는 문장 (원고 어절을 띄어 쓴 글). 덧붙인 말은 뺀다.
String sentenceAround(List<WordMark> marks, int index) {
  bool isEnd(int i) =>
      marks[i].status != MarkStatus.extra &&
      _sentenceEnd.hasMatch(marks[i].scriptWord.trim());
  var start = index;
  while (start > 0 && !isEnd(start - 1)) {
    start--;
  }
  var end = index;
  while (end < marks.length - 1 && !isEnd(end)) {
    end++;
  }
  return [
    for (var i = start; i <= end; i++)
      if (marks[i].status != MarkStatus.extra) marks[i].scriptWord,
  ].join(' ');
}
