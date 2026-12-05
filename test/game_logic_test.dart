import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:memory_playground/core/adaptive_level.dart';
import 'package:memory_playground/core/game_session.dart';
import 'package:memory_playground/core/storage.dart';
import 'package:memory_playground/data/repositories/game_repository.dart';
import 'package:memory_playground/features/games/digit_backward/digit_logic.dart';

void main() {
  group('AdaptiveLevel', () {
    test('연속 2번 맞히면 올라가고, 연속 기록은 다시 센다', () {
      final a = AdaptiveLevel(min: 2, max: 7);
      expect(a.record(true), LevelChange.none);
      expect(a.record(true), LevelChange.up);
      expect(a.level, 3);
      expect(a.record(true), LevelChange.none); // 다시 1번째
      expect(a.record(true), LevelChange.up);
      expect(a.level, 4);
    });

    test('연속 2번 틀리면 내려간다', () {
      final a = AdaptiveLevel(min: 2, max: 7, level: 4);
      expect(a.record(false), LevelChange.none);
      expect(a.record(false), LevelChange.down);
      expect(a.level, 3);
    });

    test('맞힘/틀림이 섞이면 연속이 끊긴다', () {
      final a = AdaptiveLevel(min: 2, max: 7, level: 4);
      for (final c in [true, false, true, false, true, false]) {
        expect(a.record(c), LevelChange.none);
      }
      expect(a.level, 4);
    });

    test('최소·최대를 벗어나지 않는다', () {
      final a = AdaptiveLevel(min: 2, max: 3);
      for (var i = 0; i < 10; i++) {
        a.record(true);
      }
      expect(a.level, 3);
      for (var i = 0; i < 10; i++) {
        a.record(false);
      }
      expect(a.level, 2);
      expect(AdaptiveLevel(min: 2, max: 7, level: 99).level, 7);
    });

    test('toMap/fromMap 왕복 시 연속 기록도 유지', () {
      final a = AdaptiveLevel(min: 2, max: 7, level: 5)..record(true);
      final b = AdaptiveLevel.fromMap(a.toMap(), min: 2, max: 7);
      expect(b.level, 5);
      expect(b.correctStreak, 1);
      expect(b.record(true), LevelChange.up);
    });
  });

  group('GameSession', () {
    GameSession session() =>
        GameSession(gameId: 'g', adaptive: AdaptiveLevel(min: 2, max: 7));

    test('6문항 후 끝나고, 더 기록하면 에러', () {
      final s = session();
      for (var i = 0; i < 6; i++) {
        s.record(correct: true);
      }
      expect(s.isFinished, isTrue);
      expect(() => s.record(correct: true), throwsStateError);
    });

    test('별: 80% 이상 3개, 50% 이상 2개, 그 외 1개', () {
      final three = session();
      for (final c in [true, true, true, true, true, false]) {
        three.record(correct: c);
      }
      expect(three.stars, 3); // 5/6 = 83%

      final two = session();
      for (final c in [true, true, true, false, false, false]) {
        two.record(correct: c);
      }
      expect(two.stars, 2);

      final one = session();
      for (var i = 0; i < 6; i++) {
        one.record(correct: false);
      }
      expect(one.stars, 1); // 참여만 해도 1개
    });

    test('다시 듣기를 쓰면 점수 절반', () {
      final s = session();
      for (var i = 0; i < 6; i++) {
        s.record(correct: true, replayed: true);
      }
      expect(s.points, 3);
      expect(s.stars, 2);
    });

    test('맞힌 가장 높은 단계 기록', () {
      final s = session();
      s.record(correct: true); // 2
      s.record(correct: true); // 2 → 3으로 오름
      s.record(correct: false); // 3에서 틀림
      expect(s.bestCorrectLevel, 2);
      expect(session().bestCorrectLevel, isNull);
    });
  });

  group('숫자 거꾸로 로직', () {
    test('길이·범위·중복 없음', () {
      final r = Random(1);
      for (var len = 2; len <= 7; len++) {
        for (var i = 0; i < 100; i++) {
          final d = generateDigits(len, r);
          expect(d.length, len);
          expect(d.every((x) => x >= 1 && x <= 9), isTrue);
          expect(d.toSet().length, len);
        }
      }
    });

    test('거꾸로/순서대로 채점', () {
      expect(isCorrect([4, 7, 2], [2, 7, 4], backward: true), isTrue);
      expect(isCorrect([4, 7, 2], [4, 7, 2], backward: true), isFalse);
      expect(isCorrect([4, 7, 2], [4, 7, 2], backward: false), isTrue);
      expect(isCorrect([4, 7, 2], [2, 7], backward: true), isFalse);
    });
  });

  group('GameRepository', () {
    late Directory dir;
    setUp(() async {
      dir = await Directory.systemTemp.createTemp('mp_repo');
      Hive.init(dir.path);
      await Hive.openBox(Boxes.levels);
      await Hive.openBox(Boxes.sessions);
    });
    tearDown(() async {
      await Hive.deleteFromDisk();
      await dir.delete(recursive: true);
    });

    test('난이도 저장·불러오기, 기록 저장, 프로필 데이터 삭제', () async {
      final repo = GameRepository();
      expect(repo.hasPlayed('p1', 'g'), isFalse);
      expect(repo.loadLevel('p1', 'g', min: 2, max: 7).level, 2);

      await repo.saveLevel('p1', 'g', AdaptiveLevel(min: 2, max: 7, level: 4));
      expect(repo.hasPlayed('p1', 'g'), isTrue);
      expect(repo.loadLevel('p1', 'g', min: 2, max: 7).level, 4);

      final s = GameSession(
        gameId: 'g',
        adaptive: AdaptiveLevel(min: 2, max: 7),
      )..record(correct: true);
      await repo.saveSession('p1', s);
      await repo.saveSession('p2', s);
      expect(repo.sessionsFor('p1').length, 1);
      expect(repo.sessionsFor('p1').single['correctCount'], 1);

      await repo.deleteProfileData('p1');
      expect(repo.hasPlayed('p1', 'g'), isFalse);
      expect(repo.sessionsFor('p1'), isEmpty);
      expect(repo.sessionsFor('p2').length, 1); // 다른 아이 기록은 그대로
    });
  });
}
