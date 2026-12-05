import 'dart:math';

import '../../../data/models/word.dart';

class EnglishConfig {
  static const gameId = 'english';
  static const choices = 4;

  /// 오늘 공부가 끝난 뒤 '더 연습하기'에서 낼 단어 수 (기록에는 반영 안 함).
  static const practiceWords = 5;
}

class QuizItem {
  const QuizItem(this.word, {required this.isNew, this.retry = false});
  final WordItem word;
  final bool isNew;

  /// 틀린 단어를 끝에서 한 번 더 내는 문항 (진도에는 반영 안 함).
  final bool retry;
}

/// 영어 단어 한 판: 새 단어 익히기 카드 → 퀴즈(복습 + 새 단어) → 틀린 단어 한 번 더.
class EnglishSession {
  EnglishSession({
    required this.newWords,
    required List<WordItem> reviews,
    required this.pool,
    this.practice = false,
    Random? random,
    DateTime? startedAt,
  }) : _random = random ?? Random(),
       startedAt = startedAt ?? DateTime.now() {
    // 복습을 먼저 섞어 내고, 방금 배운 새 단어는 뒤쪽에 (바로 앞 카드와 간격 두기)
    queue = [
      for (final w in (List.of(reviews)..shuffle(_random)))
        QuizItem(w, isNew: false),
      for (final w in (List.of(newWords)..shuffle(_random)))
        QuizItem(w, isNew: true),
    ];
  }

  final Random _random;
  final DateTime startedAt;
  final List<WordItem> newWords;

  /// 오답 그림을 고를 단어 전체.
  final List<WordItem> pool;
  final bool practice;
  late final List<QuizItem> queue;
  int index = 0;

  /// 처음 시도 결과 (wordId → 맞힘 여부). 다시 낸 문항은 포함하지 않음.
  final Map<String, bool> firstTry = {};

  QuizItem get current => queue[index];
  bool get isFinished => index >= queue.length;
  int get firstTryCorrect => firstTry.values.where((c) => c).length;
  int get wordCount => firstTry.length;

  /// 정답 + 오답 3개 (그림이 겹치지 않게), 섞어서.
  List<WordItem> choicesFor(WordItem word) {
    final others =
        pool.where((w) => w.id != word.id && w.emoji != word.emoji).toList()
          ..shuffle(_random);
    final picked = <WordItem>[];
    final emojis = {word.emoji};
    for (final w in others) {
      if (picked.length == EnglishConfig.choices - 1) break;
      if (emojis.add(w.emoji)) picked.add(w);
    }
    return [word, ...picked]..shuffle(_random);
  }

  /// 현재 문항 결과를 기록하고 다음으로. 처음 시도면 true를 돌려준다 (진도 저장 여부).
  bool answer(bool correct) {
    final item = current;
    final isFirst = !item.retry;
    if (isFirst) {
      firstTry[item.word.id] = correct;
      if (!correct) {
        queue.add(QuizItem(item.word, isNew: item.isNew, retry: true));
      }
    }
    index++;
    return isFirst;
  }

  int get stars {
    if (wordCount == 0) return 1;
    final ratio = firstTryCorrect / wordCount;
    if (ratio >= 0.8) return 3;
    if (ratio >= 0.5) return 2;
    return 1;
  }

  Map<String, dynamic> toRecord({required String profileId}) => {
    'profileId': profileId,
    'gameId': EnglishConfig.gameId,
    'startedAt': startedAt.toIso8601String(),
    'endedAt': DateTime.now().toIso8601String(),
    'practice': practice,
    'newCount': newWords.length,
    'reviewCount': queue.where((q) => !q.isNew && !q.retry).length,
    'correctCount': firstTryCorrect,
    'total': wordCount,
    'wrongWordIds': [
      for (final e in firstTry.entries)
        if (!e.value) e.key,
    ],
    'bestCorrectLevel': null,
    'stars': stars,
  };
}
