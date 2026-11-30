import 'script_layout.dart';
import 'syllables.dart';

/// 원고 언어. 한국어는 음절 단위(1분당 음절), 영어는 단어 단위(WPM)로 진행·비교·측정한다.
enum ScriptLanguage {
  ko(
    code: 'ko',
    label: '한국어',
    unitName: '음절',
    rateLabel: '음절/분',
    pace: PaceRule(defaultPace: 350, min: 200, max: 500, step: 10),
    speedRule: SpeedRule(fullBand: 0.05, zeroBand: 0.5),
  ),
  en(
    code: 'en',
    label: 'English',
    unitName: '단어',
    rateLabel: 'WPM',
    // 영어 방송 뉴스 낭독은 보통 1분에 150~160단어.
    pace: PaceRule(defaultPace: 150, min: 80, max: 250, step: 5),
    // 영어 원고의 속도 점수 기준. 영어 원고를 넣은 뒤 실제 기록을 보고 조정한다.
    speedRule: SpeedRule(fullBand: 0.07, zeroBand: 0.5),
  );

  const ScriptLanguage({
    required this.code,
    required this.label,
    required this.unitName,
    required this.rateLabel,
    required this.pace,
    required this.speedRule,
  });

  /// DB 저장 값이자 음성 인식 언어 코드.
  final String code;
  final String label;

  /// 셀 때 쓰는 단위 이름 ("146음절", "120단어").
  final String unitName;

  /// 빠르기 단위 ("350 음절/분", "150 WPM").
  final String rateLabel;
  final PaceRule pace;
  final SpeedRule speedRule;

  /// 빠르기 글: 한국어 "300음절/분", 영어 "150 WPM".
  String formatPace(double v) =>
      this == ko ? "${v.round()}음절/분" : "${v.round()} WPM";

  static ScriptLanguage fromCode(String? code) =>
      values.where((l) => l.code == code).firstOrNull ?? ko;
}

/// 노래방 진행 속도의 범위와 기본값.
class PaceRule {
  const PaceRule({
    required this.defaultPace,
    required this.min,
    required this.max,
    required this.step,
  });
  final double defaultPace;
  final double min;
  final double max;
  final double step;

  /// 범위 안의 [step] 단위 값으로 맞춘다.
  double clamp(double v) {
    if (v.isNaN) return defaultPace;
    final stepped = (v / step).round() * step;
    return stepped.clamp(min, max).toDouble();
  }
}

/// 딕션 점수의 속도 기준: 목표와 [fullBand] 비율 안이면 100점, [zeroBand]만큼 차이 나면 0점.
class SpeedRule {
  const SpeedRule({required this.fullBand, required this.zeroBand});
  final double fullBand;
  final double zeroBand;
}

final _hangul = RegExp(r'[가-힣]');
final _latin = RegExp(r'[A-Za-z]');

/// 글자 수로 언어를 정한다: 영어 알파벳이 한글보다 많으면 영어, 아니면 한국어.
ScriptLanguage detectLanguage(String text) {
  final ko = _hangul.allMatches(text).length;
  final en = _latin.allMatches(text).length;
  return en > ko ? ScriptLanguage.en : ScriptLanguage.ko;
}

final _token = RegExp(r'\d+(?:\.\d+)?|\p{L}+', unicode: true);

/// 영어 읽기 규칙으로 바꾼 단어 목록: 소문자, 문장부호 제외, 줄임말은 붙이고(don't → dont),
/// 숫자와 일부 기호는 읽는 말로 바꾼다(25 → twenty five, % → percent).
List<String> englishTokens(String text) {
  var s = text.toLowerCase();
  s = s.replaceAll(RegExp(r'(?<=\d),(?=\d{3})'), '');
  s = s.replaceAll(RegExp(r"['’‘`]"), '');
  s = s.replaceAll('%', ' percent ').replaceAll('&', ' and ');
  return [
    for (final m in _token.allMatches(s))
      if (RegExp(r'^\d').hasMatch(m[0]!)) ..._numberWords(m[0]!) else m[0]!,
  ];
}

const _ones = [
  'zero', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', 'nine', 'ten', //
  'eleven', 'twelve', 'thirteen', 'fourteen', 'fifteen', 'sixteen', 'seventeen', 'eighteen',
  'nineteen',
];
const _tens = ['', '', 'twenty', 'thirty', 'forty', 'fifty', 'sixty', 'seventy', 'eighty', 'ninety'];
const _scales = ['', 'thousand', 'million', 'billion', 'trillion'];

List<String> _numberWords(String n) {
  final parts = n.split('.');
  final out = _integerWords(parts[0]);
  if (parts.length > 1) {
    out.add('point');
    out.addAll([for (final d in parts[1].split('')) _ones[int.parse(d)]]);
  }
  return out;
}

List<String> _integerWords(String digits) {
  final trimmed = digits.replaceFirst(RegExp(r'^0+(?=\d)'), '');
  if (trimmed == '0') return ['zero'];
  final groups = <int>[];
  for (var end = trimmed.length; end > 0; end -= 3) {
    groups.insert(0, int.parse(trimmed.substring(end - 3 < 0 ? 0 : end - 3, end)));
  }
  if (groups.length > _scales.length) {
    // 너무 큰 수는 한 자리씩 읽는다.
    return [for (final d in trimmed.split('')) _ones[int.parse(d)]];
  }
  final out = <String>[];
  for (var i = 0; i < groups.length; i++) {
    final g = groups[i];
    if (g == 0) continue;
    out.addAll(_under1000(g));
    final scale = _scales[groups.length - 1 - i];
    if (scale.isNotEmpty) out.add(scale);
  }
  return out;
}

List<String> _under1000(int v) {
  final out = <String>[];
  if (v >= 100) {
    out.addAll([_ones[v ~/ 100], 'hundred']);
    v %= 100;
  }
  if (v >= 20) {
    out.add(_tens[v ~/ 10]);
    if (v % 10 != 0) out.add(_ones[v % 10]);
  } else if (v > 0) {
    out.add(_ones[v]);
  }
  return out;
}

/// 영어 단어의 음절 수 짐작 (모음 묶음 수, 끝의 묵음 e 제외, 최소 1).
/// 노래방 진행에서 단어마다 시간을 나누는 데만 쓰므로 대략이면 된다.
int englishSyllables(String word) {
  final w = word.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
  if (w.isEmpty) return 0;
  var n = RegExp(r'[aeiouy]+').allMatches(w).length;
  if (w.length > 2 && w.endsWith('e') && !RegExp(r'[^aeiouy]le$').hasMatch(w) &&
      !RegExp(r'[aeiouy]e$').hasMatch(w)) {
    n--;
  }
  return n < 1 ? 1 : n;
}

/// 원고의 읽기 단위 수: 한국어는 음절, 영어는 단어.
int countUnits(String text, ScriptLanguage language) => switch (language) {
      ScriptLanguage.ko => countSyllables(text),
      ScriptLanguage.en => englishTokens(text).length,
    };

/// 1분당 읽기 단위 수 (한국어: 음절/분, 영어: WPM).
double unitsPerMinute(String text, ScriptLanguage language, Duration elapsed) =>
    syllablesPerMinute(countUnits(text, language), elapsed);

/// 어절 i가 시작하기 전까지의 진행 길이. 길이는 어절 수 + 1.
/// 한국어는 읽는 소리 음절, 영어는 단어마다 짐작한 음절 수로 나눠 긴 단어에 시간을 더 준다.
List<int> progressOffsets(List<String> words, ScriptLanguage language) {
  if (language == ScriptLanguage.ko) return syllableOffsets(words);
  final out = [0];
  for (final w in words) {
    out.add(out.last + englishTokens(w).fold(0, (a, t) => a + englishSyllables(t)));
  }
  return out;
}
