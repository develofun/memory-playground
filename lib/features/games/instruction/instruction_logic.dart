import 'dart:math';

import '../../../core/korean.dart';
import '../../../data/seed/items_seed.dart';

class InstructionConfig {
  static const gameId = 'instruction';

  /// 단계 = 지시 개수 (2 ~ 5).
  static const minSteps = 2;
  static const maxSteps = 5;
}

/// 단계별 그림판 구성: 칸 수와 서로 다른 물건 수.
/// 물건 종류가 칸 수보다 적으면 같은 물건이 여러 색 상자에 나와서
/// "파란 상자의 별"처럼 색깔까지 기억해야 한다.
({int cells, int distinct}) boardSpec(int steps) => switch (steps) {
  2 => (cells: 6, distinct: 6),
  3 => (cells: 6, distinct: 4),
  4 => (cells: 9, distinct: 5),
  _ => (cells: 9, distinct: 4),
};

/// 그림판의 한 칸: 색깔 상자 + 물건.
class BoardCell {
  const BoardCell(this.color, this.item);
  final BoxColor color;
  final Item item;

  /// 접근성/테스트용 이름: "빨간 상자 사과".
  String get label => '${color.name} 상자 ${item.name}';
}

class InstructionTrial {
  InstructionTrial({required this.board, required this.targets});

  final List<BoardCell> board;

  /// 눌러야 하는 칸의 순번 (board 인덱스), 순서대로.
  final List<int> targets;

  /// 이 칸을 다른 칸과 구별해서 부르는 말: 물건이 하나뿐이면 "강아지",
  /// 같은 물건이 여러 개면 "파란 상자의 별".
  String describe(int index) {
    final cell = board[index];
    final sameItem = board.where((c) => c.item == cell.item).length;
    return sameItem == 1
        ? cell.item.name
        : '${cell.color.name} 상자의 ${cell.item.name}';
  }

  /// TTS로 읽을 문장 조각.
  /// ["빨간 상자의 사과를 누르고,", "그다음 강아지를 누르고,", "마지막으로 별을 눌러요."]
  List<String> get speechParts {
    final parts = <String>[];
    for (var i = 0; i < targets.length; i++) {
      final what = withObjectParticle(describe(targets[i]));
      final isLast = i == targets.length - 1;
      final prefix = i == 0 ? '' : (isLast ? '마지막으로 ' : '그다음 ');
      parts.add('$prefix$what ${isLast ? '눌러요.' : '누르고,'}');
    }
    return parts;
  }

  bool isCorrect(List<int> taps) {
    if (taps.length != targets.length) return false;
    for (var i = 0; i < targets.length; i++) {
      if (taps[i] != targets[i]) return false;
    }
    return true;
  }
}

/// [steps]개의 지시가 있는 문항을 만든다.
/// 모든 칸은 (색깔, 물건) 조합이 서로 달라서 지시로 하나만 가리킬 수 있다.
InstructionTrial generateInstructionTrial(int steps, [Random? random]) {
  final r = random ?? Random();
  final spec = boardSpec(steps);
  final objects = (List.of(
    instructionObjects,
  )..shuffle(r)).take(spec.distinct).toList();

  // 모든 물건이 한 번씩 나오고, 남은 칸은 같은 물건을 다른 색으로 채운다.
  final items = [
    ...objects,
    for (var i = objects.length; i < spec.cells; i++)
      objects[r.nextInt(objects.length)],
  ];
  final usedColors = <Item, Set<BoxColor>>{};
  final board = <BoardCell>[];
  for (final item in items) {
    final used = usedColors.putIfAbsent(item, () => {});
    final available = boxColors.where((c) => !used.contains(c)).toList();
    if (available.isEmpty) {
      // 한 물건이 색깔 수보다 많이 뽑힌 드문 경우 → 다시 생성
      return generateInstructionTrial(steps, r);
    }
    final color = available[r.nextInt(available.length)];
    used.add(color);
    board.add(BoardCell(color, item));
  }
  board.shuffle(r);

  final targets = (List.generate(
    board.length,
    (i) => i,
  )..shuffle(r)).take(steps).toList();
  final trial = InstructionTrial(board: board, targets: targets);

  // 3단계부터는 색깔까지 들어야 하는 지시를 최소 하나 넣는다.
  bool needsColor(int i) => trial.describe(i).contains('상자');
  if (steps >= 3 && !targets.any(needsColor)) {
    final colored = [
      for (var i = 0; i < board.length; i++)
        if (needsColor(i) && !targets.contains(i)) i,
    ];
    if (colored.isNotEmpty) {
      targets[r.nextInt(targets.length)] = colored[r.nextInt(colored.length)];
    }
  }
  return trial;
}
