import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:memory_playground/core/storage.dart';
import 'package:memory_playground/data/repositories/game_repository.dart';
import 'package:memory_playground/data/repositories/mission_repository.dart';
import 'package:memory_playground/data/repositories/sticker_repository.dart';
import 'package:memory_playground/data/seed/missions_seed.dart';
import 'package:memory_playground/features/together/turn_market_logic.dart';

const kid = TurnPlayer('아이', '🐶');
const mom = TurnPlayer('엄마', '👩');

TurnMarketSession session(TurnMode mode, {int first = 0}) => TurnMarketSession(
  mode: mode,
  players: const [kid, mom],
  firstPlayer: first,
  random: Random(3),
);

/// 지금 차례 사람이 줄을 맞게 기억하고 새 물건 하나를 더한다.
void playCorrectTurn(TurnMarketSession s) {
  if (s.stage == TurnStage.recall) {
    s.recordRecall(s.isCorrect(List.of(s.chain)));
  }
  if (!s.isOver) s.addItem(s.available.first);
}

void main() {
  group('번갈아 시장에 가면', () {
    test('첫 차례는 고르기만, 그다음부터 기억 → 고르기, 차례가 번갈아', () {
      final s = session(TurnMode.coop, first: 1);
      expect(s.current, 1);
      expect(s.stage, TurnStage.add);
      s.addItem(s.grid[0]);
      expect(s.current, 0);
      expect(s.stage, TurnStage.recall);
      s.recordRecall(s.isCorrect([s.grid[0]]));
      expect(s.stage, TurnStage.add);
      expect(s.current, 0, reason: '맞힌 사람이 이어서 물건을 고른다');
      s.addItem(s.grid[1]);
      expect(s.current, 1);
      expect(s.chain, [s.grid[0], s.grid[1]]);
      expect(s.best, 1);
      expect(s.recalls, [1, 0]);
    });

    test('이미 있는 물건은 고를 수 없다', () {
      final s = session(TurnMode.coop);
      s.addItem(s.grid[0]);
      s.recordRecall(true);
      expect(() => s.addItem(s.grid[0]), throwsArgumentError);
    });

    test('협동: 틀리면 하트 하나, 상대가 같은 줄부터. 하트를 다 쓰면 끝', () {
      final s = session(TurnMode.coop);
      playCorrectTurn(s); // 아이: 1개
      playCorrectTurn(s); // 엄마: 1개 기억 + 추가 → 2개
      expect(s.current, 0);
      s.recordRecall(s.isCorrect([s.chain[1], s.chain[0]]));
      expect(s.hearts, 2);
      expect(s.current, 1);
      expect(s.stage, TurnStage.recall);
      expect(s.chain.length, 2, reason: '줄은 그대로');
      s.recordRecall(false);
      s.recordRecall(false);
      expect(s.isOver, isTrue);
      expect(s.misses, [2, 1]);
      expect(s.winner, isNull);
    });

    test('대결: 먼저 틀린 사람이 진다', () {
      final s = session(TurnMode.duel);
      playCorrectTurn(s);
      playCorrectTurn(s);
      s.recordRecall(false); // 아이 차례에서 틀림
      expect(s.isOver, isTrue);
      expect(s.loser, 0);
      expect(s.winner, 1);
      final r = s.toRecord(profileId: 'p');
      expect(r['winner'], '엄마');
      expect(r['mode'], 'duel');
      expect(r['bestCorrectLevel'], 1);
    });

    test('그림판을 모두 기억하면 끝 (완주)', () {
      final s = session(TurnMode.duel);
      while (!s.isOver) {
        playCorrectTurn(s);
      }
      expect(s.completed, isTrue);
      expect(s.best, TurnMarketConfig.gridSize);
      expect(s.winner, isNull);
    });

    test('읽어 줄 문장', () {
      final s = session(TurnMode.coop);
      s.addItem(s.grid[0]);
      expect(s.speechParts, ['시장에 가면', '${s.grid[0].name}도 있어요']);
    });
  });

  group('놀이 미션 카드', () {
    late Directory dir;
    late MissionRepository repo;
    late StickerRepository stickers;
    setUp(() async {
      dir = await Directory.systemTemp.createTemp('mp_missions');
      Hive.init(dir.path);
      await Hive.openBox(Boxes.stickers);
      await Hive.openBox(Boxes.sessions);
      await Hive.openBox(Boxes.levels);
      final games = GameRepository();
      stickers = StickerRepository(games);
      repo = MissionRepository(games, stickers);
    });
    tearDown(() async {
      await Hive.deleteFromDisk();
      await dir.delete(recursive: true);
    });

    final day1 = DateTime(2026, 12, 10, 9);

    test('20장, id 중복 없음', () {
      expect(missions.length, 20);
      expect(missions.map((m) => m.id).toSet().length, 20);
    });

    test('뽑은 카드는 저장되고, 다시 뽑으면 다른 카드', () async {
      expect(repo.current('p'), isNull);
      final a = await repo.draw('p', now: day1, random: Random(1));
      expect(repo.current('p')?.id, a.id);
      for (var i = 0; i < 10; i++) {
        final prev = repo.current('p')!;
        final next = await repo.draw('p', now: day1);
        expect(next.id, isNot(prev.id));
      }
      expect(repo.current('q'), isNull);
    });

    test('완료하면 기록, 카드 내려놓기, 스티커는 하루 3장까지', () async {
      for (var i = 0; i < 4; i++) {
        final m = await repo.draw('p', now: day1);
        final sticker = await repo.complete('p', m, now: day1);
        expect(sticker == null, i == 3, reason: '${i + 1}번째');
        expect(repo.current('p'), isNull);
      }
      expect(repo.doneToday('p', day1), 4);
      expect(repo.doneToday('p', day1.add(const Duration(days: 1))), 0);
      expect(repo.logFor('p').length, 4);
    });

    test('최근 7일 안에 한 카드는 되도록 다시 안 나온다', () async {
      final done = <String>{};
      for (var i = 0; i < 19; i++) {
        final m = await repo.draw('p', now: day1, random: Random(i));
        expect(done.contains(m.id), isFalse);
        done.add(m.id);
        await repo.complete('p', m, now: day1);
      }
      final last = await repo.draw('p', now: day1);
      expect(done.contains(last.id), isFalse, reason: '남은 한 장');
    });
  });
}
