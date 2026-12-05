// 한국어 조사 처리.

/// 마지막 글자에 받침이 있는지. 한글 음절이 아니면 false.
bool hasBatchim(String word) {
  if (word.isEmpty) return false;
  final code = word.runes.last;
  if (code < 0xAC00 || code > 0xD7A3) return false;
  return (code - 0xAC00) % 28 != 0;
}

/// 목적격 조사: 사과**를**, 별**을**.
String withObjectParticle(String word) =>
    '$word${hasBatchim(word) ? '을' : '를'}';
