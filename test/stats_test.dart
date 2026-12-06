import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:memory_playground/app.dart';
import 'package:memory_playground/core/spaced_repetition.dart';
import 'package:memory_playground/core/storage.dart';
import 'package:memory_playground/core/tts_service.dart';
import 'package:memory_playground/data/models/word.dart';
import 'package:memory_playground/data/repositories/game_repository.dart';
import 'package:memory_playground/data/repositories/profile_repository.dart';
import 'package:memory_playground/data/repositories/word_repository.dart';
import 'package:memory_playground/features/games/market/market_logic.dart';
import 'package:memory_playground/features/parent/stats_logic.dart';
import 'package:memory_playground/features/parent/stats_screen.dart';

import 'helpers/fake_tts.dart';

Map<String, dynamic> rec(
  String gameId,
  String startedAt, {
  int? best,
  int correct = 0,
  int? trials,
  int? total,
  int? attempts,
  String? mode,
}) => {
  'profileId': 'p',
  'gameId': gameId,
  'startedAt': startedAt,
  'correctCount': correct,
  'bestCorrectLevel': best,
  if (trials != null)
    'trials': [
      for (var i = 0; i < trials; i++) {'level': 2, 'correct': true},
    ],
  'total': ?total,
  'attempts': ?attempts,
  'mode': ?mode,
};

void main() {
  final now = DateTime(2026, 12, 6, 18);

  group('RecordStats', () {
    final records = [
      rec(
        'digit_backward',
        '2026-11-20T10:00:00',
        best: 7,
        correct: 6,
        trials: 6,
      ), // 기간 밖
      rec(
        'digit_backward',
        '2026-12-01T10:00:00',
        best: 3,
        correct: 4,
        trials: 6,
      ),
      rec(
        'digit_backward',
        '2026-12-01T19:00:00',
        best: 4,
        correct: 3,
        trials: 6,
      ),
      rec(
        'digit_backward',
        '2026-12-05T10:00:00',
        best: 5,
        correct: 5,
        trials: 6,
      ),
      rec(
        'digit_backward',
        '2026-12-06T09:00:00',
        correct: 0,
        trials: 6,
      ), // 하나도 못 맞힘
      rec(
        'market',
        '2026-12-04T10:00:00',
        best: 4,
        correct: 3,
      ), // attempts 없는 옛 기록
      rec('market', '2026-12-05T10:00:00', best: 5, correct: 4, attempts: 6),
      rec('english', '2026-12-05T11:00:00', correct: 3, total: 4),
      rec('mission', '2026-12-03T10:00:00'),
      rec('together_market', '2026-12-03T11:00:00', mode: 'coop'),
      rec('together_market', '2026-12-06T11:00:00', mode: 'duel'),
      rec('together_market', '2026-12-06T12:00:00', mode: 'coop'),
    ];
    final stats = RecordStats(records, now: now, days: 7);

    test('기간: 오늘 포함 7일', () {
      expect(stats.firstDay, DateTime(2026, 11, 30));
      expect(stats.dayList.length, 7);
      expect(stats.dayList.last, DateTime(2026, 12, 6));
    });

    test('하루 여러 판이면 그날 최고 단계 한 점, 못 맞힌 판은 점 없음', () {
      final g = stats.game('digit_backward');
      expect(g.plays, 4);
      expect([for (final d in g.daily) (d.day.day, d.best)], [(1, 4), (5, 5)]);
      expect(g.best, 5);
      expect(g.correct, 12);
      expect(g.attempts, 24);
      expect(g.accuracy, 0.5);
    });

    test('도전 횟수를 모르는 옛 시장 기록은 정답률에서 빠짐', () {
      final g = stats.game('market');
      expect(g.plays, 2);
      expect(g.accuracy, closeTo(4 / 6, 1e-9));
      expect(g.best, 5);
    });

    test('기록 없는 게임은 정답률 null', () {
      final g = stats.game('instruction');
      expect(g.plays, 0);
      expect(g.accuracy, isNull);
      expect(g.best, isNull);
    });

    test('영어는 total로 정답률', () {
      expect(stats.game('english').accuracy, 0.75);
    });

    test('놀았던 날 수, 함께하기 모드별', () {
      expect(stats.activeDays, 5); // 1, 3, 4, 5, 6일
      expect(stats.count('mission'), 1);
      final t = stats.togetherCounts('together_market');
      expect((t.coop, t.duel), (2, 1));
    });

    test('30일로 넓히면 옛 기록도 포함', () {
      final s30 = RecordStats(records, now: now, days: 30);
      expect(s30.game('digit_backward').plays, 5);
      expect(s30.game('digit_backward').best, 7);
    });
  });

  test('시장 기록에 도전 횟수 저장', () {
    final s = MarketSession(startLength: 2);
    s.record(true);
    s.record(false);
    s.record(true);
    final r = s.toRecord(profileId: 'p');
    expect(r['correctCount'], 2);
    expect(r['attempts'], 3);
  });

  test('자주 틀리는 단어: 많이 틀린 순, 틀린 적 없거나 지운 단어는 빠짐', () {
    WordProgress p(String id, int wrong, int right) => WordProgress(
      wordId: id,
      box: 1,
      due: now,
      firstSeen: now,
      wrongCount: wrong,
      correctCount: right,
    );
    final words = {
      for (final id in ['a', 'b', 'c', 'd'])
        id: WordItem(id: id, english: id, korean: id, emoji: '🍎'),
    };
    final list = frequentlyWrong({
      'a': p('a', 1, 5),
      'b': p('b', 3, 0),
      'c': p('c', 0, 2),
      'd': p('d', 1, 1),
      'gone': p('gone', 9, 0),
    }, (id) => words[id]);
    expect([for (final w in list) w.word.id], ['b', 'd', 'a']);
  });

  group('기록 화면', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('mp_stats');
      Hive.init(tempDir.path);
      for (final b in [
        Boxes.profiles,
        Boxes.settings,
        Boxes.levels,
        Boxes.sessions,
        Boxes.words,
        Boxes.wordProgress,
        Boxes.stickers,
      ]) {
        await Hive.openBox(b);
      }
    });

    tearDown(() async {
      await Hive.deleteFromDisk();
      await tempDir.delete(recursive: true);
    });

    testWidgets('요약·그래프·단어·아이 전환', (tester) async {
      final container = ProviderContainer(
        overrides: [ttsServiceProvider.overrideWithValue(FakeTts())],
      );
      addTearDown(container.dispose);
      final (a, b) = (await tester.runAsync(() async {
        final profiles = container.read(profilesProvider.notifier);
        final a = await profiles.add(name: '첫째', avatar: '🐶');
        final b = await profiles.add(name: '둘째', avatar: '🐱');
        await container.read(currentProfileIdProvider.notifier).select(a.id);
        final games = container.read(gameRepositoryProvider);
        for (final r in [
          rec(
            'digit_backward',
            '2026-12-04T10:00:00',
            best: 3,
            correct: 3,
            trials: 6,
          ),
          rec(
            'digit_backward',
            '2026-12-05T10:00:00',
            best: 4,
            correct: 6,
            trials: 6,
          ),
          rec('course', '2026-12-05T10:00:00'),
          rec('course', '2026-12-06T10:00:00'),
        ]) {
          await games.saveRecord({...r, 'profileId': a.id});
        }
        await games.saveRecord({
          ...rec(
            'market',
            '2026-12-06T10:00:00',
            best: 6,
            correct: 5,
            attempts: 7,
          ),
          'profileId': b.id,
        });
        await container
            .read(wordProgressRepositoryProvider)
            .save(
              a.id,
              WordProgress(
                wordId: container.read(wordsProvider).active.first.id,
                box: 1,
                due: now,
                firstSeen: now,
                wrongCount: 2,
              ),
            );
        return (a, b);
      }))!;
      expect(a.name, '첫째');
      expect(b.name, '둘째');

      // 카드가 모두 한 화면에 그려지도록 세로로 긴 화면
      tester.view.physicalSize = const Size(800, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: buildAppTheme(),
            home: StatsScreen(now: now),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('첫째의 기록'), findsOneWidget);
      expect(find.text('🔥 오늘의 코스 연속 2일'), findsOneWidget);
      expect(find.text('최근 7일 중 3일 놀았어요'), findsOneWidget);
      expect(find.text('정답률 75%'), findsOneWidget);
      expect(find.text('2판 · 최고 숫자 4개'), findsOneWidget);
      expect(find.text('이 기간에는 기록이 없어요'), findsNWidgets(2));
      expect(find.textContaining('틀림 2 · 맞힘 0'), findsOneWidget);

      // 30일 보기
      await tester.tap(find.text('최근 30일'));
      await tester.pump();
      expect(find.text('최근 30일 중 3일 놀았어요'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // 둘째로 전환
      await tester.tap(find.text('🐱 둘째'));
      await tester.pump();
      expect(find.text('둘째의 기록'), findsOneWidget);
      expect(find.text('1판 · 최고 물건 6개'), findsOneWidget);
      expect(find.text('정답률 71%'), findsOneWidget);
      expect(find.text('아직 틀린 단어가 없어요'), findsOneWidget);
    });
  });
}
