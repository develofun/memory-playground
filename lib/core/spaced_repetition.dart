/// 영어 단어 간격 반복 (Leitner 상자 방식).
///
/// 상자 1 → 2 → 3 → 4 → 5 → 6(완전히 익힘)으로 올라가며, 다음 복습까지의 간격이 늘어난다.
///   새 단어: 상자 1, 오늘 바로 퀴즈
///   맞힘: 한 상자 올리고 [intervalDays]만큼 뒤에 다시 출제 (1일 → 3일 → 7일 → 14일 → 30일)
///   틀림: 상자 1로 돌아가고 내일 다시 출제
/// 날짜는 시각을 뺀 '날짜'만 비교한다.
class WordProgress {
  const WordProgress({
    required this.wordId,
    required this.box,
    required this.due,
    required this.firstSeen,
    this.correctCount = 0,
    this.wrongCount = 0,
  });

  final String wordId;
  final int box;
  final DateTime due;
  final DateTime firstSeen;
  final int correctCount;
  final int wrongCount;

  bool get mastered => box >= SpacedRepetition.masteredBox;

  Map<String, dynamic> toMap() => {
    'wordId': wordId,
    'box': box,
    'due': due.toIso8601String(),
    'firstSeen': firstSeen.toIso8601String(),
    'correctCount': correctCount,
    'wrongCount': wrongCount,
  };

  factory WordProgress.fromMap(Map<String, dynamic> map) => WordProgress(
    wordId: map['wordId'] as String,
    box: map['box'] as int,
    due: DateTime.parse(map['due'] as String),
    firstSeen: DateTime.parse(map['firstSeen'] as String),
    correctCount: (map['correctCount'] as int?) ?? 0,
    wrongCount: (map['wrongCount'] as int?) ?? 0,
  );
}

/// 오늘 공부할 단어 묶음.
class StudyPlan {
  const StudyPlan({required this.newWordIds, required this.reviewWordIds});

  final List<String> newWordIds;
  final List<String> reviewWordIds;

  bool get isEmpty => newWordIds.isEmpty && reviewWordIds.isEmpty;
  int get total => newWordIds.length + reviewWordIds.length;
}

class SpacedRepetition {
  static const masteredBox = 6;

  /// 이 상자로 올라갔을 때 다음 복습까지의 날 수.
  static const intervalDays = {2: 1, 3: 3, 4: 7, 5: 14, 6: 30};

  static DateTime dateOnly(DateTime t) => DateTime(t.year, t.month, t.day);

  static WordProgress introduce(String wordId, DateTime now) {
    final today = dateOnly(now);
    return WordProgress(wordId: wordId, box: 1, due: today, firstSeen: today);
  }

  static WordProgress review(WordProgress p, bool correct, DateTime now) {
    final today = dateOnly(now);
    if (!correct) {
      return WordProgress(
        wordId: p.wordId,
        box: 1,
        due: today.add(const Duration(days: 1)),
        firstSeen: p.firstSeen,
        correctCount: p.correctCount,
        wrongCount: p.wrongCount + 1,
      );
    }
    final box = (p.box + 1).clamp(1, masteredBox);
    return WordProgress(
      wordId: p.wordId,
      box: box,
      due: today.add(Duration(days: intervalDays[box]!)),
      firstSeen: p.firstSeen,
      correctCount: p.correctCount + 1,
      wrongCount: p.wrongCount,
    );
  }

  /// 오늘 공부할 단어를 고른다.
  /// - 복습: 오늘까지 복습할 날이 된 단어 (오래 밀린 것·낮은 상자 먼저), 최대 [maxReviews]개
  /// - 새 단어: [orderedWordIds] 순서대로 아직 안 배운 단어, 오늘 이미 배운 수를 빼고 [newPerDay]개까지
  static StudyPlan plan({
    required List<String> orderedWordIds,
    required Map<String, WordProgress> progress,
    required DateTime now,
    required int newPerDay,
    int maxReviews = 10,
  }) {
    final today = dateOnly(now);
    final active = orderedWordIds.toSet();

    final due =
        progress.values
            .where((p) => active.contains(p.wordId) && !p.due.isAfter(today))
            .toList()
          ..sort((a, b) {
            final byDue = a.due.compareTo(b.due);
            return byDue != 0 ? byDue : a.box.compareTo(b.box);
          });

    final introducedToday = progress.values
        .where((p) => p.firstSeen == today)
        .length;
    final quota = (newPerDay - introducedToday).clamp(0, newPerDay);
    final fresh = orderedWordIds
        .where((id) => !progress.containsKey(id))
        .take(quota)
        .toList();

    return StudyPlan(
      newWordIds: fresh,
      reviewWordIds: due.take(maxReviews).map((p) => p.wordId).toList(),
    );
  }
}
