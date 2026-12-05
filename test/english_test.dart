import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:memory_playground/core/spaced_repetition.dart';
import 'package:memory_playground/core/storage.dart';
import 'package:memory_playground/data/repositories/word_repository.dart';
import 'package:memory_playground/data/seed/words_seed.dart';
import 'package:memory_playground/features/games/english/english_logic.dart';

void main() {
  final day1 = DateTime(2026, 12, 5, 19, 30); // 시각은 무시되어야 함
  DateTime d(int offset) => DateTime(2026, 12, 5 + offset);

  group('간격 반복', () {
    test('새 단어는 상자 1, 오늘 복습', () {
      final p = SpacedRepetition.introduce('w', day1);
      expect(p.box, 1);
      expect(p.due, d(0));
      expect(p.firstSeen, d(0));
    });

    test('맞힐 때마다 1 → 3 → 7 → 14 → 30일 뒤, 상자 6이면 익힘', () {
      var p = SpacedRepetition.introduce('w', day1);
      final gaps = <int>[];
      var now = day1;
      for (var i = 0; i < 5; i++) {
        p = SpacedRepetition.review(p, true, now);
        gaps.add(p.due.difference(SpacedRepetition.dateOnly(now)).inDays);
        now = p.due;
      }
      expect(gaps, [1, 3, 7, 14, 30]);
      expect(p.box, 6);
      expect(p.mastered, isTrue);
      expect(p.correctCount, 5);
      // 익힌 뒤에도 맞히면 30일 간격 유지
      expect(SpacedRepetition.review(p, true, now).box, 6);
    });

    test('틀리면 상자 1로, 내일 다시', () {
      var p = SpacedRepetition.introduce('w', day1);
      p = SpacedRepetition.review(p, true, day1);
      p = SpacedRepetition.review(p, true, d(1));
      expect(p.box, 3);
      p = SpacedRepetition.review(p, false, d(4));
      expect(p.box, 1);
      expect(p.due, d(5));
      expect(p.wrongCount, 1);
      expect(p.firstSeen, d(0)); // 처음 본 날은 유지
    });

    test('계획: 새 단어는 순서대로 하루 한도까지, 오늘 이미 배운 수만큼 줄어듦', () {
      final ids = ['a', 'b', 'c', 'd', 'e'];
      var plan = SpacedRepetition.plan(
        orderedWordIds: ids,
        progress: {},
        now: day1,
        newPerDay: 3,
      );
      expect(plan.newWordIds, ['a', 'b', 'c']);
      expect(plan.reviewWordIds, isEmpty);

      // a, b를 오늘 배우고 맞힘 → 내일 복습, 오늘 새 단어는 1개만 더
      final progress = {
        for (final id in ['a', 'b'])
          id: SpacedRepetition.review(
            SpacedRepetition.introduce(id, day1),
            true,
            day1,
          ),
      };
      plan = SpacedRepetition.plan(
        orderedWordIds: ids,
        progress: progress,
        now: day1,
        newPerDay: 3,
      );
      expect(plan.newWordIds, ['c']);
      expect(plan.reviewWordIds, isEmpty);

      // 다음 날: a, b 복습 + 새 단어 3개
      plan = SpacedRepetition.plan(
        orderedWordIds: ids,
        progress: progress,
        now: d(1),
        newPerDay: 3,
      );
      expect(plan.reviewWordIds.toSet(), {'a', 'b'});
      expect(plan.newWordIds, ['c', 'd', 'e']);
    });

    test('계획: 밀린 복습이 먼저, 단어장에서 빠진 단어는 제외', () {
      final progress = {
        'old': SpacedRepetition.introduce('old', d(-5)),
        'new': SpacedRepetition.introduce('new', d(-1)),
        'hidden': SpacedRepetition.introduce('hidden', d(-9)),
      };
      final plan = SpacedRepetition.plan(
        orderedWordIds: ['old', 'new'],
        progress: progress,
        now: day1,
        newPerDay: 3,
      );
      expect(plan.reviewWordIds, ['old', 'new']);
    });

    test('toMap/fromMap 왕복', () {
      final p = SpacedRepetition.review(
        SpacedRepetition.introduce('w', day1),
        false,
        day1,
      );
      final r = WordProgress.fromMap(p.toMap());
      expect(
        [r.wordId, r.box, r.due, r.firstSeen, r.wrongCount],
        [p.wordId, p.box, p.due, p.firstSeen, p.wrongCount],
      );
    });
  });

  group('영어 한 판', () {
    final words = builtinWords;

    test('복습 먼저, 새 단어는 뒤에', () {
      final s = EnglishSession(
        newWords: words.sublist(0, 3),
        reviews: words.sublist(10, 12),
        pool: words,
        random: Random(1),
      );
      expect(s.queue.length, 5);
      expect(s.queue.take(2).every((q) => !q.isNew), isTrue);
      expect(s.queue.skip(2).every((q) => q.isNew), isTrue);
    });

    test('보기: 정답 포함 4개, 그림이 모두 다름', () {
      final s = EnglishSession(
        newWords: const [],
        reviews: words,
        pool: words,
        random: Random(2),
      );
      for (final w in words) {
        final c = s.choicesFor(w);
        expect(c.length, 4);
        expect(c.contains(w), isTrue);
        expect(c.map((e) => e.emoji).toSet().length, 4);
      }
    });

    test('틀린 단어는 끝에서 한 번 더, 별·기록은 처음 시도 기준', () {
      final s = EnglishSession(
        newWords: words.sublist(0, 2),
        reviews: const [],
        pool: words,
        random: Random(3),
      );
      final firstWord = s.current.word;
      expect(s.answer(false), isTrue); // 처음 시도 → 진도 저장
      expect(s.answer(true), isTrue);
      expect(s.isFinished, isFalse);
      expect(s.current.retry, isTrue);
      expect(s.current.word, firstWord);
      expect(s.answer(true), isFalse); // 다시 낸 문항 → 진도 저장 안 함
      expect(s.isFinished, isTrue);
      expect(s.firstTryCorrect, 1);
      expect(s.wordCount, 2);
      expect(s.stars, 2);
      expect(s.toRecord(profileId: 'p')['wrongWordIds'], [firstWord.id]);
    });
  });

  group('단어장', () {
    late Directory dir;
    late ProviderContainer container;
    setUp(() async {
      dir = await Directory.systemTemp.createTemp('mp_words');
      Hive.init(dir.path);
      await Hive.openBox(Boxes.words);
      await Hive.openBox(Boxes.wordProgress);
      await Hive.openBox(Boxes.settings);
      container = ProviderContainer();
    });
    tearDown(() async {
      container.dispose();
      await Hive.deleteFromDisk();
      await dir.delete(recursive: true);
    });

    test('추가한 단어가 먼저, 숨긴 기본 단어는 제외, 삭제 시 진도도 삭제', () async {
      final n = container.read(wordsProvider.notifier);
      expect(container.read(wordsProvider).active.length, builtinWords.length);

      final rocket = await n.add(
        english: ' rocket ',
        korean: '로켓',
        emoji: '🚀',
      );
      expect(rocket.english, 'rocket');
      expect(container.read(wordsProvider).active.first.id, rocket.id);

      await n.setHidden('b_dog', true);
      final lib = container.read(wordsProvider);
      expect(lib.active.any((w) => w.id == 'b_dog'), isFalse);
      expect(lib.active.length, builtinWords.length); // +1 추가, -1 숨김

      final progressRepo = container.read(wordProgressRepositoryProvider);
      await progressRepo.save(
        'p1',
        SpacedRepetition.introduce(rocket.id, day1),
      );
      await progressRepo.save('p1', SpacedRepetition.introduce('b_cat', day1));
      await n.remove(rocket.id);
      expect(container.read(wordsProvider).custom, isEmpty);
      expect(progressRepo.allFor('p1').keys, ['b_cat']);

      await progressRepo.deleteProfile('p1');
      expect(progressRepo.allFor('p1'), isEmpty);
    });
  });
}
