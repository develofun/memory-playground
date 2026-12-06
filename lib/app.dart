import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/reminder.dart';
import 'core/tts_service.dart';
import 'data/repositories/profile_repository.dart';
import 'features/course/course_screen.dart';
import 'features/games/digit_backward/digit_backward_screen.dart';
import 'features/games/english/english_screen.dart';
import 'features/games/instruction/instruction_screen.dart';
import 'features/games/market/market_screen.dart';
import 'features/home/home_screen.dart';
import 'features/parent/backup_screen.dart';
import 'features/parent/parent_home_screen.dart';
import 'features/parent/missions_log_screen.dart';
import 'features/parent/profile_manage_screen.dart';
import 'features/parent/reminder_screen.dart';
import 'features/parent/settings_screen.dart';
import 'features/parent/stats_screen.dart';
import 'features/parent/words_screen.dart';
import 'features/profile/profile_select_screen.dart';
import 'features/stickers/stickers_screen.dart';
import 'features/together/missions_screen.dart';
import 'features/together/together_screen.dart';
import 'features/together/turn_market_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  // 프로필이 바뀌면 redirect를 다시 계산하도록 알림
  final refresh = ValueNotifier<int>(0);
  ref.listen(currentProfileProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: '/home',
    refreshListenable: refresh,
    observers: [_StopSpeechOnPop(() => ref.read(ttsServiceProvider).stop())],
    redirect: (context, state) {
      final hasProfile = ref.read(currentProfileProvider) != null;
      final loc = state.matchedLocation;
      // 프로필이 없으면 아이용 화면 대신 프로필 선택으로
      const kidRoutes = ['/home', '/course', '/stickers'];
      if (!hasProfile &&
          (kidRoutes.contains(loc) ||
              loc.startsWith('/game') ||
              loc.startsWith('/together'))) {
        return '/';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/', builder: (_, _) => const ProfileSelectScreen()),
      GoRoute(path: '/home', builder: (_, _) => const HomeScreen()),
      GoRoute(path: '/course', builder: (_, _) => const CourseScreen()),
      GoRoute(path: '/stickers', builder: (_, _) => const StickersScreen()),
      GoRoute(
        path: '/game/digit_backward',
        builder: (_, _) => const DigitBackwardScreen(),
      ),
      GoRoute(path: '/game/market', builder: (_, _) => const MarketScreen()),
      GoRoute(
        path: '/game/instruction',
        builder: (_, _) => const InstructionScreen(),
      ),
      GoRoute(path: '/game/english', builder: (_, _) => const EnglishScreen()),
      GoRoute(
        path: '/together',
        builder: (_, _) => const TogetherScreen(),
        routes: [
          GoRoute(path: 'market', builder: (_, _) => const TurnMarketScreen()),
          GoRoute(path: 'missions', builder: (_, _) => const MissionsScreen()),
        ],
      ),
      GoRoute(
        path: '/parent',
        builder: (_, _) => const ParentHomeScreen(),
        routes: [
          GoRoute(
            path: 'profiles',
            builder: (_, _) => const ProfileManageScreen(),
          ),
          GoRoute(path: 'settings', builder: (_, _) => const SettingsScreen()),
          GoRoute(path: 'words', builder: (_, _) => const WordsScreen()),
          GoRoute(path: 'stats', builder: (_, _) => const StatsScreen()),
          GoRoute(path: 'backup', builder: (_, _) => const BackupScreen()),
          GoRoute(path: 'reminder', builder: (_, _) => const ReminderScreen()),
          GoRoute(
            path: 'missions',
            builder: (_, _) => const MissionsLogScreen(),
          ),
        ],
      ),
    ],
  );
});

/// 뒤로 가기 등으로 화면이나 창이 닫히면 하던 말을 바로 멈춘다
/// (화면이 사라지는 애니메이션이 끝날 때까지 기다리지 않음).
class _StopSpeechOnPop extends NavigatorObserver {
  _StopSpeechOnPop(this._stop);
  final void Function() _stop;

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => _stop();

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _stop();
}

class MemoryPlaygroundApp extends ConsumerStatefulWidget {
  const MemoryPlaygroundApp({super.key});

  @override
  ConsumerState<MemoryPlaygroundApp> createState() =>
      _MemoryPlaygroundAppState();
}

class _MemoryPlaygroundAppState extends ConsumerState<MemoryPlaygroundApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // 첫 실행이면 알림 허락을 묻고, 앞으로의 알림을 예약한다.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final reminders = ref.read(reminderServiceProvider);
      await reminders.askOnFirstRun();
      await reminders.refresh();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // 앱을 나갈 때 오늘 한 것까지 반영해 알림을 다시 예약한다.
    if (state == AppLifecycleState.paused) {
      ref.read(reminderServiceProvider).refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: '기억력 놀이터',
      debugShowCheckedModeBanner: false,
      routerConfig: router,
      theme: buildAppTheme(),
    );
  }
}

/// 아이용 테마: 따뜻한 색, 큰 글씨, 둥근 모서리.
ThemeData buildAppTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFFF8A3D)),
    fontFamily: 'Jua',
    // Jua에 없는 한글은 NotoSansKRFill로, 이모지는 웹에서만 앱에 넣은 글꼴로 그린다.
    // (안드로이드는 기기 기본 이모지가 더 안정적이라 시스템 글꼴을 쓴다)
    fontFamilyFallback: kIsWeb
        ? const ['NotoSansKRFill', 'NotoEmoji']
        : const ['NotoSansKRFill'],
  );
  // ThemeData.textTheme에는 fontSize가 비어 있어서 바로 배율을 곱할 수 없다.
  // Material 3 글자 크기(englishLike2021)를 먼저 채운 뒤 1.1배로 키운다.
  final sizedText = Typography.englishLike2021.merge(base.textTheme);
  return base.copyWith(
    textTheme: sizedText.apply(fontSizeFactor: 1.1),
    cardTheme: CardThemeData(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 56),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
    ),
  );
}
