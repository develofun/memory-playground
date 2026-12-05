import 'dart:math';

import '../../data/seed/items_seed.dart';

/// 번갈아 하는 '시장에 가면'의 방식.
enum TurnMode {
  /// 둘이 하트 3개를 함께 쓰며 얼마나 길게 이어 가는지 (승패 없음)
  coop,

  /// 먼저 틀린 사람이 지는 대결
  duel,
}

class TurnPlayer {
  const TurnPlayer(this.name, this.emoji);
  final String name;
  final String emoji;
}

/// 함께하는 사람 고르기용.
const partnerChoices = [
  TurnPlayer('엄마', '👩'),
  TurnPlayer('아빠', '👨'),
  TurnPlayer('할머니', '👵'),
  TurnPlayer('할아버지', '👴'),
  TurnPlayer('언니·누나', '👧'),
  TurnPlayer('형·오빠', '👦'),
  TurnPlayer('친구', '🧒'),
];

enum TurnStage {
  /// 지금까지의 줄을 순서대로 누르기
  recall,

  /// 새 물건 하나 고르기
  add,
}

class TurnMarketConfig {
  static const gameId = 'together_market';
  static const gridSize = 12;
  static const coopHearts = 3;
}

/// 둘이 한 기기를 번갈아 넘겨받으며 하는 '시장에 가면'.
/// 내 차례: 지금까지의 줄을 순서대로 누른 뒤(recall) 새 물건 하나를 더한다(add).
/// - 틀리면: 협동은 하트 하나를 잃고, 대결은 그 사람이 진다. 어느 쪽이든 차례는 상대에게.
/// - 줄이 그림판을 다 채우고 모두 기억하면 끝 (협동 대성공 / 대결 무승부).
class TurnMarketSession {
  TurnMarketSession({
    required this.mode,
    required this.players,
    this.firstPlayer = 0,
    Random? random,
    List<Item> pool = marketItems,
    DateTime? startedAt,
  }) : assert(players.length == 2),
       current = firstPlayer,
       hearts = mode == TurnMode.coop ? TurnMarketConfig.coopHearts : 0,
       startedAt = startedAt ?? DateTime.now() {
    grid = (List.of(
      pool,
    )..shuffle(random ?? Random())).take(TurnMarketConfig.gridSize).toList();
  }

  final TurnMode mode;
  final List<TurnPlayer> players;
  final int firstPlayer;
  final DateTime startedAt;
  late final List<Item> grid;

  final List<Item> chain = [];
  int current;
  int hearts;
  TurnStage stage = TurnStage.add; // 첫 차례는 기억할 것 없이 물건 하나 고르기

  /// 맞게 기억해 낸 가장 긴 줄.
  int best = 0;

  /// 사람별로 맞게 기억해 낸 횟수와 틀린 횟수.
  final List<int> recalls = [0, 0];
  final List<int> misses = [0, 0];

  /// 대결에서 진 사람 (없으면 null).
  int? loser;

  /// 그림판의 물건을 모두 기억해서 끝났는지.
  bool completed = false;

  TurnPlayer get currentPlayer => players[current];
  int get other => 1 - current;
  int? get winner => loser == null ? null : 1 - loser!;

  bool get isOver =>
      completed || loser != null || (mode == TurnMode.coop && hearts <= 0);

  List<Item> get available => grid.where((i) => !chain.contains(i)).toList();

  bool isCorrect(List<Item> input) {
    if (input.length != chain.length) return false;
    for (var i = 0; i < chain.length; i++) {
      if (input[i] != chain[i]) return false;
    }
    return true;
  }

  /// 기억해 낸 결과. 맞으면 같은 사람이 물건을 고르고, 틀리면 상대 차례.
  void recordRecall(bool correct) {
    if (isOver || stage != TurnStage.recall) {
      throw StateError('지금은 기억할 차례가 아닙니다');
    }
    if (correct) {
      recalls[current]++;
      best = max(best, chain.length);
      if (available.isEmpty) {
        completed = true;
      } else {
        stage = TurnStage.add;
      }
      return;
    }
    misses[current]++;
    if (mode == TurnMode.duel) {
      loser = current;
      return;
    }
    hearts--;
    if (!isOver) current = other; // 상대가 같은 줄부터 이어 간다
  }

  /// 새 물건을 줄에 더하고 차례를 넘긴다.
  void addItem(Item item) {
    if (isOver || stage != TurnStage.add) {
      throw StateError('지금은 물건을 고를 차례가 아닙니다');
    }
    if (!available.contains(item)) throw ArgumentError('이미 줄에 있는 물건');
    chain.add(item);
    current = other;
    stage = TurnStage.recall;
  }

  /// TTS: "시장에 가면", "사과도 있고", ..., "우유도 있어요".
  List<String> get speechParts => [
    '시장에 가면',
    for (var i = 0; i < chain.length; i++)
      '${chain[i].name}도 ${i == chain.length - 1 ? '있어요' : '있고'}',
  ];

  Map<String, dynamic> toRecord({required String profileId}) => {
    'profileId': profileId,
    'gameId': TurnMarketConfig.gameId,
    'mode': mode.name,
    'partner': players[1].name,
    'startedAt': startedAt.toIso8601String(),
    'endedAt': DateTime.now().toIso8601String(),
    'correctCount': recalls[0],
    'bestCorrectLevel': best == 0 ? null : best,
    'completed': completed,
    'winner': winner == null ? null : players[winner!].name,
    'stars': null,
  };
}
