import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:memory_playground/core/korean.dart';
import 'package:memory_playground/features/games/instruction/instruction_logic.dart';
import 'package:memory_playground/features/games/market/market_logic.dart';

void main() {
  group('조사', () {
    test('받침 있으면 을, 없으면 를', () {
      expect(withObjectParticle('사과'), '사과를');
      expect(withObjectParticle('별'), '별을');
      expect(withObjectParticle('꽃'), '꽃을');
      expect(withObjectParticle('공'), '공을');
      expect(withObjectParticle('강아지'), '강아지를');
      expect(withObjectParticle('파란 상자의 물고기'), '파란 상자의 물고기를');
      expect(hasBatchim(''), isFalse);
      expect(hasBatchim('abc'), isFalse);
    });
  });

  group('시장에 가면', () {
    test('맞히면 하나씩 늘고, 늘어난 줄은 앞부분을 유지', () {
      final s = MarketSession(startLength: 2, random: Random(3));
      expect(s.grid.length, 12);
      expect(s.chain.length, 2);
      final before = List.of(s.chain);
      s.record(s.isCorrect(s.chain));
      expect(s.chain.length, 3);
      expect(s.chain.sublist(0, 2), before);
      expect(s.chain.toSet().length, 3); // 중복 없음
      expect(s.chain.every(s.grid.contains), isTrue);
      expect(s.best, 2);
      expect(s.roundsCleared, 1);
    });

    test('틀리면 기회를 쓰고 같은 줄로 다시, 기회 2번 다 쓰면 끝', () {
      final s = MarketSession(startLength: 3, random: Random(4));
      final chain = List.of(s.chain);
      s.record(false);
      expect(s.livesLeft, 1);
      expect(s.chain, chain);
      expect(s.isOver, isFalse);
      s.record(false);
      expect(s.isOver, isTrue);
      expect(() => s.record(true), throwsStateError);
    });

    test('순서가 다르면 틀림', () {
      final s = MarketSession(startLength: 3, random: Random(5));
      expect(s.isCorrect(s.chain.reversed.toList()), isFalse);
      expect(s.isCorrect(s.chain.sublist(0, 2)), isFalse);
    });

    test('문장: "시장에 가면", "사과도 있고", …, 마지막은 "있어요"', () {
      final s = MarketSession(startLength: 3, random: Random(6));
      final parts = s.speechParts;
      expect(parts.first, '시장에 가면');
      expect(parts.length, 4);
      expect(parts[1], '${s.chain[0].name}도 있고');
      expect(parts.last, '${s.chain[2].name}도 있어요');
    });

    test('별과 다음 시작 길이', () {
      final s = MarketSession(startLength: 2, random: Random(7));
      for (var i = 0; i < 5; i++) {
        s.record(true);
      }
      expect(s.stars, 3);
      expect(s.best, 6); // 2,3,4,5,6 성공
      expect(s.nextStartLength, 5);
      expect(MarketSession(startLength: 2).nextStartLength, 2); // 최소 2
    });

    test('그림판 12개를 다 기억하면 끝', () {
      final s = MarketSession(startLength: 11, random: Random(8));
      s.record(true); // 11 성공 → 12개
      expect(s.isOver, isFalse);
      s.record(true); // 12 성공
      expect(s.isOver, isTrue);
    });
  });

  group('지시 따르기', () {
    test('모든 칸은 (색깔, 물건) 조합이 달라서 지시로 하나만 가리킨다', () {
      final r = Random(1);
      for (var steps = 2; steps <= 5; steps++) {
        for (var n = 0; n < 200; n++) {
          final t = generateInstructionTrial(steps, r);
          final spec = boardSpec(steps);
          expect(t.board.length, spec.cells);
          expect(t.board.map((c) => c.label).toSet().length, spec.cells);
          expect(t.board.map((c) => c.item).toSet().length, spec.distinct);
          expect(t.targets.length, steps);
          expect(t.targets.toSet().length, steps);
          // 설명으로 칸을 다시 찾으면 정확히 그 칸 하나
          for (final i in t.targets) {
            final d = t.describe(i);
            final matches = [
              for (var j = 0; j < t.board.length; j++)
                if (d.contains('상자')
                    ? d ==
                          '${t.board[j].color.name} 상자의 ${t.board[j].item.name}'
                    : d == t.board[j].item.name)
                  j,
            ];
            expect(matches, [i]);
          }
        }
      }
    });

    test('3단계부터는 색깔을 들어야 하는 지시가 최소 하나', () {
      final r = Random(2);
      for (var steps = 3; steps <= 5; steps++) {
        for (var n = 0; n < 200; n++) {
          final t = generateInstructionTrial(steps, r);
          expect(t.targets.any((i) => t.describe(i).contains('상자')), isTrue);
        }
      }
    });

    test('2단계는 물건 이름만으로 충분', () {
      final t = generateInstructionTrial(2, Random(3));
      expect(t.targets.every((i) => !t.describe(i).contains('상자')), isTrue);
    });

    test('문장 조각: 처음 / 그다음 / 마지막으로', () {
      final t = generateInstructionTrial(3, Random(4));
      final p = t.speechParts;
      expect(p.length, 3);
      expect(p[0], endsWith('누르고,'));
      expect(p[1], startsWith('그다음 '));
      expect(p[2], startsWith('마지막으로 '));
      expect(p[2], endsWith('눌러요.'));
    });

    test('채점은 순서까지 본다', () {
      final t = generateInstructionTrial(3, Random(5));
      expect(t.isCorrect(t.targets), isTrue);
      expect(t.isCorrect(t.targets.reversed.toList()), isFalse);
      expect(t.isCorrect(t.targets.sublist(0, 2)), isFalse);
    });
  });
}
