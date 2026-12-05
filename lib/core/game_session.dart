import 'dart:math';

import 'adaptive_level.dart';

/// 문항 하나의 결과.
class TrialRecord {
  const TrialRecord({
    required this.level,
    required this.correct,
    required this.replayed,
  });

  final int level;
  final bool correct;

  /// '다시 듣기'를 썼는지. 맞혀도 점수가 절반이 된다.
  final bool replayed;

  double get points => correct ? (replayed ? 0.5 : 1) : 0;

  Map<String, dynamic> toMap() => {
    'level': level,
    'correct': correct,
    'replayed': replayed,
  };
}

/// 게임 한 판(기본 6문항)의 진행 상태. 화면과 분리된 순수 로직.
class GameSession {
  GameSession({
    required this.gameId,
    required this.adaptive,
    this.totalTrials = 6,
    DateTime? startedAt,
  }) : startedAt = startedAt ?? DateTime.now();

  final String gameId;
  final AdaptiveLevel adaptive;
  final int totalTrials;
  final DateTime startedAt;
  final List<TrialRecord> trials = [];

  int get level => adaptive.level;
  int get completed => trials.length;
  bool get isFinished => trials.length >= totalTrials;
  int get correctCount => trials.where((t) => t.correct).length;
  double get points => trials.fold(0, (sum, t) => sum + t.points);

  /// 이번 판에서 맞힌 가장 높은 단계 (예: 숫자 4개). 하나도 못 맞히면 null.
  int? get bestCorrectLevel {
    final levels = trials.where((t) => t.correct).map((t) => t.level);
    return levels.isEmpty ? null : levels.reduce(max);
  }

  /// 별 1~3개. 참여만 해도 1개는 준다.
  int get stars {
    final ratio = points / totalTrials;
    if (ratio >= 0.8) return 3;
    if (ratio >= 0.5) return 2;
    return 1;
  }

  LevelChange record({required bool correct, bool replayed = false}) {
    if (isFinished) throw StateError('이미 끝난 게임입니다');
    trials.add(
      TrialRecord(level: adaptive.level, correct: correct, replayed: replayed),
    );
    return adaptive.record(correct);
  }

  Map<String, dynamic> toMap({required String profileId}) => {
    'profileId': profileId,
    'gameId': gameId,
    'startedAt': startedAt.toIso8601String(),
    'endedAt': DateTime.now().toIso8601String(),
    'trials': [for (final t in trials) t.toMap()],
    'correctCount': correctCount,
    'bestCorrectLevel': bestCorrectLevel,
    'endLevel': adaptive.level,
    'stars': stars,
  };
}
