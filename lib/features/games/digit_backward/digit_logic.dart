import 'dart:math';

/// 숫자 거꾸로 게임 설정과 순수 로직.
class DigitBackwardConfig {
  static const gameId = 'digit_backward';
  static const minDigits = 2;
  static const maxDigits = 7;

  /// 처음 하는 아이에게 보여줄 '들은 순서대로' 연습 문항 수와 길이.
  static const practiceTrials = 3;
  static const practiceDigits = 2;
}

/// 1~9 중에서 겹치지 않게 [length]개를 뽑는다.
/// (0은 '영/공' 읽기 차이로 헷갈릴 수 있어 뺐다)
List<int> generateDigits(int length, [Random? random]) {
  assert(length >= 1 && length <= 9);
  final pool = List<int>.generate(9, (i) => i + 1)..shuffle(random ?? Random());
  return pool.take(length).toList();
}

/// 아이가 눌러야 하는 정답 순서.
List<int> expectedAnswer(List<int> digits, {required bool backward}) =>
    backward ? digits.reversed.toList() : List.of(digits);

bool isCorrect(List<int> digits, List<int> input, {required bool backward}) {
  final expected = expectedAnswer(digits, backward: backward);
  if (input.length != expected.length) return false;
  for (var i = 0; i < expected.length; i++) {
    if (input[i] != expected[i]) return false;
  }
  return true;
}
