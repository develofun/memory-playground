import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:memory_playground/app.dart';
import 'package:memory_playground/core/backup.dart';
import 'package:memory_playground/core/reminder.dart';
import 'package:memory_playground/data/repositories/game_repository.dart';
import 'package:memory_playground/data/repositories/sticker_repository.dart';
import 'package:memory_playground/features/parent/parent_home_screen.dart';
import 'package:memory_playground/features/parent/reminder_screen.dart';

/// 안드로이드 앱인 척하는 알림 (실제 예약은 하지 않고 횟수만 센다).
class FakeReminders extends ReminderService {
  FakeReminders({this.allowed = false})
    : super(StickerRepository(GameRepository()));
  bool allowed;
  int requests = 0;
  int refreshes = 0;

  @override
  bool get supported => true;
  @override
  Future<bool> isAllowed() async => allowed;
  @override
  Future<bool> requestPermission() async {
    requests++;
    return allowed = true;
  }

  @override
  Future<void> refresh({DateTime? now}) async => refreshes++;
}

void main() {
  DateTime d(int day, [int h = 0, int m = 0]) => DateTime(2026, 12, day, h, m);
  ReminderChild child(String name, List<int> days) =>
      (name: name, courseDays: {for (final x in days) d(x)});

  group('알림 계획', () {
    test('아이가 없으면 알림 없음', () {
      expect(
        planReminders(children: [], now: d(6, 10), minutes: 19 * 60),
        isEmpty,
      );
    });

    test('기록 없는 아이: 오늘부터 7일 매일 놀이 알림 (저녁 7시)', () {
      final slots = planReminders(
        children: [child('하늘', [])],
        now: d(6, 10),
        minutes: 19 * 60,
      );
      expect(slots.map((s) => s.at), [for (var i = 6; i < 13; i++) d(i, 19)]);
      expect(slots.first.title, '🧠 기억력 놀이 시간이에요');
      expect(slots.first.body, '하늘, 오늘의 코스 하러 가요! (10분)');
    });

    test('알림 시간이 이미 지났으면 오늘 것은 빼고 내일부터', () {
      final slots = planReminders(
        children: [child('하늘', [])],
        now: d(6, 19, 30),
        minutes: 19 * 60,
      );
      expect(slots.first.at, d(7, 19));
      expect(slots.length, 6);
    });

    test('어제까지 3일 연속, 오늘 아직 → 오늘은 연속 기록 알림, 내일부터는 끊긴 것으로 매일 알림', () {
      final slots = planReminders(
        children: [
          child('하늘', [3, 4, 5]),
        ],
        now: d(6, 10),
        minutes: 19 * 60,
      );
      expect(slots[0].at, d(6, 19));
      expect(slots[0].title, '🔥 연속 기록이 끊기기 전에!');
      expect(slots[0].body, '하늘 3일 연속 중이에요. 오늘의 코스로 4일째를 채워요!');
      expect(slots[1].title, '🧠 기억력 놀이 시간이에요');
    });

    test('오늘 이미 했으면 오늘은 안 보내고, 내일은 연속 기록 알림', () {
      final slots = planReminders(
        children: [
          child('하늘', [5, 6]),
        ],
        now: d(6, 10),
        minutes: 19 * 60,
      );
      expect(slots.first.at, d(7, 19));
      expect(slots.first.body, '하늘 2일 연속 중이에요. 오늘의 코스로 3일째를 채워요!');
      expect(slots.length, 6);
    });

    test('아이 둘: 오늘 안 한 아이만, 연속 중인 아이를 알림', () {
      final slots = planReminders(
        children: [
          child('하늘', [6]),
          child('바다', [4, 5]),
          child('별', []),
        ],
        now: d(6, 10),
        minutes: 8 * 60 + 30,
        days: 2,
      );
      // 8:30은 이미 지남 → 내일 것만
      expect(slots.single.at, d(7, 8, 30));
      expect(slots.single.body, '하늘 1일 연속 중이에요. 오늘의 코스로 2일째를 채워요!');

      final today = planReminders(
        children: [
          child('하늘', [6]),
          child('바다', [4, 5]),
          child('별', []),
        ],
        now: d(6, 10),
        minutes: 20 * 60,
        days: 1,
      );
      expect(today.single.body, '바다 2일 연속 중이에요. 오늘의 코스로 3일째를 채워요!');
    });

    test('모두 오늘 했으면 오늘 알림 없음', () {
      final slots = planReminders(
        children: [
          child('하늘', [6]),
          child('바다', [6]),
        ],
        now: d(6, 10),
        minutes: 19 * 60,
        days: 1,
      );
      expect(slots, isEmpty);
    });

    test('시간 표시', () {
      expect(formatReminderTime(19 * 60), '오후 7:00');
      expect(formatReminderTime(8 * 60 + 5), '오전 8:05');
      expect(formatReminderTime(0), '오전 12:00');
      expect(formatReminderTime(12 * 60 + 30), '오후 12:30');
    });
  });

  group('화면', () {
    late Directory tempDir;
    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('mp_reminder');
      Hive.init(tempDir.path);
      for (final b in backupBoxes) {
        await Hive.openBox(b);
      }
    });
    tearDown(() async {
      await Hive.deleteFromDisk();
      await tempDir.delete(recursive: true);
    });

    Widget wrap(Widget child, FakeReminders fake) => ProviderScope(
      overrides: [reminderServiceProvider.overrideWithValue(fake)],
      child: MaterialApp(theme: buildAppTheme(), home: child),
    );

    testWidgets('기본은 켜짐·오후 7시, 허락 안 됐으면 안내 → 허락하기', (tester) async {
      final fake = FakeReminders();
      await tester.pumpWidget(wrap(const ReminderScreen(), fake));
      await tester.pumpAndSettle();
      expect(find.text('오후 7:00'), findsOneWidget);
      expect(find.text('알림이 허락되지 않았어요'), findsOneWidget);

      await tester.tap(find.text('허락하기'));
      await tester.pumpAndSettle();
      expect(fake.requests, 1);
      expect(find.text('알림이 허락되지 않았어요'), findsNothing);
      expect(fake.refreshes, greaterThan(0));
    });

    testWidgets('끄면 저장되고 시간 줄은 비활성', (tester) async {
      final fake = FakeReminders(allowed: true);
      await tester.pumpWidget(wrap(const ReminderScreen(), fake));
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        await tester.tap(find.byType(Switch));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();
      expect(ReminderSettings.enabled, isFalse);
      expect(fake.refreshes, 1);
      final timeTile = tester.widget<ListTile>(
        find.ancestor(of: find.text('알림 시간'), matching: find.byType(ListTile)),
      );
      expect(timeTile.enabled, isFalse);
    });

    testWidgets('부모 메뉴에 놀이 알림 줄', (tester) async {
      await tester.runAsync(() => ReminderSettings.setMinutes(20 * 60 + 30));
      await tester.pumpWidget(
        wrap(ParentHomeScreen(now: DateTime(2026, 12, 6)), FakeReminders()),
      );
      expect(find.text('놀이 알림'), findsOneWidget);
      expect(find.text('켜짐 · 오후 8:30'), findsOneWidget);
    });
  });
}
