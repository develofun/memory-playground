import 'dart:math';

import '../../core/rewards.dart';
import '../../core/spaced_repetition.dart';
import '../../data/models/word.dart';

/// 하루 한 점: 그날 맞힌 가장 높은 단계 (예: 숫자 5개).
class DayBest {
  const DayBest(this.day, this.best);
  final DateTime day;
  final int best;
}

/// 기간 안의 한 게임 기록 요약.
class GameStats {
  const GameStats({
    required this.plays,
    required this.daily,
    required this.correct,
    required this.attempts,
  });

  /// 기간 안에 한 판 수.
  final int plays;

  /// 날짜별 최고 단계 (기록이 있는 날만, 오래된 날부터).
  final List<DayBest> daily;

  /// 정답률 계산용: 맞힌 수 / 푼 수 (도전 횟수를 모르는 옛 기록은 빠짐).
  final int correct;
  final int attempts;

  /// 0~1. 계산할 기록이 없으면 null.
  double? get accuracy => attempts == 0 ? null : correct / attempts;

  int? get best => daily.isEmpty ? null : daily.map((d) => d.best).reduce(max);
}

/// 자주 틀리는 단어 한 줄.
class WrongWord {
  const WrongWord(this.word, this.progress);
  final WordItem word;
  final WordProgress progress;
}

/// 부모 기록 화면용 집계. 화면과 분리된 순수 로직.
class RecordStats {
  RecordStats(this.records, {required this.now, required this.days});

  /// sessions box의 기록 (한 아이 것).
  final List<Map<String, dynamic>> records;
  final DateTime now;

  /// 최근 며칠을 볼지 (오늘 포함).
  final int days;

  DateTime get firstDay {
    final today = dateOnly(now);
    return DateTime(today.year, today.month, today.day - (days - 1));
  }

  /// 기간 안의 날짜들 (그래프 가로축).
  List<DateTime> get dayList => [
    for (var i = 0; i < days; i++)
      DateTime(firstDay.year, firstDay.month, firstDay.day + i),
  ];

  static DateTime _day(Map<String, dynamic> r) =>
      dateOnly(DateTime.parse(r['startedAt'] as String));

  Iterable<Map<String, dynamic>> _inRange({String? gameId}) => records.where(
    (r) =>
        (gameId == null || r['gameId'] == gameId) &&
        !_day(r).isBefore(firstDay) &&
        !_day(r).isAfter(dateOnly(now)),
  );

  int count(String gameId) => _inRange(gameId: gameId).length;

  /// 기간 안에 무엇이든(게임·코스·미션·함께하기) 한 날 수.
  int get activeDays => {for (final r in _inRange()) _day(r)}.length;

  GameStats game(String gameId) {
    final bestByDay = <DateTime, int>{};
    var plays = 0, correct = 0, attempts = 0;
    for (final r in _inRange(gameId: gameId)) {
      plays++;
      final level = r['bestCorrectLevel'] as int?;
      if (level != null) {
        final d = _day(r);
        bestByDay[d] = max(bestByDay[d] ?? 0, level);
      }
      if (attemptsOf(r) case final n? when n > 0) {
        attempts += n;
        correct += (r['correctCount'] as int?) ?? 0;
      }
    }
    final daily = [for (final e in bestByDay.entries) DayBest(e.key, e.value)]
      ..sort((a, b) => a.day.compareTo(b.day));
    return GameStats(
      plays: plays,
      daily: daily,
      correct: correct,
      attempts: attempts,
    );
  }

  /// 한 판에서 푼 문항(도전) 수. 알 수 없으면 null.
  /// - 숫자 거꾸로·지시 따르기: trials 개수
  /// - 영어 단어: total
  /// - 시장에 가면: attempts (이 값을 저장하기 전의 기록은 null)
  static int? attemptsOf(Map<String, dynamic> r) {
    if (r['trials'] case final List t) return t.length;
    if (r['total'] case final int n) return n;
    if (r['attempts'] case final int n) return n;
    return null;
  }

  /// 함께하기(번갈아 시장에 가면) 기록을 모드별로 센다.
  ({int coop, int duel}) togetherCounts(String gameId) {
    var coop = 0, duel = 0;
    for (final r in _inRange(gameId: gameId)) {
      r['mode'] == 'duel' ? duel++ : coop++;
    }
    return (coop: coop, duel: duel);
  }
}

/// 많이 틀린 단어부터 (같으면 맞힌 횟수가 적은 것부터). 틀린 적 없는 단어는 빠진다.
List<WrongWord> frequentlyWrong(
  Map<String, WordProgress> progress,
  WordItem? Function(String id) lookup, {
  int limit = 5,
}) {
  final list = [
    for (final p in progress.values)
      if (p.wrongCount > 0)
        if (lookup(p.wordId) case final w?) WrongWord(w, p),
  ];
  list.sort((a, b) {
    final byWrong = b.progress.wrongCount.compareTo(a.progress.wrongCount);
    if (byWrong != 0) return byWrong;
    return a.progress.correctCount.compareTo(b.progress.correctCount);
  });
  return list.take(limit).toList();
}
