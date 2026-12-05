/// 영어 단어. 기본 단어(builtin)는 코드에, 부모가 추가한 단어는 기기에 저장된다.
class WordItem {
  const WordItem({
    required this.id,
    required this.english,
    required this.korean,
    required this.emoji,
    this.example,
    this.builtin = false,
  });

  /// 기본 단어는 'b_apple', 부모 추가 단어는 `'c_<uuid>'`.
  final String id;
  final String english;
  final String korean;
  final String emoji;

  /// 짧은 생활 예문 (예: "I'm hungry."). 없을 수 있음.
  final String? example;
  final bool builtin;

  WordItem copyWith({
    String? english,
    String? korean,
    String? emoji,
    String? example,
  }) => WordItem(
    id: id,
    english: english ?? this.english,
    korean: korean ?? this.korean,
    emoji: emoji ?? this.emoji,
    example: example ?? this.example,
    builtin: builtin,
  );

  Map<String, dynamic> toMap() => {
    'id': id,
    'english': english,
    'korean': korean,
    'emoji': emoji,
    'example': example,
  };

  factory WordItem.fromMap(Map<String, dynamic> map) => WordItem(
    id: map['id'] as String,
    english: map['english'] as String,
    korean: map['korean'] as String,
    emoji: map['emoji'] as String,
    example: map['example'] as String?,
  );
}
