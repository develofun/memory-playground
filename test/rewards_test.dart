import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:memory_playground/core/rewards.dart';
import 'package:memory_playground/core/storage.dart';
import 'package:memory_playground/data/repositories/game_repository.dart';
import 'package:memory_playground/data/repositories/sticker_repository.dart';
import 'package:memory_playground/features/games/market/market_logic.dart';

void main() {
  group('스티커 고르기', () {
    test('40종, 그림 중복 없음', () {
      expect(stickerCatalog.length, 40);
      expect(stickerCatalog.map((s) => s.emoji).toSet().length, 40);
    });

    test('아직 없는 것 중에서 고르고, 다 모으면 중복 허용', () {
      final r = Random(1);
      final owned = <String>{};
      for (var i = 0; i < 40; i++) {
        final s = pickSticker(owned, r);
        expect(owned.contains(s.emoji), isFalse);
        owned.add(s.emoji);
      }
      expect(owned.length, 40);
      expect(stickerCatalog.contains(pickSticker(owned, r)), isTrue);
    });
  });

  group('연속 기록', () {
    final today = DateTime(2026, 12, 10, 20);
    DateTime d(int offset) => DateTime(2026, 12, 10 + offset);

    test('오늘까지 이어진 날 수', () {
      expect(currentStreak({d(0), d(-1), d(-2), d(-4)}, today), 3);
    });
    test('오늘 아직 안 했으면 어제까지로 센다', () {
      expect(currentStreak({d(-1), d(-2)}, today), 2);
    });
    test('어제도 안 했으면 0', () {
      expect(currentStreak({d(-2), d(-3)}, today), 0);
      expect(currentStreak({}, today), 0);
    });
    test('달이 바뀌어도 이어짐', () {
      expect(
        currentStreak({
          DateTime(2026, 12, 1),
          DateTime(2026, 11, 30),
        }, DateTime(2026, 12, 1)),
        2,
      );
    });
  });

  group('시장에 가면: 코스용 라운드 상한', () {
    test('maxRounds만큼 성공하면 끝', () {
      final s = MarketSession(startLength: 2, maxRounds: 5, random: Random(1));
      for (var i = 0; i < 4; i++) {
        s.record(true);
        expect(s.isOver, isFalse);
      }
      s.record(true);
      expect(s.isOver, isTrue);
      expect(s.stars, 3);
    });
  });

  group('스티커 저장소', () {
    late Directory dir;
    late StickerRepository repo;
    late GameRepository games;
    setUp(() async {
      dir = await Directory.systemTemp.createTemp('mp_stickers');
      Hive.init(dir.path);
      await Hive.openBox(Boxes.stickers);
      await Hive.openBox(Boxes.sessions);
      await Hive.openBox(Boxes.levels);
      games = GameRepository();
      repo = StickerRepository(games);
    });
    tearDown(() async {
      await Hive.deleteFromDisk();
      await dir.delete(recursive: true);
    });

    final day1 = DateTime(2026, 12, 10, 9);
    final day2 = DateTime(2026, 12, 11, 9);

    test('하루 한도: 코스 1장, 별 3장. 다음 날 다시 받음', () async {
      expect(await repo.award('p', StickerSource.course, now: day1), isNotNull);
      expect(await repo.award('p', StickerSource.course, now: day1), isNull);
      for (var i = 0; i < 3; i++) {
        expect(
          await repo.award('p', StickerSource.stars, now: day1),
          isNotNull,
        );
      }
      expect(await repo.award('p', StickerSource.stars, now: day1), isNull);
      expect(await repo.award('p', StickerSource.course, now: day2), isNotNull);
      expect(repo.ownedEmojis('p').length, 5); // 모두 다른 스티커
      expect(repo.awardsFor('other'), isEmpty);
    });

    test('코스 기록으로 달력 도장·오늘 완료 여부', () async {
      expect(repo.courseDoneToday('p', day1), isFalse);
      await games.saveRecord({
        'profileId': 'p',
        'gameId': courseGameId,
        'startedAt': day1.toIso8601String(),
      });
      expect(repo.courseDays('p'), {DateTime(2026, 12, 10)});
      expect(repo.courseDoneToday('p', day1), isTrue);
      expect(repo.courseDoneToday('p', day2), isFalse);
    });

    test('프로필 삭제 시 스티커도 삭제', () async {
      await repo.award('p', StickerSource.course, now: day1);
      await repo.award('q', StickerSource.course, now: day1);
      await repo.deleteProfile('p');
      expect(repo.awardsFor('p'), isEmpty);
      expect(repo.awardsFor('q').length, 1);
    });
  });
}
