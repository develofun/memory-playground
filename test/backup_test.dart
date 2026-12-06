import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:memory_playground/app.dart';
import 'package:memory_playground/core/backup.dart';
import 'package:memory_playground/core/storage.dart';
import 'package:memory_playground/core/tts_service.dart';
import 'package:memory_playground/data/repositories/game_repository.dart';
import 'package:memory_playground/data/repositories/profile_repository.dart';
import 'package:memory_playground/features/parent/backup_screen.dart';
import 'package:memory_playground/features/parent/parent_home_screen.dart';

import 'helpers/fake_tts.dart';

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('mp_backup');
    Hive.init(tempDir.path);
    for (final b in backupBoxes) {
      await Hive.openBox(b);
    }
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    await tempDir.delete(recursive: true);
  });

  Future<void> seed() async {
    await Hive.box(Boxes.profiles).put('p1', {
      'id': 'p1',
      'name': '하늘',
      'avatar': '🐶',
      'createdAt': '2026-12-01T10:00:00.000',
    });
    await Hive.box(Boxes.settings).put(SettingKeys.currentProfileId, 'p1');
    await Hive.box(Boxes.settings).put(SettingKeys.speechRate, 0.8);
    await Hive.box(Boxes.levels).put('p1:market', {'level': 4, 'streak': 1});
    await Hive.box(Boxes.sessions).put('s1', {
      'profileId': 'p1',
      'gameId': 'digit_backward',
      'startedAt': '2026-12-05T10:00:00.000',
      'trials': [
        {'level': 3, 'correct': true, 'replayed': false},
      ],
      'correctCount': 1,
      'bestCorrectLevel': 3,
      'stars': 1,
    });
    await Hive.box(Boxes.wordProgress).put('p1:w1', {'wordId': 'w1', 'box': 2});
    await Hive.box(
      Boxes.stickers,
    ).put('k1', {'profileId': 'p1', 'emoji': '🦄'});
    await Hive.box(Boxes.settings).put(SettingKeys.hiddenWords, ['b1', 'b2']);
  }

  test('내보내기 → 다 지우고 불러오기 → 그대로 돌아온다', () async {
    await seed();
    final before = {
      for (final b in backupBoxes)
        b: {for (final k in Hive.box(b).keys) k: Hive.box(b).get(k)},
    };
    final json = BackupService.exportJson(now: DateTime(2026, 12, 6, 9));

    // 다른 데이터로 바꿔 둠 (불러오면 통째로 교체되어야 함)
    for (final b in backupBoxes) {
      await Hive.box(b).clear();
    }
    await Hive.box(Boxes.profiles).put('other', {'name': '다른 아이'});

    final data = BackupService.parse(json);
    expect(data.exportedAt, DateTime(2026, 12, 6, 9));
    expect(data.profileNames, ['하늘']);
    expect(data.sessionCount, 1);
    await BackupService.restore(data);

    for (final b in backupBoxes) {
      final now = {for (final k in Hive.box(b).keys) k: Hive.box(b).get(k)};
      if (b == Boxes.settings) now.remove(SettingKeys.lastBackupAt);
      expect(jsonEncode(now), jsonEncode(before[b]), reason: b);
    }
    expect(Hive.box(Boxes.profiles).containsKey('other'), isFalse);
    expect(BackupService.lastBackupAt(), DateTime(2026, 12, 6, 9));
    // 불러온 기록을 앱 저장소가 그대로 읽을 수 있다
    expect(GameRepository().sessionsFor('p1').single['bestCorrectLevel'], 3);
  });

  test('파일 이름에 날짜', () {
    expect(
      BackupService.fileName(DateTime(2026, 3, 5)),
      '기억력놀이터-백업-2026-03-05.json',
    );
  });

  group('잘못된 파일', () {
    void expectError(String text, String part) => expect(
      () => BackupService.parse(text),
      throwsA(
        isA<BackupException>().having(
          (e) => e.message,
          'message',
          contains(part),
        ),
      ),
    );

    test('JSON이 아님', () => expectError('hello', '백업 파일이 아니에요'));
    test('다른 앱 JSON', () => expectError('{"a":1}', '기억력 놀이터 백업 파일이 아니에요'));
    test(
      '더 새 형식',
      () => expectError(
        '{"app":"memory_playground","format":99,"exportedAt":"2026-12-06","boxes":{}}',
        '앱을 업데이트',
      ),
    );
    test(
      'boxes 손상',
      () => expectError(
        '{"app":"memory_playground","format":1,"exportedAt":"2026-12-06","boxes":{"profiles":[1]}}',
        '손상',
      ),
    );
    test('빠진 box는 빈 것으로', () {
      final d = BackupService.parse(
        '{"app":"memory_playground","format":1,"exportedAt":"2026-12-06","boxes":{}}',
      );
      expect(d.boxes.keys.toSet(), backupBoxes.toSet());
      expect(d.sessionCount, 0);
    });
  });

  group('백업 안내', () {
    final now = DateTime(2026, 12, 10, 20);
    test('기록이 없으면 안내 안 함', () {
      expect(
        backupReminder(lastBackupAt: null, hasRecords: false, now: now),
        isNull,
      );
    });
    test('백업한 적 없음', () {
      expect(
        backupReminder(lastBackupAt: null, hasRecords: true, now: now),
        '아직 백업한 적이 없어요',
      );
    });
    test('6일 전은 괜찮고 7일 지나면 안내', () {
      expect(
        backupReminder(
          lastBackupAt: DateTime(2026, 12, 4, 23),
          hasRecords: true,
          now: now,
        ),
        isNull,
      );
      expect(
        backupReminder(
          lastBackupAt: DateTime(2026, 12, 3, 8),
          hasRecords: true,
          now: now,
        ),
        '마지막 백업 후 7일 지났어요',
      );
    });
  });

  group('화면', () {
    Widget wrap(Widget child, ProviderContainer c) => UncontrolledProviderScope(
      container: c,
      child: MaterialApp(theme: buildAppTheme(), home: child),
    );

    testWidgets('부모 메뉴: 백업 안 했으면 안내 카드, 백업하면 사라짐', (tester) async {
      final c = ProviderContainer(
        overrides: [ttsServiceProvider.overrideWithValue(FakeTts())],
      );
      addTearDown(c.dispose);
      await tester.runAsync(
        () => c.read(profilesProvider.notifier).add(name: '하늘', avatar: '🐶'),
      );
      await tester.pumpWidget(
        wrap(ParentHomeScreen(now: DateTime(2026, 12, 6)), c),
      );
      expect(find.text('아직 백업한 적이 없어요'), findsOneWidget);
      expect(find.text('지금 백업'), findsOneWidget);

      await tester.runAsync(
        () => BackupService.markBackedUp(DateTime(2026, 12, 5)),
      );
      await tester.pumpWidget(
        wrap(ParentHomeScreen(now: DateTime(2026, 12, 6, 1)), c),
      );
      await tester.pump();
      expect(find.text('아직 백업한 적이 없어요'), findsNothing);
      expect(find.text('마지막 백업: 2026년 12월 5일'), findsOneWidget);
    });

    testWidgets('백업 화면', (tester) async {
      final c = ProviderContainer(
        overrides: [ttsServiceProvider.overrideWithValue(FakeTts())],
      );
      addTearDown(c.dispose);
      await tester.pumpWidget(wrap(const BackupScreen(), c));
      expect(tester.takeException(), isNull);
      expect(find.text('마지막 백업: 없음'), findsOneWidget);
      expect(find.text('백업 파일 만들기'), findsOneWidget);
      expect(find.text('백업 불러오기'), findsOneWidget);
    });
  });
}
