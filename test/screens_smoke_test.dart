import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:memory_playground/app.dart';
import 'package:memory_playground/core/storage.dart';
import 'package:memory_playground/core/tts_service.dart';
import 'package:memory_playground/data/repositories/profile_repository.dart';
import 'package:memory_playground/features/course/course_screen.dart';
import 'package:memory_playground/features/games/digit_backward/digit_backward_screen.dart';
import 'package:memory_playground/features/games/english/english_screen.dart';
import 'package:memory_playground/features/games/instruction/instruction_screen.dart';
import 'package:memory_playground/features/games/market/market_screen.dart';
import 'package:memory_playground/features/home/home_screen.dart';
import 'package:memory_playground/features/parent/words_screen.dart';
import 'package:memory_playground/features/profile/profile_select_screen.dart';
import 'package:memory_playground/features/parent/missions_log_screen.dart';
import 'package:memory_playground/features/stickers/stickers_screen.dart';
import 'package:memory_playground/features/together/missions_screen.dart';
import 'package:memory_playground/features/together/together_screen.dart';
import 'package:memory_playground/features/together/turn_market_screen.dart';

import 'helpers/fake_tts.dart';

/// 실제 앱 테마로 각 화면을 그려서 렌더링 오류(예: 테마 assert)를 잡는다.
void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('mp_test');
    Hive.init(tempDir.path);
    await Hive.openBox(Boxes.profiles);
    await Hive.openBox(Boxes.settings);
    await Hive.openBox(Boxes.levels);
    await Hive.openBox(Boxes.sessions);
    await Hive.openBox(Boxes.words);
    await Hive.openBox(Boxes.wordProgress);
    await Hive.openBox(Boxes.stickers);
  });

  tearDown(() async {
    await Hive.deleteFromDisk();
    await tempDir.delete(recursive: true);
  });

  ProviderContainer makeContainer() => ProviderContainer(
    overrides: [ttsServiceProvider.overrideWithValue(FakeTts())],
  );

  Widget wrap(Widget child, ProviderContainer container) =>
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(theme: buildAppTheme(), home: child),
      );

  testWidgets('프로필 선택 화면 (빈 상태)', (tester) async {
    final container = makeContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(wrap(const ProfileSelectScreen(), container));
    expect(tester.takeException(), isNull);
    expect(find.text('친구 만들기'), findsOneWidget);
  });

  testWidgets('홈 화면', (tester) async {
    final container = makeContainer();
    addTearDown(container.dispose);
    final profile = await tester.runAsync(
      () => container
          .read(profilesProvider.notifier)
          .add(name: '테스트', avatar: '🐶'),
    );
    await tester.runAsync(
      () =>
          container.read(currentProfileIdProvider.notifier).select(profile!.id),
    );
    await tester.pumpWidget(wrap(const HomeScreen(), container));
    expect(tester.takeException(), isNull);
    expect(find.text('오늘의 코스'), findsOneWidget);
  });

  testWidgets('숫자 거꾸로 첫 화면 (처음 하는 아이 → 연습 안내)', (tester) async {
    final container = makeContainer();
    addTearDown(container.dispose);
    final profile = await tester.runAsync(
      () => container
          .read(profilesProvider.notifier)
          .add(name: '테스트', avatar: '🐶'),
    );
    await tester.runAsync(
      () =>
          container.read(currentProfileIdProvider.notifier).select(profile!.id),
    );
    await tester.pumpWidget(wrap(const DigitBackwardScreen(), container));
    expect(tester.takeException(), isNull);
    expect(find.text('시작!'), findsOneWidget);
    expect(find.textContaining('3번 연습'), findsOneWidget);
  });

  for (final (name, screen, startText) in [
    ('시장에 가면', const MarketScreen(), '기회가 2번'),
    ('지시 따르기', const InstructionScreen(), '그림이 숨어'),
    ('영어 단어', const EnglishScreen(), '새 단어 3개'),
    ('오늘의 코스', const CourseScreen(), '도장과 스티커'),
    ('스티커북', const StickersScreen(), '오늘의 코스를 하면 도장을'),
    ('함께하기', const TogetherScreen(), '놀이 미션 카드'),
    ('번갈아 시장에 가면', const TurnMarketScreen(), '누구랑 할까요?'),
    ('놀이 미션 카드', const MissionsScreen(), '카드 뽑기'),
    ('부모: 놀이 미션', const MissionsLogScreen(), '전체 카드 20장'),
  ]) {
    testWidgets('$name 첫 화면', (tester) async {
      final container = makeContainer();
      addTearDown(container.dispose);
      final profile = await tester.runAsync(
        () => container
            .read(profilesProvider.notifier)
            .add(name: '테스트', avatar: '🐶'),
      );
      await tester.runAsync(
        () => container
            .read(currentProfileIdProvider.notifier)
            .select(profile!.id),
      );
      await tester.pumpWidget(wrap(screen, container));
      expect(tester.takeException(), isNull);
      const withStart = {'시장에 가면', '지시 따르기', '영어 단어', '오늘의 코스', '번갈아 시장에 가면'};
      if (withStart.contains(name)) expect(find.text('시작!'), findsOneWidget);
      expect(find.textContaining(startText), findsWidgets);
    });
  }

  testWidgets('부모: 영어 단어 관리', (tester) async {
    final container = makeContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(wrap(const WordsScreen(), container));
    expect(tester.takeException(), isNull);
    expect(find.text('단어 추가'), findsOneWidget);
    expect(find.textContaining('기본 단어'), findsWidgets);
  });
}
