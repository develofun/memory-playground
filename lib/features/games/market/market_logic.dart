import 'dart:math';

import '../../../data/seed/items_seed.dart';

class MarketConfig {
  static const gameId = 'market';

  /// 한 판에 쓰는 그림판 크기 (4 × 3).
  static const gridSize = 12;

  /// 시작 길이 범위. 지난번 최고 기록 - 1에서 시작한다.
  static const minStart = 2;
  static const maxStart = 8;

  /// 틀려도 되는 횟수.
  static const lives = 2;

  /// 오늘의 코스에서는 최대 이만큼만 (너무 길어지지 않게).
  static const courseMaxRounds = 5;
}

/// '시장에 가면' 한 판: 매 라운드 물건이 하나씩 늘어나는 줄을 기억한다.
/// - 맞히면 새 물건 하나 추가
/// - 틀리면 기회 하나를 쓰고 같은 줄을 다시 도전
/// - 기회를 다 쓰거나 그림판의 물건을 모두 기억하면 끝
class MarketSession {
  MarketSession({
    required int startLength,
    Random? random,
    List<Item> pool = marketItems,
    this.lives = MarketConfig.lives,
    this.maxRounds,
    DateTime? startedAt,
  }) : _random = random ?? Random(),
       startedAt = startedAt ?? DateTime.now(),
       livesLeft = lives,
       startLength = startLength.clamp(1, MarketConfig.gridSize) {
    grid = (List.of(
      pool,
    )..shuffle(_random)).take(MarketConfig.gridSize).toList();
    chain = (List.of(grid)..shuffle(_random)).take(this.startLength).toList();
  }

  final Random _random;
  final DateTime startedAt;
  final int lives;

  /// 성공 라운드 상한 (null이면 제한 없음).
  final int? maxRounds;
  final int startLength;
  late final List<Item> grid;
  late List<Item> chain;
  int livesLeft;

  /// 성공한 라운드 수와 성공한 가장 긴 줄.
  int roundsCleared = 0;
  int best = 0;

  bool get isOver =>
      livesLeft <= 0 ||
      best >= grid.length ||
      (maxRounds != null && roundsCleared >= maxRounds!);

  bool isCorrect(List<Item> input) {
    if (input.length != chain.length) return false;
    for (var i = 0; i < chain.length; i++) {
      if (input[i] != chain[i]) return false;
    }
    return true;
  }

  /// 결과를 기록하고 다음 라운드를 준비한다.
  void record(bool correct) {
    if (isOver) throw StateError('이미 끝난 게임입니다');
    if (correct) {
      roundsCleared++;
      best = max(best, chain.length);
      final remaining = grid.where((i) => !chain.contains(i)).toList();
      if (remaining.isNotEmpty) {
        chain = [...chain, remaining[_random.nextInt(remaining.length)]];
      }
    } else {
      livesLeft--;
    }
  }

  /// 별: 5라운드 이상 3개, 3라운드 이상 2개, 그 외 1개.
  int get stars {
    if (roundsCleared >= 5) return 3;
    if (roundsCleared >= 3) return 2;
    return 1;
  }

  /// 다음 판 시작 길이: 이번 최고 기록보다 하나 짧게 (워밍업).
  int get nextStartLength =>
      (best - 1).clamp(MarketConfig.minStart, MarketConfig.maxStart);

  /// TTS로 읽을 문장 조각: ["시장에 가면", "사과도 있고", ..., "우유도 있어요"].
  List<String> get speechParts => [
    '시장에 가면',
    for (var i = 0; i < chain.length; i++)
      '${chain[i].name}도 ${i == chain.length - 1 ? '있어요' : '있고'}',
  ];

  Map<String, dynamic> toRecord({required String profileId}) => {
    'profileId': profileId,
    'gameId': MarketConfig.gameId,
    'startedAt': startedAt.toIso8601String(),
    'endedAt': DateTime.now().toIso8601String(),
    'startLength': startLength,
    'correctCount': roundsCleared,
    // 도전 횟수 = 성공 + 틀린 횟수 (부모 기록의 정답률용)
    'attempts': roundsCleared + (lives - livesLeft),
    'bestCorrectLevel': best == 0 ? null : best,
    'stars': stars,
  };
}
